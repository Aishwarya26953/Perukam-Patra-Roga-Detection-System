import 'localization.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'offline.dart' as local;

// Sample only the centre of the camera buffer, with the same field of view
// as the still-image pipeline. CameraX can pad rows and interleave chroma.
Uint8List cameraPixels(CameraImage frame, int rotation) {
  final planes = frame.planes;
  final side = math.min(frame.width, frame.height) * 224 / 256;
  final rgba = Uint8List(224 * 224 * 4);
  int sample(Plane plane, int x, int y) =>
      plane.bytes[y * plane.bytesPerRow + x * (plane.bytesPerPixel ?? 1)];
  for (int j = 0; j < 224; j++) {
    final y = (frame.height / 2 + (j - 111.5) * side / 224).floor();
    for (int i = 0; i < 224; i++) {
      final x = (frame.width / 2 + (i - 111.5) * side / 224).floor();
      final offset = 4 *
          switch (rotation) {
            90 => i * 224 + 223 - j,
            180 => (223 - j) * 224 + 223 - i,
            270 => (223 - i) * 224 + j,
            _ => j * 224 + i,
          };
      final l = (sample(planes[0], x, y) - 16) * 298;
      final u = sample(planes[1], x ~/ 2, y ~/ 2) - 128;
      final v = sample(planes[2], x ~/ 2, y ~/ 2) - 128;
      rgba[offset] = ((l + 409 * v + 128) >> 8).clamp(0, 255);
      rgba[offset + 1] = ((l - 100 * u - 208 * v + 128) >> 8).clamp(0, 255);
      rgba[offset + 2] = ((l + 516 * u + 128) >> 8).clamp(0, 255);
      rgba[offset + 3] = 255;
    }
  }
  return rgba;
}

class LiveCamera extends StatefulWidget {
  final String crop;
  const LiveCamera(this.crop, {super.key});
  @override
  State<LiveCamera> createState() => _LiveCameraState();
}

class _LiveCameraState extends State<LiveCamera> with WidgetsBindingObserver {
  CameraController? _camera;
  bool _busy = false, _capturing = false, _ready = false;
  String get _lang => Localizations.localeOf(context).languageCode;
  String _l(String text) => tr(_lang, text);
  String _label = 'Starting camera...';
  final _clock = Stopwatch()..start();
  int _next = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  Future<void> _start() async {
    try {
      final devices = await availableCameras();
      if (!mounted) return;
      final desc = devices.firstWhere(
          (d) => d.lensDirection == CameraLensDirection.back,
          orElse: () => devices.first);
      final camera = CameraController(desc, ResolutionPreset.high,
          enableAudio: false, imageFormatGroup: ImageFormatGroup.yuv420);
      _camera = camera;
      await camera.initialize();
      if (!mounted) return;
      setState(() {
        _ready = true;
        _label = 'Centre one leaf in good light.';
      });
      await camera.startImageStream(_analyse);
    } catch (_) {
      if (mounted)
        setState(() => _label = _ready
            ? 'Capture a photo to retry.'
            : 'Check camera access and try again.');
    }
  }

  Future<void> _analyse(CameraImage image) async {
    if (!mounted || _busy || _capturing || _clock.elapsedMilliseconds < _next)
      return;
    _busy = true;
    try {
      final pixels =
          cameraPixels(image, _camera!.description.sensorOrientation);
      final result = await local.classifyFrame(pixels, widget.crop);
      if (mounted)
        setState(() => _label = local.previewText(widget.crop, result, _lang));
    } catch (_) {
      if (mounted) setState(() => _label = 'Capture a photo to retry.');
    } finally {
      _next = _clock.elapsedMilliseconds + 650;
      _busy = false;
    }
  }

  Future<void> _capture() async {
    final camera = _camera!;
    setState(() => _capturing = true);
    try {
      if (camera.value.isStreamingImages) await camera.stopImageStream();
      final file = await camera.takePicture();
      if (mounted) Navigator.pop(context, file);
    } catch (_) {
      if (mounted)
        setState(() {
          _capturing = false;
          _label = 'Capture a photo to retry.';
        });
      if (mounted && !camera.value.isStreamingImages) {
        try {
          await camera.startImageStream(_analyse);
        } catch (_) {}
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused &&
        mounted &&
        ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _camera?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: Text(_l('Live camera'))),
      body: SafeArea(
          child: Column(children: [
        Expanded(
            child: Center(
                child: _ready
                    ? CameraPreview(_camera!)
                    : const Icon(Icons.camera_alt, size: 56))),
        Padding(
            padding: const EdgeInsets.all(12),
            child: Text(_l(_label),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.lightGreenAccent, fontSize: 17))),
        Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: FilledButton.icon(
                onPressed: _ready && !_capturing ? _capture : null,
                icon: const Icon(Icons.camera_alt),
                label: Text(_l('Capture and analyze')))),
      ])));
}
