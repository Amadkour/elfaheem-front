// A numeric AppField / TextField: drawn in the person's digits, typed in either set, stored Latin (D-2252).
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

void main() {
  setUp(() => AppConfig.lang = 'ar');

  testWidgets('the field draws Arabic digits and keeps Latin text', (tester) async {
    final c = TextEditingController(text: '45');
    addTearDown(c.dispose);
    await tester.pumpWidget(layoutHost(AppField(controller: c, label: 'السعر', keyboard: TextInputType.number, maxLength: 14), scale: 1));
    String drawn() => tester.state<EditableTextState>(find.byType(EditableText)).renderEditable.text!.toPlainText();
    expect(drawn(), '٤٥');
    expect(find.text('٢/١٤'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), '١٢٣');
    await tester.pump();
    expect(c.text, '123');
    expect(drawn(), '١٢٣');
    c.text = '7';
    await tester.pump();
    expect(drawn(), '٧');
  });

  testWidgets('a text field is left alone', (tester) async {
    final c = TextEditingController(text: 'A45');
    addTearDown(c.dispose);
    await tester.pumpWidget(layoutHost(AppField(controller: c, label: 'الاسم'), scale: 1));
    expect(tester.state<EditableTextState>(find.byType(EditableText)).renderEditable.text!.toPlainText(), 'A45');
  });
}
