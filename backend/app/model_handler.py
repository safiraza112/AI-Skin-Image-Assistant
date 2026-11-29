"""
Model handler for the AI Skin Image Assistant backend.

Responsibilities
----------------
1. Decode + validate uploaded image bytes (raises InvalidImageError on bad input).
2. Load the trained Keras model (backend/models/skin_cnn_model.h5) once, lazily.
3. Map the model's output indices back to the correct condition names using
   backend/models/class_indices.json (exported by ml_training/train_mobilenetv2.py).
   Keras sorts training folders ALPHABETICALLY, so index 3 is "healthy" -- not the
   6th item of CLASSES. Without class_indices.json predictions would be mislabeled.
4. Fall back to a safe colour/texture heuristic ("heuristic_fallback") when the
   model file, TensorFlow, or the class mapping is not available.
"""

import io
import json
import logging
import os
import threading
from typing import Dict, List, Optional, Tuple

import numpy as np
from PIL import Image, ImageOps, UnidentifiedImageError

logger = logging.getLogger("skin_assistant.model")

# Canonical display names (keys of guidance_db.CONDITIONS_DB). Order here is for
# display/heuristic only -- it is NOT the order of the model's output neurons.
CLASSES: List[str] = [
    "Acne Vulgaris",
    "Atopic Eczema",
    "Fungal Infection",
    "Plaque Psoriasis",
    "Suspicious Lesion",
    "Healthy Skin",
]

# Short stable ids shared with the Flutter app.
CLASS_IDS: Dict[str, str] = {
    "Acne Vulgaris": "acne",
    "Atopic Eczema": "eczema",
    "Fungal Infection": "fungal",
    "Plaque Psoriasis": "psoriasis",
    "Suspicious Lesion": "lesion",
    "Healthy Skin": "healthy",
}

# Training folder name (lower-cased, spaces/dashes -> underscore) -> display name.
FOLDER_ALIASES: Dict[str, str] = {
    "acne": "Acne Vulgaris",
    "acne_vulgaris": "Acne Vulgaris",
    "eczema": "Atopic Eczema",
    "atopic_eczema": "Atopic Eczema",
    "atopic_dermatitis": "Atopic Eczema",
    "dermatitis": "Atopic Eczema",
    "fungal": "Fungal Infection",
    "fungal_infection": "Fungal Infection",
    "tinea": "Fungal Infection",
    "ringworm": "Fungal Infection",
    "psoriasis": "Plaque Psoriasis",
    "plaque_psoriasis": "Plaque Psoriasis",
    "lesion": "Suspicious Lesion",
    "suspicious_lesion": "Suspicious Lesion",
    "pigmented_lesion": "Suspicious Lesion",
    "melanoma": "Suspicious Lesion",
    "healthy": "Healthy Skin",
    "healthy_skin": "Healthy Skin",
    "normal": "Healthy Skin",
    "normal_skin": "Healthy Skin",
}

# Default folder names used by the training script (sorted like Keras does).
DEFAULT_TRAINING_FOLDERS: List[str] = sorted(
    ["acne", "eczema", "fungal", "healthy", "lesion", "psoriasis"]
)

IMG_SIZE = (224, 224)
MIN_IMAGE_SIDE = 32
MAX_IMAGE_PIXELS = 40_000_000  # ~40 MP guard against decompression bombs

MODELS_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "models"))
MODEL_PATH = os.environ.get("SKIN_MODEL_PATH", os.path.join(MODELS_DIR, "skin_cnn_model.h5"))
CLASS_INDICES_PATH = os.environ.get(
    "SKIN_CLASS_INDICES_PATH", os.path.join(MODELS_DIR, "class_indices.json")
)
MODEL_INFO_PATH = os.path.join(MODELS_DIR, "model_info.json")

Image.MAX_IMAGE_PIXELS = MAX_IMAGE_PIXELS


class InvalidImageError(ValueError):
    """Raised when uploaded bytes are not a usable image."""


