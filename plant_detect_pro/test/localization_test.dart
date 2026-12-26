import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plant_detect_pro/main.dart';
import 'package:plant_detect_pro/localization.dart';
import 'package:plant_detect_pro/offline.dart';
import 'package:plant_detect_pro/result_translator.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('every offline label, result and treatment uses the selected script',
      () {
    for (final lang in codes.skip(1)) {
      for (final entry in messages.entries) {
        expect(entry.value.length, 8);
        expect(hasScript(tr(lang, entry.key), lang), isTrue,
            reason: '$lang ${entry.key}');
      }
      for (final text in kStrings[lang]!.values) {
        expect(text, isNot(matches(RegExp('[A-Za-z]'))), reason: '$lang $text');
      }
      for (int i = 0; i < 38; i++) {
        final r = interpret(general, Float32List(38)..[i] = 20);
        for (final text in [r.name, r.condition, r.confidence, r.treatment]) {
          final translated = tr(lang, text);
          expect(hasScript(translated, lang), isTrue, reason: '$lang $text');
          expect(translated, isNot(matches(RegExp('[A-Za-z]'))));
        }
        expect(liveText(r, lang), isNot(matches(RegExp('[A-Za-z]'))));
      }
    }
  });
  test('handles older bilingual results and long Indic text', () async {
    final translator = ResultTranslator();
    final kn = tr('kn', 'Tomato');
    expect(
        await translator.translate('$kn (Tomato)', 'kn', 'kn',
            allowNetwork: false),
        kn);
    expect(await translator.translate(kn, 'kn', 'te', allowNetwork: false),
        tr('te', 'Tomato'));
    expect(
        await translator.translate('Early blight', 'te', 'te',
            allowNetwork: false),
        tr('te', 'Early blight'));
    final text = List.filled(100, kn).join(' ');
    final parts = translationParts(text);
    expect(parts.join(' '), text);
    expect(parts.every((v) => utf8.encode(v).length <= 480), isTrue);
  });
  testWidgets(
      'switch a saved diagnosis to Kannada, then Telugu and open history',
      (tester) async {
    final scan = interpret(general, Float32List(38)..[20] = 15);
    final result = DiagnosisResult(
        name: scan.name,
        condition: scan.condition,
        confidence: scan.confidence,
        treatment: scan.treatment,
        offline: true);
    final entry = HistoryEntry(timestamp: 12345, imagePath: '', result: result);
    SharedPreferences.setMockInitialValues({
      'offline_mode': true,
      'last_plant_result': jsonEncode(result.toJson()),
      'diagnosis_history': jsonEncode([entry.toJson()]),
    });
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const PlantDetectApp());
    await tester.pumpAndSettle();
    for (final code in ['kn', 'te']) {
      await tester.tap(find.byIcon(Icons.translate));
      await tester.pumpAndSettle();
      final label =
          kLanguages.firstWhere((lang) => lang['code'] == code)['label']!;
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
      for (final text in [
        scan.name,
        scan.condition,
        scan.treatment,
        'Offline mode',
        'Analyze offline'
      ]) {
        expect(find.text(tr(code, text)), findsOneWidget,
            reason: '$code $text');
      }
      expect(find.text('Potato'), findsNothing);
    }
    await tester.tap(find.byIcon(Icons.history));
    await tester.pumpAndSettle();
    expect(find.text(tr('te', 'Potato')), findsOneWidget);
    expect(find.textContaining(tr('te', scan.condition)), findsOneWidget);
  });
}
