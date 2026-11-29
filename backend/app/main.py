"""
AI Skin Image Assistant - FastAPI backend
Developer: Safi Raza (BSE-24S-069), SMI University

Run locally (from the backend/ folder):
    uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
"""

import logging
from typing import List, Optional

from fastapi import FastAPI, File, Form, HTTPException, Request, UploadFile
from fastapi.concurrency import run_in_threadpool
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from app.guidance_db import CONDITIONS_DB
from app.model_handler import (
    CLASS_IDS,
    InvalidImageError,
    get_model_status,
    predict_skin_image,
)

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s")
logger = logging.getLogger("skin_assistant.api")

MAX_UPLOAD_BYTES = 10 * 1024 * 1024  # 10 MB
DISCLAIMER = "Preliminary AI awareness only. Not a substitute for professional medical diagnosis."

app = FastAPI(
    title="AI Skin Image Assistant API",
    description="Preliminary Skin Condition Screening Backend - SMI University",
    version="1.1.0",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)


# ---------------------------------------------------------------------------
# Clean JSON error responses (never leak a raw stack trace to the app)
# ---------------------------------------------------------------------------
@app.exception_handler(RequestValidationError)
async def validation_error_handler(request: Request, exc: RequestValidationError):
    return JSONResponse(
        status_code=400,
        content={"detail": "Invalid request. Send multipart/form-data with an image in the 'file' field."},
    )


@app.exception_handler(Exception)
async def unhandled_error_handler(request: Request, exc: Exception):
    logger.exception("Unhandled server error on %s", request.url.path)
    return JSONResponse(status_code=500, content={"detail": "Internal server error. Please try again."})


def _parse_symptoms(raw: Optional[str]) -> List[str]:
    if not raw:
        return []
    return [s.strip() for s in raw.split(",") if s.strip()][:20]


def _clean(value: Optional[str], default: str = "Unspecified") -> str:
    value = (value or "").strip()
    return value[:80] if value else default


# ---------------------------------------------------------------------------
# Routes
# ---------------------------------------------------------------------------
@app.get("/")
def root():
    return {"service": "AI Skin Image Assistant API", "docs": "/docs", "health": "/health"}


@app.get("/health")
def health_check():
    status = get_model_status()
    return {
        "status": "online",
        "service": "AI Skin Image Assistant FastAPI",
        "inference_mode": status["inference_mode"],
        "model_file_present": status["model_file_present"],
        "class_indices_present": status["class_indices_present"],
        "fallback_reason": status["fallback_reason"],
    }


@app.get("/model-info")
def model_info():
    return get_model_status()


@app.get("/conditions")
def list_conditions():
    return [
        {"condition_id": CLASS_IDS.get(name, ""), "name": name, **info}
        for name, info in CONDITIONS_DB.items()
    ]


@app.post("/predict")
async def predict(
    file: UploadFile = File(...),
    body_area: Optional[str] = Form("Unspecified"),
    duration: Optional[str] = Form("Unspecified"),
    symptoms: Optional[str] = Form(""),
):
    # NOTE: We do NOT trust file.content_type (Flutter/Android often sends
    # application/octet-stream). The bytes are validated by decoding them.
    try:
        image_bytes = await file.read(MAX_UPLOAD_BYTES + 1)
    except Exception as exc:  # noqa: BLE001
        logger.warning("Could not read upload: %s", exc)
        raise HTTPException(status_code=400, detail="Could not read the uploaded file.")
    finally:
        try:
            await file.close()
        except Exception:  # noqa: BLE001
            pass

    if not image_bytes:
        raise HTTPException(status_code=400, detail="The uploaded file is empty.")
    if len(image_bytes) > MAX_UPLOAD_BYTES:
        raise HTTPException(status_code=413, detail="Image is too large. Maximum size is 10 MB.")

    try:
        condition, confidence, top_predictions, inference_mode = await run_in_threadpool(
            predict_skin_image, image_bytes
        )
    except InvalidImageError as exc:
        raise HTTPException(status_code=400, detail=str(exc))

    info = CONDITIONS_DB.get(condition)
    if info is None:  # should never happen, but never crash
        logger.error("Condition '%s' missing in guidance DB", condition)
        raise HTTPException(status_code=500, detail="Prediction label is not recognised by the server.")

    symptom_list = _parse_symptoms(symptoms)
    return {
        "predicted_condition": condition,
        "condition_id": CLASS_IDS.get(condition, ""),
        "category": info["category"],
        "confidence_score": confidence,
        "top_predictions": top_predictions,
        "urgency_level": info["urgency_level"],
        "urgency_title": info["urgency_title"],
        "overview": info["overview"],
        "care_tips": info["care_tips"],
        "red_flags": info["red_flags"],
        "doctor_advice": info["doctor_advice"],
        "metadata": {
            "body_area": _clean(body_area),
            "duration": _clean(duration),
            "symptoms": ", ".join(symptom_list),
            "symptom_list": symptom_list,
            "inference_mode": inference_mode,
        },
        "disclaimer": DISCLAIMER,
    }
