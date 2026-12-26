import 'localization.dart';
import 'dart:async';
import 'dart:math' as math;
import 'offline.dart' as local;
// IndexedDB keeps full photos outside the small shared_preferences quota.
// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:convert';
import 'dart:html' as html;
import 'dart:indexed_db';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

final _database = html.window.indexedDB!.open('plant-detect', version: 1,
    onUpgradeNeeded: (event) {
  (event.target as Request).result.createObjectStore('photos');
});

Future<String> savePhoto(XFile photo) async {
  final key = DateTime.now().microsecondsSinceEpoch.toString();
  try {
    final bytes = await photo.readAsBytes();
    final tx = (await _database).transaction('photos', 'readwrite');
    await tx.objectStore('photos').put(bytes, key);
    await tx.completed;
    return key;
  } catch (_) {
    // Private browsing may disable storage. Keep the active upload usable.
    return '';
  }
}

Future<Uint8List?> _read(String key) async {
  if (key.isEmpty) return null;
  try {
    final tx = (await _database).transaction('photos', 'readonly');
    return await tx.objectStore('photos').getObject(key) as Uint8List?;
  } catch (_) {
    return null;
  }
}

Future<XFile?> loadPhoto(String key) async {
  final bytes = await _read(key);
  return bytes == null ? null : XFile.fromData(bytes, name: 'leaf.jpg');
}

Future<void> prunePhotos(Set<String> keep) async {
  try {
    final tx = (await _database).transaction('photos', 'readwrite');
    final store = tx.objectStore('photos');
    await for (final cursor in store.openCursor(autoAdvance: true)) {
      if (!keep.contains(cursor.key)) await cursor.delete();
    }
    await tx.completed;
  } catch (_) {
    // The user may have blocked browser storage.
  }
}

Widget preview(XFile photo) => Image.network(photo.path, fit: BoxFit.contain);
Widget thumbnail(String key) => SizedBox.square(
      dimension: 56,
      child: FutureBuilder<Uint8List?>(
        future: _read(key),
        builder: (_, snap) => snap.hasData
            ? Image.memory(snap.data!, fit: BoxFit.cover, cacheWidth: 112)
            : const Icon(Icons.eco),
      ),
    );

Future<XFile?> takePhoto(BuildContext context, ImagePicker picker,
        {String? liveCrop}) =>
    showDialog<XFile>(context: context, builder: (_) => _Webcam(liveCrop));

class _Webcam extends StatefulWidget {
  final String? crop;
  const _Webcam(this.crop);
  @override
  State<_Webcam> createState() => _WebcamState();
}

class _WebcamState extends State<_Webcam> {
  html.VideoElement? _video;
  html.MediaStream? _stream;
  String? _error;
  bool _ready = false;
  String get _lang => Localizations.localeOf(context).languageCode;
  String _l(String text) => tr(_lang, text);
  String _label = 'Starting camera...';
  Timer? _next;

  Future<void> _sample() async {
    final video = _video!;
    if (!mounted || _stream == null) return;
    try {
      final w = video.videoWidth, h = video.videoHeight;
      final side = math.min(w, h) * 224 / 256;
      final canvas = html.CanvasElement(width: 224, height: 224);
      canvas.context2D.drawImageScaledFromSource(
          video, (w - side) / 2, (h - side) / 2, side, side, 0, 0, 224, 224);
      final pixels = canvas.context2D.getImageData(0, 0, 224, 224).data;
      final scan = await local.classifyFrame(
          Uint8List.view(pixels.buffer, pixels.offsetInBytes, pixels.length),
          widget.crop!);
      if (mounted)
        setState(() => _label = local.previewText(widget.crop!, scan, _lang));
    } catch (_) {
      if (mounted) setState(() => _label = 'Capture a photo to retry.');
    }
    if (mounted && _stream != null) {
      _next = Timer(const Duration(milliseconds: 700), _sample);
    }
  }

  Future<void> _start(Object element) async {
    final video = element as html.VideoElement;
    _video = video;
    video.muted = true;
    video.setAttribute('playsinline', '');
    video.style.cssText =
        'width:100%;height:100%;object-fit:contain;pointer-events:none';
    try {
      final stream = await html.window.navigator.mediaDevices!.getUserMedia({
        'video': {
          'width': {'ideal': 1280},
          'height': {'ideal': 720}
        },
        'audio': false,
      });
      if (!mounted) {
        for (final track in stream.getTracks()) {
          track.stop();
        }
        return;
      }
      _stream = stream;
      video.srcObject = stream;
      await video.play();
      if (mounted) setState(() => _ready = true);
      if (mounted && widget.crop != null) unawaited(_sample());
    } catch (error) {
      _stop();
      if (!mounted) return;

      setState(() {
        _error = 'Check camera access and try again.';
      });
    }
  }

  void _stop() {
    _next?.cancel();
    _stream?.getTracks().forEach((track) => track.stop());
    _stream = null;
    _video?.srcObject = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  void _capture() {
    final video = _video!;
    if (video.videoWidth == 0 || video.readyState < 2) return;
    final canvas =
        html.CanvasElement(width: video.videoWidth, height: video.videoHeight);
    canvas.context2D.drawImage(video, 0, 0);
    final data = canvas.toDataUrl('image/jpeg', 0.9);
    final photo = XFile.fromData(base64Decode(data.split(',').last),
        mimeType: 'image/jpeg', name: 'leaf.jpg');
    _stop();
    Navigator.pop(context, photo);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1F),
        contentPadding: const EdgeInsets.all(16),
        content: SizedBox(
          width: 520,
          height: 290,
          child: Stack(fit: StackFit.expand, children: [
            HtmlElementView.fromTagName(
                tagName: 'video', onElementCreated: _start),
            if (!_ready)
              Center(
                  child: _error == null
                      ? const CircularProgressIndicator()
                      : Text(_l(_error!), textAlign: TextAlign.center)),
          ]),
        ),
        actions: [
          if (widget.crop != null && _ready)
            SizedBox(
                width: 300,
                child: Text(_l(_label),
                    style: const TextStyle(color: Colors.lightGreenAccent))),
          IconButton(
            tooltip: MaterialLocalizations.of(context).cancelButtonLabel,
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
          IconButton.filled(
            tooltip: _l('Capture photo'),
            onPressed: _ready ? _capture : null,
            icon: const Icon(Icons.camera_alt),
          ),
        ],
      );
}
