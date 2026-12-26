import 'localization.dart';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'predict_native.dart' if (dart.library.js_interop) 'predict_web.dart';

const general = 'Auto-detect';
const capsicum = 'Bell pepper';
const confirmPepper = 'Is this bell pepper (capsicum)?';
const pepperLimit =
    'Offline screening covers capsicum only. Black pepper and hot chilli are unsupported.';
bool needsPepperCheck(String crop, Scan result) =>
    crop == general && result.name == capsicum && result.confidence != 'Low';

const crops = [
  'Apple',
  'Blueberry',
  'Cherry',
  'Corn (maize)',
  'Grape',
  'Orange',
  'Peach',
  'Bell pepper',
  'Potato',
  'Raspberry',
  'Soybean',
  'Squash',
  'Strawberry',
  'Tomato',
];
// Model outputs follow the id2label order in assets/config.json.
const _cropIds = [
  0,
  0,
  0,
  0,
  1,
  2,
  2,
  3,
  3,
  3,
  3,
  4,
  4,
  4,
  4,
  5,
  6,
  6,
  7,
  7,
  8,
  8,
  8,
  9,
  10,
  11,
  12,
  12,
  13,
  13,
  13,
  13,
  13,
  13,
  13,
  13,
  13,
  13
];
const _labels = [
  'Apple scab',
  'Black rot',
  'Cedar apple rust',
  'Healthy',
  'Healthy',
  'Powdery mildew',
  'Healthy',
  'Gray leaf spot',
  'Common rust',
  'Northern leaf blight',
  'Healthy',
  'Black rot',
  'Esca',
  'Isariopsis leaf spot',
  'Healthy',
  'Citrus greening',
  'Bacterial spot',
  'Healthy',
  'Bacterial spot',
  'Healthy',
  'Early blight',
  'Late blight',
  'Healthy',
  'Healthy',
  'Healthy',
  'Powdery mildew',
  'Leaf scorch',
  'Healthy',
  'Bacterial spot',
  'Early blight',
  'Late blight',
  'Leaf mold',
  'Septoria leaf spot',
  'Spider mites',
  'Target spot',
  'Yellow leaf curl virus',
  'Mosaic virus',
  'Healthy',
];

typedef Scan = ({
  String name,
  String condition,
  String confidence,
  String treatment
});

Scan interpret(String crop, Float32List logits) {
  if (logits.length != _labels.length || logits.any((n) => !n.isFinite)) {
    throw const FormatException('Unexpected model output');
  }
  final best = logits.reduce((a, b) => a > b ? a : b);
  final index = logits.indexOf(best);
  final score = 1 / logits.fold<double>(0, (s, v) => s + math.exp(v - best));
  final match = crops[_cropIds[index]];
  if ((crop != general && match != crop) || score < 0.80) {
    return (
      name: crop == general ? "Leaf not identified" : crop,
      condition: 'Uncertain match',
      confidence: 'Low',
      treatment:
          'Centre a single leaf in good light. This plant or condition may be outside the 14 supported crops.'
    );
  }
  final label = _labels[index];
  final advice = switch (label) {
    'Healthy' =>
      'No matching disease detected. Check both sides of several leaves and monitor new growth.',
    'Spider mites' =>
      'Inspect leaf undersides for mites or fine webbing. Confirm the pest before treatment.',
    'Late blight' ||
    'Citrus greening' ||
    'Mosaic virus' ||
    'Yellow leaf curl virus' =>
      'Avoid moving affected plant material. Ask a local agricultural specialist to confirm the cause promptly.',
    _ =>
      'Check nearby leaves for similar marks. Keep tools clean and avoid wetting foliage. Confirm the cause before treatment.',
  };
  return (
    name: match,
    condition: label == 'Healthy' ? 'Appears healthy' : 'Possible $label',
    confidence: '${(100 * score).round()}% model score',
    treatment: advice
  );
}

Future<Scan> scan(Uint8List bytes, String crop) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final ui.Image image;
  try {
    image = (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
  const size = 224;

  final shortest = math.min(image.width, image.height).toDouble();
  try {
    final centre = await _view(image, shortest * size / 256);
    final full = await _view(image, shortest);
    return classifyFrame(centre, crop, wider: full);
  } finally {
    image.dispose();
  }
}

Future<Uint8List> _view(ui.Image image, double edge) async {
  const size = 224;
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawImageRect(
      image,
      ui.Rect.fromLTWH(
          (image.width - edge) / 2, (image.height - edge) / 2, edge, edge),
      const ui.Rect.fromLTWH(0, 0, 224, 224),
      ui.Paint()..filterQuality = ui.FilterQuality.low);
  final picture = recorder.endRecording();
  final resized = await picture.toImage(size, size);
  picture.dispose();
  final data = await resized.toByteData(format: ui.ImageByteFormat.rawRgba);
  resized.dispose();
  final rgba = data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  return rgba;
}

// Live frames and gallery photos use the same RGB input and model.
Future<Scan> classifyFrame(Uint8List rgba, String crop,
    {Uint8List? wider}) async {
  const area = 224 * 224;
  if (rgba.length != area * 4)
    throw const FormatException('Invalid camera frame');
  var total = 0.0, squares = 0.0;
  for (var i = 0; i < rgba.length; i += 16) {
    final brightness = (rgba[i] + 2 * rgba[i + 1] + rgba[i + 2]) / 4;
    total += brightness;
    squares += brightness * brightness;
  }
  const n = area ~/ 4;
  if (squares / n - (total / n) * (total / n) < 64) {
    return (
      name: 'No clear leaf',
      condition: 'Not enough detail',
      confidence: 'Low',
      treatment: 'Move closer to one leaf and check the lighting and focus.'
    );
  }
  final views = [
    await predict(_pixels(rgba)),
    await predict(_pixels(rgba, mirror: true)),
    if (wider != null) await predict(_pixels(wider)),
  ];
  return interpret(crop, averageScores(views));
}

Float32List _pixels(Uint8List rgba, {bool mirror = false}) {
  const area = 224 * 224;
  final input = Float32List(3 * area);
  for (int i = 0; i < area; i++) {
    final src = mirror ? i + 223 - 2 * (i % 224) : i;
    for (int c = 0; c < 3; c++) {
      input[c * area + i] = rgba[4 * src + c] / 127.5 - 1;
    }
  }
  return input;
}

// Average the raw model outputs before applying softmax once.
Float32List averageScores(List<Float32List> views) {
  if (views.isEmpty || views.any((v) => v.length != _labels.length)) {
    throw const FormatException('Invalid model output');
  }
  final scores = Float32List(_labels.length);
  for (var i = 0; i < scores.length; i++) {
    scores[i] =
        views.fold<double>(0, (sum, view) => sum + view[i]) / views.length;
  }
  return scores;
}

String previewText(String crop, Scan result, String lang) =>
    needsPepperCheck(crop, result)
        ? tr(lang, confirmPepper)
        : liveText(result, lang);

String liveText(Scan result, [String lang = 'en']) => result.confidence == 'Low'
    ? tr(lang, 'Centre one leaf in good light.')
    : '${tr(lang, result.name)} | ${tr(lang, result.condition)} | ${tr(lang, result.confidence)}';
