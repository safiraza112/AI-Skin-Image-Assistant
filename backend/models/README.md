# backend/models/

Put the 3 files produced by `ml_training/train_mobilenetv2.py` here:

| File | Purpose |
|------|---------|
| `skin_cnn_model.h5` | Trained MobileNetV2 Keras model |
| `class_indices.json` | Maps model output index -> training folder (Keras alphabetical order) |
| `model_info.json` | Preprocessing info (`input_range: "0-255"`) |

If these files are missing, the API still runs in **heuristic_fallback** (demo) mode.
Check the current mode at `http://127.0.0.1:8000/health`.
