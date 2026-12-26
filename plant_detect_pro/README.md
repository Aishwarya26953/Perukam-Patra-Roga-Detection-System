# Plant Disease Detection - Flutter

Android and web share [lib/main.dart](lib/main.dart). Keep the Flutter package name
and Android application ID stable for existing imports and installations.

- [Offline classification](lib/offline.dart) uses [model.onnx](assets/model.onnx).
- [Android camera](lib/live_camera.dart) and [web camera](lib/photos_web.dart) feed the same classifier.
- [Local translations](lib/localization.dart) and [online result translation](lib/result_translator.dart) support the language selector.

See the [project guide](../README.md) for setup, testing, builds and supported crops.
