"""
Builds the 6-class training dataset automatically from FREE public Hugging Face datasets.
No Kaggle account or manual downloading needed. Run it on Google Colab.

Sources:
  - WahajRaza/Dermnet      (DermNet clinical photos, 23 classes, train/test splits)
  - MegPaulson/Healthy_Skin (healthy human skin photos, 6k images)

Class mapping (DermNet folder -> our class):
  acne      <- "Acne and Rosacea Photos"
  eczema    <- "Eczema Photos" + "Atopic Dermatitis Photos"
  fungal    <- "Tinea Ringworm Candidiasis and other Fungal Infections"
  lesion    <- "Melanoma Skin Cancer Nevi and Moles"
  psoriasis <- "Psoriasis pictures Lichen Planus and related diseases"
  healthy   <- MegPaulson/Healthy_Skin

Output:
  <out_dir>/train/<class>/*.jpg
  <out_dir>/val/<class>/*.jpg

Usage:
  pip install datasets
  python prepare_dataset.py --out_dir /content/drive/MyDrive/skin_dataset --max_per_class 1500
"""

import argparse
import os
import random

DERMNET_REPO = "WahajRaza/Dermnet"
HEALTHY_REPO = "MegPaulson/Healthy_Skin"

DERMNET_MAP = {
    "Acne and Rosacea Photos": "acne",
    "Eczema Photos": "eczema",
    "Atopic Dermatitis Photos": "eczema",
    "Tinea Ringworm Candidiasis and other Fungal Infections": "fungal",
    "Melanoma Skin Cancer Nevi and Moles": "lesion",
    "Psoriasis pictures Lichen Planus and related diseases": "psoriasis",
}
CLASSES = ["acne", "eczema", "fungal", "healthy", "lesion", "psoriasis"]
SEED = 42


def parse_args():
    p = argparse.ArgumentParser(description="Download + organise the 6-class skin dataset")
    p.add_argument("--out_dir", default="dataset")
    p.add_argument("--max_per_class", type=int, default=1500, help="Cap on TRAIN images per class (balance)")
    p.add_argument("--val_fraction_healthy", type=float, default=0.15)
    p.add_argument("--max_side", type=int, default=512, help="Downscale saved images (faster training)")
    args, _ = p.parse_known_args()
    return args


def _save(pil_img, path, max_side):
    img = pil_img.convert("RGB")
    w, h = img.size
    if max(w, h) > max_side:
        scale = max_side / float(max(w, h))
        img = img.resize((max(1, int(w * scale)), max(1, int(h * scale))))
    img.save(path, format="JPEG", quality=92)


def _count(out_dir):
    for split in ["train", "val"]:
        parts = []
        for c in CLASSES:
            d = os.path.join(out_dir, split, c)
            parts.append(f"{c}={len(os.listdir(d)) if os.path.isdir(d) else 0}")
        print(f"[COUNT] {split}: " + ", ".join(parts))


def build(out_dir, max_per_class=1500, val_fraction_healthy=0.15, max_side=512, load_dataset=None):
    if load_dataset is None:
        from datasets import load_dataset  # pip install datasets

    rng = random.Random(SEED)
    for split in ["train", "val"]:
        for c in CLASSES:
            os.makedirs(os.path.join(out_dir, split, c), exist_ok=True)

    # ---------------- DermNet (5 disease classes) ----------------
    for hf_split, our_split in [("train", "train"), ("test", "val")]:
        ds = load_dataset(DERMNET_REPO, split=hf_split)
        names = ds.features["label"].names
        wanted = {i: DERMNET_MAP[n] for i, n in enumerate(names) if n in DERMNET_MAP}
        missing = set(DERMNET_MAP) - {names[i] for i in wanted}
        if missing:
            print(f"[WARN] DermNet classes not found: {missing}")

        # Choose row indices per class WITHOUT decoding images (fast)
        labels = ds["label"]
        per_class = {c: [] for c in set(DERMNET_MAP.values())}
        for idx, lab in enumerate(labels):
            if lab in wanted:
                per_class[wanted[lab]].append(idx)
        cap = max_per_class if our_split == "train" else max(1, max_per_class // 5)
        for cls, idxs in per_class.items():
            rng.shuffle(idxs)
            idxs = idxs[:cap]
            saved = 0
            for j, idx in enumerate(idxs):
                try:
                    _save(ds[int(idx)]["image"], os.path.join(out_dir, our_split, cls, f"dn_{hf_split}_{j:05d}.jpg"), max_side)
                    saved += 1
                except Exception as exc:  # noqa: BLE001 - skip corrupted images
                    print(f"[SKIP] {cls} #{idx}: {exc}")
            print(f"[DONE] DermNet {hf_split} -> {our_split}/{cls}: {saved} images")

    # ---------------- Healthy skin ----------------
    hds = load_dataset(HEALTHY_REPO, split="train")
    idxs = list(range(len(hds)))
    rng.shuffle(idxs)
    n_val = max(1, int(max_per_class * val_fraction_healthy))
    val_idxs = idxs[:n_val]
    train_idxs = idxs[n_val:n_val + max_per_class]
    for split_name, chosen in [("train", train_idxs), ("val", val_idxs)]:
        saved = 0
        for j, idx in enumerate(chosen):
            try:
                _save(hds[int(idx)]["image"], os.path.join(out_dir, split_name, "healthy", f"hs_{j:05d}.jpg"), max_side)
                saved += 1
            except Exception as exc:  # noqa: BLE001
                print(f"[SKIP] healthy #{idx}: {exc}")
        print(f"[DONE] Healthy -> {split_name}/healthy: {saved} images")

    _count(out_dir)
    print(f"[READY] Dataset saved in {out_dir}")


if __name__ == "__main__":
    a = parse_args()
    build(a.out_dir, a.max_per_class, a.val_fraction_healthy, a.max_side)
