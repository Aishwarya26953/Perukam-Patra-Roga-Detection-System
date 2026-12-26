# Plant Disease Detection System

An AI-powered plant disease detection app built with Flutter, FastAPI, and Google Gemini. Analyze leaf images online with Gemini or offline with a MobileNetV2 model bundled in the app.

## 🚀 Features

- Online plant and disease analysis with treatment guidance
- Offline image classification on Android and in the browser
- Live camera preview and gallery image analysis
- 38 model labels across 14 supported crops
- Multiple languages and read-aloud results
- Diagnosis history stored locally on the device or in the browser
- Shared Flutter app for Android and the laptop
- Automatic Android APK builds published through GitHub Releases

## 📱 Download Android APK

[⬇️ Download Plant Disease Detection](https://github.com/Aishwarya26953/Perukam-Patra-Roga-Detection-System/releases/latest/download/plant-disease-detection.apk)

Open the downloaded APK on your Android device. Android may ask you to allow installation from your browser. APKs use the current debug signing configuration, so installing a later release may require uninstalling an earlier copy and can erase its saved history.

## 🌐 Live Backend

- [Backend API documentation](https://plant-detect-pro-3.onrender.com/docs)
- [Backend source code](backend/)

Online analysis sends the selected image to the FastAPI backend and Gemini. The Render service may take time to wake after inactivity. Offline analysis runs on the device or in the browser and does not require the online backend.

## 🛠️ Technology Stack

| Component | Technology |
| --- | --- |
| Mobile and web app | Flutter, Dart |
| Online API | Python, FastAPI |
| Online AI | Google Gemini |
| Offline model | MobileNetV2, ONNX |
| Android inference | ONNX Runtime |
| Browser inference | ONNX Runtime Web |
| Laptop inference | OpenCV, NumPy, with browser fallback |
| Backend hosting | Render |
| CI/CD and downloads | GitHub Actions, GitHub Releases |
| Version control | Git, GitHub |

## 🏗️ System Architecture

```text
                         ┌─ Online ─ FastAPI on Render ─ Gemini
Flutter app (Android/web)┤
                         └─ Offline ─ Bundled ONNX model ─ Diagnosis
```

## ⚙️ Build and Deployment

GitHub Actions builds an Android APK when a version tag beginning with `v` is pushed. The workflow publishes the APK to GitHub Releases, where the download link above always points to the latest release.

To publish an update:

1. Update the app version in [pubspec.yaml](plant_detect_pro/pubspec.yaml).
2. Commit and push the changes.
3. Push a matching tag, for example `v1.2.4+8`.

To build locally, install Flutter, the Android SDK, and a JDK, then run:

```powershell
python start_laptop.py --build android
```

## 📌 Usage

1. Open the app and select a language.
2. Choose online analysis or turn on **Offline mode**. Offline mode lets you choose a supported crop.
3. Centre a single, well-lit leaf in the camera or select a photo from the gallery.
4. Review the diagnosis and treatment guidance. You can listen to the result or revisit it from local history.

In offline mode, the camera can preview predictions; capture a photo to save a result. Gallery photos are analyzed immediately.

## 💻 Run on a Laptop

Double-click [Start Plant Detect.cmd](Start%20Plant%20Detect.cmd) from the project folder. Keep its terminal open; the app opens at [127.0.0.1:5175](http://127.0.0.1:5175/). To start it from a terminal, run:

```powershell
python start_laptop.py
```

The first build needs Flutter and internet access. Later starts use the generated web build.

### Optional local FastAPI backend

The app uses the hosted backend by default. To run the API locally, create `backend/.env` with your `GEMINI_API_KEY`, then install and start the service:

```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe main.py
```

Never commit API keys. From `frontend`, `npm run dev:local` starts the Flutter app configured to use the local backend.

## ⚠️ Limitations

- Online analysis needs internet access and is subject to Render availability and Gemini quotas.
- Offline classification covers only 14 crops and 38 labels. Black pepper, hot chilli, and guava are not supported; blueberry, raspberry, and soybean have only healthy labels.
- An unfamiliar plant or unclear image may be misidentified. A model score is not a verified probability of disease.
- Treat results as guidance, not a confirmed diagnosis; consult an agricultural specialist before making treatment decisions.

## 📚 Model and Licenses

The offline model is the [ONNX Community MobileNetV2 conversion](https://huggingface.co/onnx-community/mobilenet_v2_1.0_224-plant-disease-identification-ONNX) of [Linkanjarad's PlantVillage classifier](https://huggingface.co/linkanjarad/mobilenet_v2_1.0_224-plant-disease-identification). The model card lists its license as “other”; redistribution permission was confirmed by the project owner. Model SHA-256: `c209f96f0a87a265b0ff6765c2e84d48038a7d8b8692d7629445b4513c344eb7`.

See the [ONNX Runtime license](plant_detect_pro/web/ort/LICENSE.txt) and [font license](plant_detect_pro/assets/fonts/OFL.txt).
