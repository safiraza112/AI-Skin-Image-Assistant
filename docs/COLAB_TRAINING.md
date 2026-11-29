# Train the model on Google Colab (100% free)

Before you start: push this project to GitHub (see README §4) so Colab can download the scripts.

In Colab: **Runtime → Change runtime type → T4 GPU → Save**.
Every cell below is self-contained (re-imports + re-sets folders), so it still works after a Colab reset.
Everything is saved to your Google Drive, so nothing is lost if Colab disconnects.

---

## Cell 1 — Check GPU + mount Google Drive

```python
import tensorflow as tf
from google.colab import drive
drive.mount('/content/drive')
print('TensorFlow:', tf.__version__)
print('GPU:', tf.config.list_physical_devices('GPU') or 'NO GPU - change runtime to T4 GPU!')
```

## Cell 2 — Download the project scripts from GitHub

```python
import os
os.chdir('/content')
if os.path.isdir('/content/AI-Skin-Image-Assistant'):
    !cd /content/AI-Skin-Image-Assistant && git pull
else:
    !git clone https://github.com/safiraza112/AI-Skin-Image-Assistant.git
print(os.listdir('/content/AI-Skin-Image-Assistant/ml_training'))
```

You should see `prepare_dataset.py`, `train_mobilenetv2.py`, `convert_to_tflite.py`.

## Cell 3 — Build the dataset automatically (≈15–30 min, only once)

Downloads free public datasets from Hugging Face (DermNet + Healthy Skin) and saves
`train/` and `val/` folders for the 6 classes in your Drive.

```python
import os
from google.colab import drive
drive.mount('/content/drive')
!pip install -q datasets
os.chdir('/content/AI-Skin-Image-Assistant/ml_training')
!python prepare_dataset.py --out_dir /content/drive/MyDrive/skin_dataset --max_per_class 1500
```

At the end it prints `[COUNT]` lines for train and val. Every class should have images.
(If it was already built before, skip this cell.)

## Cell 4 — Look at a few images (sanity check)

```python
import os, random
import matplotlib.pyplot as plt
from PIL import Image
from google.colab import drive
drive.mount('/content/drive')
root = '/content/drive/MyDrive/skin_dataset/train'
classes = sorted(os.listdir(root))
fig, axes = plt.subplots(len(classes), 4, figsize=(10, 2.6 * len(classes)))
for r, cls in enumerate(classes):
    files = random.sample(os.listdir(os.path.join(root, cls)), 4)
    for c, f in enumerate(files):
        axes[r][c].imshow(Image.open(os.path.join(root, cls, f)))
        axes[r][c].set_title(cls); axes[r][c].axis('off')
plt.tight_layout(); plt.show()
```

## Cell 5 — Train + export the phone model (≈20–45 min on T4)

```python
import os
from google.colab import drive
drive.mount('/content/drive')
os.chdir('/content/AI-Skin-Image-Assistant/ml_training')
!python train_mobilenetv2.py \
    --data_dir /content/drive/MyDrive/skin_dataset \
    --output_dir /content/drive/MyDrive/skin_outputs \
    --epochs 12 --fine_tune_epochs 8 --batch_size 32
```

At the end you should see:
- `[RESULT] Validation accuracy: ...%` (write this number in your project report)
- `[DONE] .../skin_model.tflite`
- `[CHECK] max |TFLite - Keras| = 0.0000x (OK)`

If Colab disconnects during training, just run Cells 1, 2 and 5 again (the dataset is already in Drive).

## Cell 6 — Download the files

```python
import os
from google.colab import drive, files
drive.mount('/content/drive')
OUT = '/content/drive/MyDrive/skin_outputs'
print(os.listdir(OUT))
for name in ['skin_model.tflite', 'labels.json',
             'skin_cnn_model.h5', 'class_indices.json', 'model_info.json']:
    files.download(os.path.join(OUT, name))
```

(If the browser blocks multiple downloads, allow it, or download them from Drive → `skin_outputs`.)

## Where to put the files

| File | Copy into | Needed for |
|---|---|---|
| `skin_model.tflite`, `labels.json` | **`frontend/assets/models/`** | The phone app (on-device AI) — **required** |
| `skin_cnn_model.h5`, `class_indices.json`, `model_info.json` | `backend/models/` | Optional FastAPI server mode |

Then rebuild the APK: `flutter build apk --release`.

If you only have an old `.h5`, create the phone model with:
`!python /content/AI-Skin-Image-Assistant/ml_training/convert_to_tflite.py --model <path>/skin_cnn_model.h5 --class_indices <path>/class_indices.json --output_dir <path>`

---

## Notes for your project report

- **Data sources:** DermNet (via Hugging Face `WahajRaza/Dermnet`) for the 5 disease classes and
  `MegPaulson/Healthy_Skin` for healthy skin. Neither dataset page lists a licence, so use them for
  academic/non-commercial purposes only and cite them.
- **Class grouping:** DermNet folders are broader than our labels — "acne" also contains rosacea,
  "psoriasis" also contains lichen planus, "fungal" also contains candidiasis, "lesion" contains moles + melanoma.
- **Limitation:** healthy images come from a different source than the disease images, so the model may
  partly learn photo style. Test with your own photos and report this honestly.
- HAM10000 / ISIC (dermoscopy) can be added later to improve the `lesion` class.
