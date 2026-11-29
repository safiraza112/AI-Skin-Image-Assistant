"""
Google Colab / Kaggle CNN Training Script for AI Skin Image Assistant
Architecture: MobileNetV2 Transfer Learning (224x224 RGB), 2-phase training
Author: Safi Raza (BSE-24S-069), SMI University

Expected dataset layout (folder names are the class labels):

    dataset/
      train/
        acne/  eczema/  fungal/  healthy/  lesion/  psoriasis/
      val/                      (optional - if missing, 20% of train is used)
        acne/  eczema/  fungal/  healthy/  lesion/  psoriasis/

Outputs:
    skin_model.tflite     - phone model      -> frontend/assets/models/
    labels.json           - label order      -> frontend/assets/models/
    skin_cnn_model.h5     - Keras model      -> backend/models/ (optional server mode)
    class_indices.json    - {"acne": 0, ...} -> backend/models/ (Keras ALPHABETICAL order)
    model_info.json       - preprocessing    -> backend/models/

IMPORTANT: Keras assigns output indices in alphabetical folder order, so
"healthy" becomes index 3 (not last). The backend reads class_indices.json to
map each output neuron to the correct condition name.

Usage:
    python train_mobilenetv2.py --data_dir dataset --output_dir outputs
"""

import argparse
import json
import os
import sys

import numpy as np
import tensorflow as tf
from tensorflow.keras import layers, models

IMG_SIZE = (224, 224)
SEED = 42
KNOWN_FOLDERS = {
    "acne", "acne_vulgaris", "eczema", "atopic_eczema", "atopic_dermatitis", "dermatitis",
    "fungal", "fungal_infection", "tinea", "ringworm", "psoriasis", "plaque_psoriasis",
    "lesion", "suspicious_lesion", "pigmented_lesion", "melanoma",
    "healthy", "healthy_skin", "normal", "normal_skin",
}


def parse_args():
    p = argparse.ArgumentParser(description="Train MobileNetV2 skin classifier")
    p.add_argument("--data_dir", default="dataset", help="Folder containing train/ (and optionally val/)")
    p.add_argument("--output_dir", default="outputs", help="Where to save the model + json files")
    p.add_argument("--batch_size", type=int, default=32)
    p.add_argument("--epochs", type=int, default=12, help="Phase 1 epochs (frozen base)")
    p.add_argument("--fine_tune_epochs", type=int, default=8, help="Phase 2 epochs (0 to skip)")
    p.add_argument("--fine_tune_layers", type=int, default=40, help="How many top base layers to unfreeze")
    p.add_argument("--no_pretrained", action="store_true", help="Do not download ImageNet weights (testing only)")
    # parse_known_args lets this run inside Jupyter/Colab without crashing on kernel args
    args, _ = p.parse_known_args()
    return args


def check_folders(train_dir):
    if not os.path.isdir(train_dir):
        sys.exit(f"[ERROR] Training folder not found: {train_dir}")
    classes = sorted(d for d in os.listdir(train_dir) if os.path.isdir(os.path.join(train_dir, d)))
    if len(classes) < 2:
        sys.exit(f"[ERROR] Need at least 2 class folders inside {train_dir}, found: {classes}")
    unknown = [c for c in classes if c.strip().lower().replace(" ", "_").replace("-", "_") not in KNOWN_FOLDERS]
    if unknown:
        sys.exit(
            f"[ERROR] Unknown class folder name(s): {unknown}.\n"
            f"Rename them to: acne, eczema, fungal, healthy, lesion, psoriasis"
        )
    print(f"[INFO] Classes found (alphabetical = model output order): {classes}")
    return classes


def load_datasets(args):
    train_dir = os.path.join(args.data_dir, "train")
    val_dir = os.path.join(args.data_dir, "val")
    class_names = check_folders(train_dir)

    common = dict(
        labels="inferred",
        label_mode="categorical",
        class_names=class_names,  # explicit -> guaranteed same order as class_indices.json
        image_size=IMG_SIZE,
        batch_size=args.batch_size,
        seed=SEED,
    )
    if os.path.isdir(val_dir):
        train_ds = tf.keras.utils.image_dataset_from_directory(train_dir, shuffle=True, **common)
        val_ds = tf.keras.utils.image_dataset_from_directory(val_dir, shuffle=False, **common)
    else:
        print("[INFO] No val/ folder found - using 20% of train/ for validation")
        train_ds = tf.keras.utils.image_dataset_from_directory(
            train_dir, validation_split=0.2, subset="training", shuffle=True, **common
        )
        val_ds = tf.keras.utils.image_dataset_from_directory(
            train_dir, validation_split=0.2, subset="validation", shuffle=True, **common
        )
    return train_ds, val_ds, class_names


def compute_class_weights(train_ds, num_classes):
    counts = np.zeros(num_classes, dtype=np.float64)
    for _, y in train_ds.unbatch():
        counts[int(np.argmax(y.numpy()))] += 1
    total = counts.sum()
    weights = {i: float(total / (num_classes * c)) if c > 0 else 1.0 for i, c in enumerate(counts)}
    print(f"[INFO] Images per class: {counts.astype(int).tolist()}")
    print(f"[INFO] Class weights: {weights}")
    return weights


