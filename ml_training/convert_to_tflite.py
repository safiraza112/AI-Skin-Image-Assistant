"""
Convert the trained Keras model (.h5) to TensorFlow Lite for ON-DEVICE inference
in the Flutter app (no server needed, works offline, 100% free).

Usage (Colab or PC):
    python convert_to_tflite.py --model outputs/skin_cnn_model.h5 \
        --class_indices outputs/class_indices.json --output_dir outputs

Outputs (copy BOTH into frontend/assets/models/):
    skin_model.tflite   - float16-compressed model (~5 MB)
    labels.json         - ["acne", "eczema", ...] in model output order

The model already contains the MobileNetV2 preprocessing layer, so the app
feeds raw RGB pixels in the 0-255 range (shape 1x224x224x3, float32).
"""

import argparse
import json
import os

import numpy as np
import tensorflow as tf


def parse_args():
    p = argparse.ArgumentParser(description="Convert skin_cnn_model.h5 to TFLite")
    p.add_argument("--model", default="outputs/skin_cnn_model.h5")
    p.add_argument("--class_indices", default="outputs/class_indices.json")
    p.add_argument("--output_dir", default="outputs")
    p.add_argument("--no_fp16", action="store_true", help="Keep full float32 weights (bigger file)")
    args, _ = p.parse_known_args()
    return args


def convert(model_path, class_indices_path, output_dir, fp16=True):
    os.makedirs(output_dir, exist_ok=True)
    model = tf.keras.models.load_model(model_path, compile=False)

    converter = tf.lite.TFLiteConverter.from_keras_model(model)
    if fp16:
        converter.optimizations = [tf.lite.Optimize.DEFAULT]
        converter.target_spec.supported_types = [tf.float16]
    tflite_bytes = converter.convert()

    tflite_path = os.path.join(output_dir, "skin_model.tflite")
    with open(tflite_path, "wb") as fh:
        fh.write(tflite_bytes)

    with open(class_indices_path, "r", encoding="utf-8") as fh:
        class_indices = json.load(fh)
    labels = [name for name, _ in sorted(class_indices.items(), key=lambda kv: kv[1])]
    labels_path = os.path.join(output_dir, "labels.json")
    with open(labels_path, "w", encoding="utf-8") as fh:
        json.dump(labels, fh, indent=2)

    # ---- Self-check: TFLite output must match Keras output ----
    interpreter = tf.lite.Interpreter(model_path=tflite_path)
    interpreter.allocate_tensors()
    inp = interpreter.get_input_details()[0]
    out = interpreter.get_output_details()[0]
    sample = np.random.RandomState(0).uniform(0, 255, size=(1, 224, 224, 3)).astype(np.float32)
    interpreter.set_tensor(inp["index"], sample)
    interpreter.invoke()
    tfl = interpreter.get_tensor(out["index"])[0]
    ker = model.predict(sample, verbose=0)[0]
    max_diff = float(np.max(np.abs(tfl - ker)))

    print(f"[DONE] {tflite_path}  ({os.path.getsize(tflite_path) / 1e6:.2f} MB)")
    print(f"[DONE] {labels_path} -> {labels}")
    print(f"[CHECK] input shape {inp['shape'].tolist()} dtype {inp['dtype'].__name__}")
    print(f"[CHECK] max |TFLite - Keras| = {max_diff:.5f}  ({'OK' if max_diff < 0.02 else 'WARNING: large difference'})")
    if int(out["shape"][-1]) != len(labels):
        raise SystemExit("[ERROR] Model outputs and labels count do not match!")
    return tflite_path, labels_path


if __name__ == "__main__":
    a = parse_args()
    convert(a.model, a.class_indices, a.output_dir, fp16=not a.no_fp16)
