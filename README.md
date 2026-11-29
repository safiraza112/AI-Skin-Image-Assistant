# AI Skin Image Assistant

**SMI University — Dept. of Software Engineering — Final Year Project**
Developer: **Safi Raza (BSE-24S-069)** • Supervisor: **Miss Iqra Iqbal**

A Flutter mobile app that captures/uploads a skin photo and analyzes it with a **MobileNetV2** CNN
**running on the phone itself (TensorFlow Lite)** — free, offline, no server or hosting needed.
It shows a triage report (confidence, urgency, top‑3 differential, care tips, red flags).
Scan history is stored locally in **SQLite**. The Python **FastAPI** backend is kept as an optional
server mode (and automatic fallback when the phone model is missing).

> ⚠️ Preliminary educational screening only — not a medical diagnosis.

---

## ⚡ Easiest way: let GitHub train the model and build the APK (free, nothing to install except Git)

This repo has a GitHub Actions workflow (`.github/workflows/build-apk.yml`) that, on every push:
1. downloads a small free sample dataset (DermNet + Healthy Skin from Hugging Face),
2. trains the MobileNetV2 model and converts it to TensorFlow Lite,
3. builds the Android APK with the model inside (AI runs on the phone, offline),
4. publishes `SkinAssistant.apk` on the **Releases** page.

Steps :
1. Make the GitHub repo **Public** (Actions minutes are unlimited/free for public repos).
2. Push the project (see §4 below).
3. Open the repo → **Actions** tab → wait for "Train model & build APK" to turn green
   (first run ≈ 40–70 min because of training; later runs ≈ 10 min, the model is cached).
4. On any Android 8.0+ phone open:
   `https://github.com/safiraza112/AI-Skin-Image-Assistant/releases/latest/download/SkinAssistant.apk`
   → download → Install (allow "Install unknown apps").

Share that link with anyone — it always points to the newest APK.

To train a better model later (more images, Colab GPU), put your own `skin_model.tflite` + `labels.json`
in `frontend/assets/models/` and push — the workflow then uses yours and skips training.

---

## Project structure

```
AI-Skin-Image-Assistant/
├── backend/                      # Python FastAPI server
│   ├── app/
│   │   ├── __init__.py
│   │   ├── main.py               # API routes (/health, /predict, /conditions, /model-info)
│   │   ├── model_handler.py      # image validation, model loading, class_indices mapping, fallback
│   │   └── guidance_db.py        # clinical guidance text for the 6 classes
│   ├── models/                   # put skin_cnn_model.h5 + class_indices.json + model_info.json here
│   ├── tests/test_api.py         # pytest API tests
│   ├── requirements.txt          # full install (with TensorFlow)
│   ├── requirements-lite.txt     # no TensorFlow (demo/heuristic mode only)
│   ├── requirements-dev.txt      # pytest + httpx
│   └── Procfile                  # for Render/Heroku-style hosting
├── .github/workflows/build-apk.yml   # free cloud training + APK build + release
├── ml_training/
│   ├── prepare_dataset.py        # downloads + organises the free 6-class dataset (Colab)
│   ├── train_mobilenetv2.py      # Colab training script (exports .tflite + labels.json + .h5)
│   └── convert_to_tflite.py      # .h5 -> skin_model.tflite (phone model)
├── frontend/                     # Flutter app
│   ├── pubspec.yaml
│   ├── analysis_options.yaml
│   ├── assets/models/            # put skin_model.tflite + labels.json here
│   ├── android/app/src/main/AndroidManifest.xml   # INTERNET + cleartext http
│   ├── android/app/proguard-rules.pro             # keeps TFLite classes in release APK
│   ├── lib/
│   │   ├── main.dart
│   │   ├── theme/app_theme.dart
│   │   ├── data/conditions_data.dart
│   │   ├── models/prediction_result.dart, scan_record.dart
│   │   ├── services/api_service.dart, database_service.dart, image_service.dart, settings_service.dart
│   │   ├── state/app_state.dart
│   │   ├── widgets/common.dart, skin_pattern.dart, condition_detail_sheet.dart, export_summary_dialog.dart
│   │   └── screens/onboarding, main_shell, home, scan, results, library, history, profile
│   └── test/widget_test.dart
└── docs/
    ├── COLAB_TRAINING.md         # step-by-step Colab cells
    └── ui_prototype.html         # approved 7-screen UI prototype
```

---

## Requirements

| Tool | Version |
|------|---------|
| Python | **3.11 or 3.12** (TensorFlow 2.19 + numpy 1.26 do not support 3.13) |
| Flutter | **3.24 or newer** (`flutter --version`) |
| Android Studio | with an Android emulator, or a real Android phone with USB debugging |

---

## 1) Train the model (Google Colab)

Follow **[docs/COLAB_TRAINING.md](docs/COLAB_TRAINING.md)**. At the end copy
`skin_model.tflite` + `labels.json` into **`frontend/assets/models/`** (phone model, required) and
optionally `skin_cnn_model.h5`, `class_indices.json`, `model_info.json` into `backend/models/`.