def build_model(num_classes, pretrained=True):
    base = tf.keras.applications.MobileNetV2(
        weights="imagenet" if pretrained else None,
        include_top=False,
        input_shape=IMG_SIZE + (3,),
    )
    base.trainable = False

    inputs = layers.Input(shape=IMG_SIZE + (3,), name="image_0_255")
    # MobileNetV2 expects [-1, 1]. Doing it INSIDE the model means the backend
    # just feeds raw 0-255 pixels (stored as input_range in model_info.json).
    x = layers.Rescaling(1.0 / 127.5, offset=-1.0, name="mobilenet_preprocess")(inputs)
    x = base(x, training=False)
    x = layers.GlobalAveragePooling2D()(x)
    x = layers.Dropout(0.3)(x)
    x = layers.Dense(128, activation="relu")(x)
    x = layers.Dropout(0.2)(x)
    outputs = layers.Dense(num_classes, activation="softmax", name="predictions")(x)
    return models.Model(inputs, outputs, name="skin_mobilenetv2"), base


def main():
    args = parse_args()
    os.makedirs(args.output_dir, exist_ok=True)
    tf.keras.utils.set_random_seed(SEED)

    train_ds, val_ds, class_names = load_datasets(args)
    num_classes = len(class_names)
    class_weights = compute_class_weights(train_ds, num_classes)

    augment = tf.keras.Sequential([
        layers.RandomFlip("horizontal_and_vertical"),
        layers.RandomRotation(0.07),
        layers.RandomZoom(0.15),
        layers.RandomTranslation(0.1, 0.1),
        layers.RandomContrast(0.15),
    ], name="augmentation")

    autotune = tf.data.AUTOTUNE
    train_ds = train_ds.map(lambda x, y: (augment(x, training=True), y), num_parallel_calls=autotune)
    train_ds = train_ds.prefetch(autotune)
    val_ds = val_ds.prefetch(autotune)

    model, base = build_model(num_classes, pretrained=not args.no_pretrained)
    model.summary()

    model_path = os.path.join(args.output_dir, "skin_cnn_model.h5")
    callbacks = [
        tf.keras.callbacks.ModelCheckpoint(model_path, monitor="val_accuracy", save_best_only=True, verbose=1),
        tf.keras.callbacks.EarlyStopping(monitor="val_loss", patience=4, restore_best_weights=True, verbose=1),
        tf.keras.callbacks.ReduceLROnPlateau(monitor="val_loss", factor=0.3, patience=2, verbose=1),
    ]

    # ---- Phase 1: train the new classifier head only -------------------
    model.compile(
        optimizer=tf.keras.optimizers.Adam(learning_rate=1e-3),
        loss="categorical_crossentropy",
        metrics=["accuracy"],
    )
    model.fit(train_ds, validation_data=val_ds, epochs=args.epochs,
              class_weight=class_weights, callbacks=callbacks)

    # ---- Phase 2: fine-tune the top layers of MobileNetV2 --------------
    if args.fine_tune_epochs > 0:
        base.trainable = True
        for layer in base.layers[:-args.fine_tune_layers]:
            layer.trainable = False
        for layer in base.layers:
            if isinstance(layer, layers.BatchNormalization):
                layer.trainable = False  # keep BN statistics stable
        model.compile(
            optimizer=tf.keras.optimizers.Adam(learning_rate=1e-5),
            loss="categorical_crossentropy",
            metrics=["accuracy"],
        )
        model.fit(train_ds, validation_data=val_ds, epochs=args.fine_tune_epochs,
                  class_weight=class_weights, callbacks=callbacks)

    # Save final (best weights restored by EarlyStopping)
    model.save(model_path)
    loss, acc = model.evaluate(val_ds, verbose=0)
    print(f"[RESULT] Validation accuracy: {acc * 100:.2f}%  |  loss: {loss:.4f}")

    # ---- Export label mapping + preprocessing info ---------------------
    class_indices = {name: idx for idx, name in enumerate(class_names)}
    with open(os.path.join(args.output_dir, "class_indices.json"), "w", encoding="utf-8") as fh:
        json.dump(class_indices, fh, indent=2)
    with open(os.path.join(args.output_dir, "model_info.json"), "w", encoding="utf-8") as fh:
        json.dump({
            "architecture": "MobileNetV2",
            "input_size": list(IMG_SIZE),
            "input_range": "0-255",
            "classes": class_names,
            "val_accuracy": round(float(acc), 4),
            "tensorflow_version": tf.__version__,
        }, fh, indent=2)

    print(f"[DONE] Saved: {model_path}")
    print(f"[DONE] Saved: {os.path.join(args.output_dir, 'class_indices.json')} -> {class_indices}")
    print(f"[DONE] Saved: {os.path.join(args.output_dir, 'model_info.json')}")
    print("Copy all three files into backend/models/  (only needed for the optional server mode)")

    # ---- Export TensorFlow Lite model for ON-DEVICE inference in the app ----
    try:
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        from convert_to_tflite import convert
        convert(model_path, os.path.join(args.output_dir, "class_indices.json"), args.output_dir)
        print("Copy skin_model.tflite + labels.json into frontend/assets/models/")
    except Exception as exc:  # noqa: BLE001
        print(f"[WARN] TFLite export failed ({exc}). Run convert_to_tflite.py manually.")


if __name__ == "__main__":
    main()
