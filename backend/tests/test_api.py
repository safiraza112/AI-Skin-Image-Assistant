"""
Run from the backend/ folder:
    pip install -r requirements-dev.txt
    python -m pytest -q
"""
import io

from fastapi.testclient import TestClient
from PIL import Image

from app.main import app

client = TestClient(app)


def _png_bytes(color=(220, 150, 130), size=(256, 256)):
    buf = io.BytesIO()
    Image.new("RGB", size, color).save(buf, format="PNG")
    return buf.getvalue()


def test_health():
    r = client.get("/health")
    assert r.status_code == 200
    assert r.json()["status"] == "online"


def test_predict_valid_image_octet_stream():
    # Flutter often sends application/octet-stream - must still work
    files = {"file": ("skin.png", _png_bytes(), "application/octet-stream")}
    data = {"body_area": "Face / Neck", "duration": "Few Days", "symptoms": "Itching, Redness"}
    r = client.post("/predict", files=files, data=data)
    assert r.status_code == 200, r.text
    body = r.json()
    assert body["predicted_condition"]
    assert body["condition_id"] in {"acne", "eczema", "fungal", "psoriasis", "lesion", "healthy"}
    assert len(body["top_predictions"]) == 3
    assert body["metadata"]["symptom_list"] == ["Itching", "Redness"]


def test_predict_corrupted_image_returns_400():
    files = {"file": ("broken.jpg", b"\xff\xd8\xff\xe0garbage-not-a-jpeg", "image/jpeg")}
    r = client.post("/predict", files=files)
    assert r.status_code == 400
    assert "detail" in r.json()


def test_predict_text_file_returns_400():
    files = {"file": ("notes.txt", b"hello world", "text/plain")}
    r = client.post("/predict", files=files)
    assert r.status_code == 400


def test_predict_empty_file_returns_400():
    files = {"file": ("empty.jpg", b"", "image/jpeg")}
    r = client.post("/predict", files=files)
    assert r.status_code == 400


def test_predict_missing_file_returns_400():
    r = client.post("/predict", data={"body_area": "Face"})
    assert r.status_code == 400


def test_predict_tiny_image_returns_400():
    files = {"file": ("tiny.png", _png_bytes(size=(8, 8)), "image/png")}
    r = client.post("/predict", files=files)
    assert r.status_code == 400


def test_conditions_endpoint():
    r = client.get("/conditions")
    assert r.status_code == 200
    assert len(r.json()) == 6
