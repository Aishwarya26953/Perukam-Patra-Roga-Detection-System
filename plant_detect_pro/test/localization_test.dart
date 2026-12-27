import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plant_detect_pro/main.dart';
import 'package:plant_detect_pro/localization.dart';
import 'package:plant_detect_pro/result_translator.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('every translated label uses the selected script', () {
    for (final lang in codes.skip(1)) {
      for (final entry in messages.entries) {
        expect(entry.value.length, 8);
        expect(hasScript(tr(lang, entry.key), lang), isTrue,
            reason: '$lang ${entry.key}');
      }
      for (final text in kStrings[lang]!.values) {
        expect(text, isNot(matches(RegExp('[A-Za-z]'))), reason: '$lang $text');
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
    final result = DiagnosisResult(
        name: 'Potato',
        condition: 'Early blight',
        confidence: 'High',
        treatment: 'Tomato',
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
    expect(find.text("Offline mode"), findsNothing);
    for (final code in ['kn', 'te']) {
      await tester.tap(find.byIcon(Icons.translate));
      await tester.pumpAndSettle();
      final label =
          kLanguages.firstWhere((lang) => lang['code'] == code)['label']!;
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
      for (final text in [
        result.name,
        result.condition,
        result.treatment,
      ]) {
        expect(find.text(tr(code, text)), findsOneWidget,
            reason: '$code $text');
      }
      expect(find.text('Potato'), findsNothing);
    }
    await tester.tap(find.byIcon(Icons.history));
    await tester.pumpAndSettle();
    expect(find.text(tr('te', 'Potato')), findsOneWidget);
    expect(find.textContaining(tr('te', result.condition)), findsOneWidget);
  });
}