> You can run the whole app **before** training — the backend then uses `heuristic_fallback`
> demo mode and the report shows a yellow "Demo mode" note.

---

## 2) Run the FastAPI backend (Windows PowerShell)

```powershell
cd backend
py -3.11 -m venv venv
.\venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
pip install -r requirements.txt            # or: pip install -r requirements-lite.txt  (no TensorFlow)
pip install -r requirements-dev.txt
python -m pytest -q                        # should print: 8 passed
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```

macOS / Linux: `python3.11 -m venv venv && source venv/bin/activate` instead.

Check in your browser:
- http://127.0.0.1:8000/health → `"status": "online"` and `inference_mode`
- http://127.0.0.1:8000/docs → try **POST /predict** with an image

If PowerShell blocks `Activate.ps1`: `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`

---

## 3) Run the Flutter app

```powershell
cd frontend
flutter create --project-name skin_assistant --org com.smiu --platforms android,ios .
# TensorFlow Lite needs Android 8.0+ (API 26):
(Get-Content android\app\build.gradle.kts) -replace 'minSdk = flutter.minSdkVersion', 'minSdk = 26' | Set-Content android\app\build.gradle.kts
flutter pub get
flutter analyze
flutter test
flutter run
```

`flutter create .` only **adds** the missing platform files (android/ios Gradle, icons, MainActivity).
It does **not** overwrite our `lib/`, `pubspec.yaml`, `test/` or `AndroidManifest.xml`.

### Backend URL (Profile tab → Backend API URL)

| Where the app runs | URL |
|---|---|
| Android **emulator** | `http://10.0.2.2:8000` (default) |
| **Real phone** (same Wi‑Fi as PC) | `http://<PC-Wi-Fi-IP>:8000` — find IP with `ipconfig` (IPv4 Address) |
| Deployed server | `https://your-app.onrender.com` |

Tap **Test Connection** → green "Connected" message.
Real phone not connecting? Allow port 8000 in Windows Firewall:

```powershell
netsh advfirewall firewall add rule name="FastAPI 8000" dir=in action=allow protocol=TCP localport=8000
```

### iOS (only on a Mac)

Add to `frontend/ios/Runner/Info.plist` inside `<dict>`:

```xml
<key>NSCameraUsageDescription</key>
<string>Camera is used to capture skin photos for AI screening.</string>
<key>NSPhotoLibraryUsageDescription</key>
<string>Photo library is used to upload skin photos for AI screening.</string>
<key>NSAppTransportSecurity</key>
<dict><key>NSAllowsArbitraryLoads</key><true/></dict>
```

---

## 3b) Build the APK for any Android phone

```powershell
cd frontend
flutter build apk --release
```
APK: `frontend\build\app\outputs\flutter-apk\app-release.apk` — share it to any Android 8.0+ phone
(WhatsApp, Drive, USB) and install. With `skin_model.tflite` bundled, the AI works **offline** with no server.

> iPhone: APK files only run on Android. An iPhone build needs a Mac with Xcode
> (and a paid Apple Developer account to share the app with others).

## 4) Push to GitHub

```powershell
cd AI-Skin-Image-Assistant          # project root (where README.md is)
git init
git add .
git commit -m "AI Skin Image Assistant: FastAPI backend, MobileNetV2 training, Flutter app"
git branch -M main
git remote add origin https://github.com/safiraza112/AI-Skin-Image-Assistant.git
git pull origin main --allow-unrelated-histories   # only if the GitHub repo already has files
git push -u origin main
```

If `git remote add` says "remote origin already exists": `git remote set-url origin https://github.com/safiraza112/AI-Skin-Image-Assistant.git`

---

## Troubleshooting

| Problem | Fix |
|---|---|
| App says "Cannot reach the AI server" | Backend running with `--host 0.0.0.0`? Correct URL in Profile? Same Wi‑Fi? Firewall rule? |
| `400 The uploaded file is not a valid or supported image` | Corrupted / non-image file (HEIC not supported) — use JPG/PNG. This is the expected clean error. |
| `/health` shows `heuristic_fallback` | Model files missing in `backend/models/`, or TensorFlow not installed — see `fallback_reason`. |
| `Model has N outputs but class_indices.json lists M` | Copy the `class_indices.json` from the **same** training run as the `.h5`. |
| TensorFlow install fails | Use Python 3.11/3.12; match the TF version used in Colab. |
| Gradle warning about NDK version | In `frontend/android/app/build.gradle.kts` set `ndkVersion = "27.0.12077973"` inside `android { }`. |
| Camera does nothing on emulator | Emulator camera may be disabled — use **Gallery Upload** or the **Demo Samples**. |

---

## API reference

`POST /predict` (multipart/form-data)

| Field | Type | Example |
|---|---|---|
| `file` | image (JPG/PNG/WebP/BMP, ≤10 MB) | skin.jpg |
| `body_area` | text | `Face / Neck` |
| `duration` | text | `2–4 Weeks` |
| `symptoms` | comma-separated text | `Itching, Redness` |

Errors: `400` invalid/corrupted/empty/tiny image or missing file • `413` larger than 10 MB.
