import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plant_detect_pro/main.dart';
import 'package:plant_detect_pro/offline.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('both capsicum categories require confirmation only in auto mode', () {
    for (final index in [18, 19]) {
      final result = interpret(general, Float32List(38)..[index] = 10);
      expect(needsPepperCheck(general, result), isTrue);
      expect(needsPepperCheck(capsicum, result), isFalse);
      expect(previewText(general, result, 'en'), confirmPepper);
      expect(
          previewText(general, result, 'kn'), isNot(contains('Bell pepper')));
    }
  });
  test('conflicting views are held back and crop mismatch is never relabelled',
      () {
    final a = Float32List(38)..[18] = 12;
    final b = Float32List(38)..[37] = 12;
    expect(interpret(general, averageScores([a, b])).confidence, 'Low');
    expect(interpret(capsicum, averageScores([b, b, b])).confidence, 'Low');
    expect(interpret(general, averageScores([a, a, a])).name, capsicum);
  });

  test('reject uncertain or inconsistent classifications', () {
    final scores = Float32List(38);
    expect(interpret('Tomato', scores).condition, 'Uncertain match');
    scores[20] = 12;
    expect(interpret('Tomato', scores).condition, 'Uncertain match');
    expect(interpret('Potato', scores).condition, 'Possible Early blight');
    for (var i = 0; i < 38; i++) {
      final vector = Float32List(38)..[i] = 20;
      expect(
          crops.where((c) => interpret(c, vector).confidence != 'Low').length,
          1);
    }
  });
  test('blank frames do not trigger a diagnosis', () async {
    final check = await classifyFrame(Uint8List(224 * 224 * 4), general);
    expect(check.condition, 'Not enough detail');
  });
  testWidgets('auto-detect sends frames through model without crop selection',
      (tester) async {
    const channel = MethodChannel('plant/offline');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'predict');
      expect((call.arguments as Float32List).length, 3 * 224 * 224);
      return Float32List(38)..[20] = 12;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final pixels = Uint8List(224 * 224 * 4);
    pixels.fillRange(0, pixels.length ~/ 2, 255);
    final check = await classifyFrame(pixels, general);
    expect(check.name, 'Potato');
    expect(liveText(check), contains('Early blight'));
  });
  testWidgets('offline switch persists and keeps a crop choice explicit',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const PlantDetectApp());
    await tester.pumpAndSettle();
    expect(find.text('Run AI Diagnosis'), findsOneWidget);
    await tester.tap(find.text('Offline mode'));
    await tester.pumpAndSettle();
    expect(
        (await SharedPreferences.getInstance()).getBool('offline_mode'), true);
    expect(find.text('Analyze offline'), findsOneWidget);
    await tester.tap(find.text(general).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apple').last);
    await tester.pumpAndSettle();
    expect(find.text('Analyze offline'), findsOneWidget);
    await tester.tap(find.text('Offline mode'));
    await tester.pumpAndSettle();
    expect(find.text('Run AI Diagnosis'), findsOneWidget);
  });
}