# ---------------------------------------------------------------------------
# Image decoding / validation
# ---------------------------------------------------------------------------
def decode_image(image_bytes: bytes) -> Image.Image:
    """Decode bytes into an RGB PIL image, or raise InvalidImageError."""
    if not image_bytes:
        raise InvalidImageError("The uploaded file is empty.")
    try:
        probe = Image.open(io.BytesIO(image_bytes))
        probe.verify()  # detects truncated / corrupted files
    except (UnidentifiedImageError, Image.DecompressionBombError) as exc:
        raise InvalidImageError("The uploaded file is not a valid or supported image.") from exc
    except Exception as exc:  # noqa: BLE001 - PIL raises many different types
        raise InvalidImageError("The uploaded image is corrupted or unreadable.") from exc

    try:
        img = Image.open(io.BytesIO(image_bytes))  # verify() invalidates the object; reopen
        img = ImageOps.exif_transpose(img)  # respect phone camera orientation
        img = img.convert("RGB")
        img.load()
    except Exception as exc:  # noqa: BLE001
        raise InvalidImageError("The uploaded image could not be decoded.") from exc

    width, height = img.size
    if width < MIN_IMAGE_SIDE or height < MIN_IMAGE_SIDE:
        raise InvalidImageError(
            f"Image is too small ({width}x{height}). Minimum is {MIN_IMAGE_SIDE}x{MIN_IMAGE_SIDE} pixels."
        )
    return img


# ---------------------------------------------------------------------------
# Model + label mapping loading
# ---------------------------------------------------------------------------
_lock = threading.Lock()
_state = {
    "loaded": False,       # load attempted
    "model": None,         # keras model or None
    "labels": None,        # list[str] display names indexed by model output
    "input_range": "0-255",
    "error": None,         # reason we are in fallback mode
}


def _normalise_folder(name: str) -> str:
    return name.strip().lower().replace(" ", "_").replace("-", "_")


def _folder_to_display(folder: str) -> Optional[str]:
    if folder in CLASSES:
        return folder
    return FOLDER_ALIASES.get(_normalise_folder(folder))


def _load_label_mapping() -> Tuple[Optional[List[str]], Optional[str]]:
    """Return (labels_by_index, warning)."""
    mapping: Optional[Dict[str, int]] = None
    warning = None
    if os.path.exists(CLASS_INDICES_PATH):
        try:
            with open(CLASS_INDICES_PATH, "r", encoding="utf-8") as fh:
                raw = json.load(fh)
            # Accept {"acne": 0, ...} or {"class_indices": {...}}
            if isinstance(raw, dict) and "class_indices" in raw and isinstance(raw["class_indices"], dict):
                raw = raw["class_indices"]
            mapping = {str(k): int(v) for k, v in raw.items()}
        except Exception as exc:  # noqa: BLE001
            return None, f"class_indices.json is unreadable: {exc}"
    else:
        warning = (
            "class_indices.json not found; assuming default alphabetical folders "
            f"{DEFAULT_TRAINING_FOLDERS}."
        )
        mapping = {name: idx for idx, name in enumerate(DEFAULT_TRAINING_FOLDERS)}

    size = max(mapping.values()) + 1 if mapping else 0
    labels: List[Optional[str]] = [None] * size
    for folder, idx in mapping.items():
        display = _folder_to_display(folder)
        if display is None:
            return None, (
                f"Unknown training folder '{folder}' in class_indices.json. "
                f"Rename it to one of: {sorted(set(FOLDER_ALIASES))}"
            )
        if idx < 0 or idx >= size or labels[idx] is not None:
            return None, "class_indices.json has duplicate or invalid indices."
        labels[idx] = display
    if any(label is None for label in labels):
        return None, "class_indices.json has missing indices."
    return [str(label) for label in labels], warning


def _ensure_loaded() -> None:
    if _state["loaded"]:
        return
    with _lock:
        if _state["loaded"]:
            return
        try:
            if not os.path.exists(MODEL_PATH):
                _state["error"] = f"Model file not found at {MODEL_PATH}"
                return

            labels, warning = _load_label_mapping()
            if labels is None:
                _state["error"] = warning
                logger.error("Label mapping invalid: %s", warning)
                return
            if warning:
                logger.warning(warning)

            try:
                import tensorflow as tf  # heavy import, only when a model exists
            except ImportError:
                _state["error"] = "TensorFlow is not installed (pip install -r requirements.txt)."
                logger.error(_state["error"])
                return

            model = tf.keras.models.load_model(MODEL_PATH, compile=False)
            n_outputs = int(model.output_shape[-1])
            if n_outputs != len(labels):
                _state["error"] = (
                    f"Model has {n_outputs} outputs but class_indices.json lists {len(labels)} classes."
                )
                logger.error(_state["error"])
                return

            if os.path.exists(MODEL_INFO_PATH):
                try:
                    with open(MODEL_INFO_PATH, "r", encoding="utf-8") as fh:
                        info = json.load(fh)
                    _state["input_range"] = str(info.get("input_range", "0-255"))
                except Exception:  # noqa: BLE001
                    logger.warning("model_info.json unreadable; assuming 0-255 input range.")

            _state["model"] = model
            _state["labels"] = labels
            _state["error"] = None
            logger.info("Loaded CNN model with classes %s", labels)
        except Exception as exc:  # noqa: BLE001
            _state["model"] = None
            _state["error"] = f"Failed to load model: {exc}"
            logger.exception("Model load failed")
        finally:
            _state["loaded"] = True


