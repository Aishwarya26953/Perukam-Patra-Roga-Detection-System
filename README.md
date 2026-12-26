# Plant Disease Detection

One Flutter project powers the Android app and the laptop interface. Both have a
language selector, live camera, gallery uploads, read-aloud results and local history.

## Start on this laptop

Double-click **[Start Plant Detect.cmd](Start%20Plant%20Detect.cmd)** in this folder.
Keep its terminal open. The app opens at [127.0.0.1:5175](http://127.0.0.1:5175/).
Run it again to reopen the same app. Press Ctrl+C in the original terminal to stop it.

| Task | From the project root |
| --- | --- |
| Launch the laptop app | `python start_laptop.py` |
| Rebuild the laptop app | `python start_laptop.py --build web` |
| Build the Android installer | `python start_laptop.py --build android` |
| Build both from the same code | `python start_laptop.py --build all` |
| Test the launcher | `python -m unittest discover -s tests` |
| Test Flutter | `cd plant_detect_pro` then `flutter test` |

The laptop launcher reads `plant_detect_pro/build/web` and builds it if files are
missing or older than the Flutter sources. A ready build needs only Python 3
and a modern browser. Initial builds require Flutter with web support and
internet for dependencies. Android builds also require the Android SDK and JDK.
Use `flutter doctor` to check a new development machine.

## Download on Android

[Download the latest Android APK](https://github.com/Aishwarya26953/Perukam-Patra-Roga-Detection-System/releases/latest/download/plant-disease-detection.apk)
from GitHub Releases. To publish a new download, update the version in
[pubspec.yaml](plant_detect_pro/pubspec.yaml), push a matching `v*` tag, and
GitHub Actions will build and attach the APK.

Android may ask you to allow installation from your browser. The current
Android configuration uses a debug signing key; APKs built on different GitHub
Actions runners may not be installable as updates over each other. Uninstalling
an older copy can erase its saved history.

## Run a scan

1. Select a language. Available voices depend on device settings.
2. Choose a mode. Online analysis sends the photo to the hosted FastAPI backend
   for Gemini analysis. Offline analysis uses the bundled model on the device.
3. Centre one clearly lit leaf in the camera or select a gallery image.
   In offline mode, the camera previews predictions and gallery analysis starts
   immediately. Capture a photo to save a result. Live preview frames are discarded.
4. Review the result and treatment guidance. History is local to the device or
   browser profile and address. Translating free-form online results may need internet.

The laptop runs local inference through OpenCV and NumPy when installed, with
bundled browser inference as a fallback. Android uses ONNX Runtime directly.
Neither offline path requires a Gemini key or a running Render service.

### Model coverage

The offline classifier has [38 labels](plant_detect_pro/assets/config.json)
across apple, blueberry, cherry, maize, grape, orange, peach, bell pepper,
potato, raspberry, soybean, squash, strawberry and tomato. Blueberry, raspberry
and soybean have only healthy examples. Black pepper, hot chilli and guava
are outside the model. Confirm capsicum when prompted. Choose **No / unsure**
if the plant is different.

The app checks two views for live frames and three for photos. Low scores or
a mismatch with the selected crop give an uncertain result. A score is not a
verified probability of disease. Unfamiliar plants can still be misidentified.
Confirm treatment decisions with an agricultural specialist.

## Development

| Location | Purpose |
| --- | --- |
| [plant_detect_pro](plant_detect_pro/) | Shared Flutter UI, local model, fonts, languages and platform code |
| [backend](backend/) | FastAPI service for online Gemini analysis |
| [start_laptop.py](start_laptop.py) | Loopback web server, optional local inference and build commands |
| [frontend](frontend/) | Existing npm launch commands and original React interface |

From `frontend`, use `npm start` for the same laptop launcher, `npm run dev`
for Flutter development on port 5173, or `npm run dev:local` for Flutter with
local FastAPI on port 5174. Each address has separate browser storage.
The optional local API still uses Gemini and needs internet.

### Optional local FastAPI setup on Windows

From the project root, run the following once. If you already have
`backend/.env`, keep it.

```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
if (!(Test-Path .env)) { Copy-Item .env.example .env }
```

Set `GEMINI_API_KEY` in the local `.env`. Never commit credentials.
Run `npm run dev:local` from `frontend` and visit
[Swagger UI](http://127.0.0.1:8000/docs). No deployment is needed to test locally.

### Credits

The offline model is the [ONNX Community MobileNetV2 conversion](https://huggingface.co/onnx-community/mobilenet_v2_1.0_224-plant-disease-identification-ONNX)
of [Linkanjarad's PlantVillage classifier](https://huggingface.co/linkanjarad/mobilenet_v2_1.0_224-plant-disease-identification).
The model license field is "other". Confirm redistribution terms before publication.
Model SHA256 is `c209f96f0a87a265b0ff6765c2e84d48038a7d8b8692d7629445b4513c344eb7`.
See the [runtime license](plant_detect_pro/web/ort/LICENSE.txt) and
[font license](plant_detect_pro/assets/fonts/OFL.txt).
