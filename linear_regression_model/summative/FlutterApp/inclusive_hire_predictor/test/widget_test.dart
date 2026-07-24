import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:inclusive_hire_predictor/main.dart';

void main() {
  testWidgets('Predictor page shows all input fields and Predict button', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const InclusiveHirePredictorApp());
    await tester.pumpAndSettle();

    expect(find.text('Inclusive Hire'), findsOneWidget);
    // 3 numeric text fields: experience_years, weekly_hours, weeks_worked
    expect(find.byType(TextFormField), findsNWidgets(3));
    // 6 dropdowns: education_level, disability_status, accommodation_type,
    // employment_type, industry_sector, work_location
    expect(find.byType(DropdownButtonFormField<String>), findsNWidgets(6));
    expect(find.widgetWithText(FilledButton, 'Predict'), findsOneWidget);
  });

  testWidgets('Predict button triggers validation errors when fields are empty', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const InclusiveHirePredictorApp());
    await tester.pumpAndSettle();

    final predictButton = find.widgetWithText(FilledButton, 'Predict');
    await tester.ensureVisible(predictButton);
    await tester.pumpAndSettle();
    await tester.tap(predictButton);
    await tester.pump();

    expect(find.text('Please fix the highlighted fields before predicting.'), findsOneWidget);
  });
}