def get_model_status() -> Dict[str, object]:
    _ensure_loaded()
    return {
        "inference_mode": "cnn_model" if _state["model"] is not None else "heuristic_fallback",
        "model_path": MODEL_PATH,
        "model_file_present": os.path.exists(MODEL_PATH),
        "class_indices_present": os.path.exists(CLASS_INDICES_PATH),
        "labels_by_index": _state["labels"],
        "fallback_reason": _state["error"],
    }


# ---------------------------------------------------------------------------
# Prediction
# ---------------------------------------------------------------------------
def _heuristic_scores(arr01: np.ndarray) -> List[float]:
    """Demo-only colour/texture heuristic. Returns probabilities aligned with CLASSES."""
    r_mean = float(np.mean(arr01[:, :, 0]))
    g_mean = float(np.mean(arr01[:, :, 1]))
    b_mean = float(np.mean(arr01[:, :, 2]))
    std_val = float(np.std(arr01))

    raw_scores = np.array([
        max(0.1, (r_mean - g_mean) * 3.2 + std_val),
        max(0.1, (1.0 - std_val) * 1.4 + (r_mean * 0.8)),
        max(0.1, std_val * 2.6 + (r_mean - b_mean) * 1.5),
        max(0.1, (b_mean + std_val) * 1.6),
        max(0.1, (1.0 - (r_mean + g_mean + b_mean) / 3.0) * 3.5),
        max(0.1, (g_mean / (r_mean + 1e-5)) * 1.5),
    ], dtype=np.float64)
    raw_scores = np.nan_to_num(raw_scores, nan=0.1, posinf=5.0, neginf=0.1)
    exp_s = np.exp(raw_scores - np.max(raw_scores))
    return ((exp_s / np.sum(exp_s)) * 100.0).tolist()


def predict_skin_image(image_bytes: bytes):
    """
    Returns (top_condition, confidence_pct, top_3, inference_mode).
    Raises InvalidImageError for unusable input.
    """
    img = decode_image(image_bytes).resize(IMG_SIZE, Image.BILINEAR)
    arr255 = np.asarray(img, dtype=np.float32)

    _ensure_loaded()
    model = _state["model"]
    labels = _state["labels"]

    probs_by_class: Dict[str, float] = {}
    mode = "heuristic_fallback"
    if model is not None and labels:
        try:
            batch = arr255 / 255.0 if _state["input_range"] == "0-1" else arr255
            preds = np.asarray(model.predict(np.expand_dims(batch, axis=0), verbose=0)[0], dtype=np.float64)
            preds = np.nan_to_num(preds, nan=0.0)
            total = float(np.sum(preds))
            if total <= 0:
                raise ValueError("Model returned an empty probability vector.")
            if abs(total - 1.0) > 0.05:  # logits / unnormalised -> softmax
                exp_p = np.exp(preds - np.max(preds))
                preds = exp_p / np.sum(exp_p)
            for label, p in zip(labels, preds.tolist()):
                probs_by_class[label] = probs_by_class.get(label, 0.0) + float(p) * 100.0
            mode = "cnn_model"
        except Exception:  # noqa: BLE001
            logger.exception("CNN inference failed; using heuristic fallback for this request")
            probs_by_class = {}

    if not probs_by_class:
        probs_by_class = dict(zip(CLASSES, _heuristic_scores(arr255 / 255.0)))
        mode = "heuristic_fallback"

    ranked = sorted(probs_by_class.items(), key=lambda x: x[1], reverse=True)
    top_condition, top_conf = ranked[0]
    top_3 = [
        {"condition": c, "condition_id": CLASS_IDS.get(c, ""), "probability": round(p, 1)}
        for c, p in ranked[:3]
    ]
    return top_condition, round(top_conf, 1), top_3, mode
