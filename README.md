# AI Skin Image Assistant

A mobile app that looks at a photo of your skin and gives **preliminary guidance** about common skin conditions. It shows the most likely condition, a confidence score, basic care tips, and tells you when to see a doctor.

>  This is a university project for learning and awareness only. It is **not** a medical diagnosis. Always consult a qualified dermatologist.

---

## Team Members

| Name | Seat No. | Role |
|------|----------|------|
| Safi Raza | BSE-24S-069 | Flutter app, login/signup, AI model, backend, database, GitHub setup |
| Jangiyan | BSE-24S-062 | Testing, reviewing and updating the README, documentation |

---

## What the app can do

- Sign up and log in (each user has their own scan history)
- Take a photo with the camera or upload one from the gallery
- Predict the skin condition with a confidence score
- Show care tips and when to visit a doctor
- Skin Encyclopedia with 6 conditions
- Scan History saved on the phone
- Works **offline** (the AI model runs on the phone)

**Conditions supported:** Acne, Eczema, Fungal infection (Ringworm), Psoriasis, Suspicious skin lesion, Healthy skin.

---

## Technologies Used

| Part | Technology |
|------|-----------|
| Mobile app | Flutter, Dart |
| AI model | MobileNetV2 (transfer learning), TensorFlow Lite |
| Backend (optional) | Python, FastAPI |
| Database | SQLite |
| Dataset | DermNet and Healthy Skin (Hugging Face) |
| Tools | VS Code, Google Colab, Git, GitHub Actions |

---

---

## Download the App (Android)

The APK is built automatically by GitHub Actions.

1. Open the **Actions** tab of this repo.
2. Click the latest green run, scroll to **Artifacts**, and download **SkinAssistant-apk**.
3. Extract the zip and copy `SkinAssistant.apk` to an Android phone (Android 8.0 or newer).
4. Tap it and install (allow "Install unknown apps" if asked).

---

## Run the Project on Your Computer

### 1. Flutter app

```bash
cd frontend
flutter create --project-name skin_assistant --org com.smiu --platforms android .
flutter pub get
flutter run
```

On Windows PowerShell, also set the minimum Android version once (needed for TensorFlow Lite):

```powershell
(Get-Content android\app\build.gradle.kts) -replace 'minSdk = flutter.minSdkVersion', 'minSdk = 26' | Set-Content android\app\build.gradle.kts
```

The AI model files `skin_model.tflite` and `labels.json` must be inside `frontend/assets/models/`. Download them from the **phone-model** artifact in GitHub Actions.

### 2. Backend (optional)

The app already works without a server. The FastAPI backend is only a backup.

```bash
cd backend
python -m venv venv
venv\Scripts\activate
pip install -r requirements.txt
uvicorn app.main:app --host 0.0.0.0 --port 8000
```

Then open http://127.0.0.1:8000/docs to test it.

---

## Project Structure

```
AI-Skin-Image-Assistant/
├── frontend/      Flutter app (screens, login, database, AI on phone)
├── backend/       FastAPI server (optional)
├── ml_training/   Scripts to prepare the dataset and train the model
├── docs/          Colab training guide and UI prototype
└── .github/       GitHub Actions: train model and build the APK
```

---

## How the Model Was Trained

1. Images were collected from the DermNet and Healthy Skin datasets.
2. Images were resized and augmented (rotation, flip, brightness).
3. A MobileNetV2 model was trained using transfer learning.
4. The model was converted to TensorFlow Lite so it can run on the phone.

Training steps are in `docs/COLAB_TRAINING.md`.

---

## Limitations

- Only 6 conditions are supported.
- Accuracy depends on photo quality, lighting and skin tone variety in the dataset.
- It cannot replace a doctor.

## Future Work

- More skin conditions and a larger dataset
- Better results for different skin tones
- Urdu language support

---

## Disclaimer

This app gives general information only. It does not diagnose or treat any disease. If you are worried about your skin, please visit a dermatologist.
