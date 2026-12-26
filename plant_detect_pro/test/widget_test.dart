import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plant_detect_pro/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final width in [390.0, 1366.0]) {
    testWidgets('Language, auto voice and history at width $width', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(Size(width, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const PlantDetectApp());
      await tester.pumpAndSettle();
      expect(find.byTooltip('Auto voice'), findsOneWidget);
      expect(find.text('Run AI Diagnosis'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.translate));
      await tester.pumpAndSettle();
      await tester.tap(find.text(kLanguages[1]['label']!).last);
      await tester.pumpAndSettle();
      expect(find.text(kStrings['hi']!['runDiagnosis']!), findsOneWidget);
      await tester.tap(find.byIcon(Icons.history));
      await tester.pumpAndSettle();
      expect(find.text(kStrings['hi']!['noHistory']!), findsOneWidget);
    });
  }
}
