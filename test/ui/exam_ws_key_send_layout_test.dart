// Exams redesign P6 (T09): the key-send sheet (everyone, chosen students, one student, all have it) and the preview at
// 320 × 640 and 1400 × 900, ar / en, × 1.3; and what each choice answers.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_answer_key.dart' show keyViewAnswers;
import 'package:flutter_education_app/features/exams/workspace/sheets/key_send_sheet.dart';
import 'package:flutter_education_app/features/exams/workspace/sheets/ws_sheet_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../support/xw_results_sample.dart';
import '../support/xw_strings.dart';
import 'layout_harness.dart';

void main() {
  setUpAll(loadXwSidecars);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    AppConfig.lang = 'ar';
  });

  final people = KeyPerson.of(xwBoard(open: 2));
  Widget opener(Widget sheet, [void Function(Object?)? got]) => Builder(
      builder: (c) => Center(child: TextButton(onPressed: () async => got?.call(await showWsSheet<Object?>(c, (_) => sheet)), child: const Text('go'))));
  Future<void> open(WidgetTester t) async {
    await t.tap(find.text('go'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('everyone, then the picker', (t) async {
    await expectNoLayoutErrors(
        t, () => opener(KeySendPanel(subtitle: 'اختبار الوحدة الثانية · الدفعة الحالية', people: people, publishes: true, onPreview: (_, _) {})), act: (t) async {
      await open(t);
      final choose = find.byKey(const ValueKey('xw.key.choose'));
      if (choose.evaluate().isEmpty) await t.scrollUntilVisible(choose, 80, scrollable: find.byType(Scrollable).last);
      await t.tap(find.byKey(const ValueKey('xw.key.choose')));
    });
  });

  testWidgets('one student; everyone has it already; an earlier round', (t) async {
    await expectNoLayoutErrors(t, () => opener(KeySendPanel(subtitle: 'اختبار الوحدة الثانية', people: const [], onlyOne: people.last)), act: open);
    await expectNoLayoutErrors(
        t, () => opener(KeySendPanel(subtitle: 'اختبار الوحدة الثانية · الدفعة الأولى', people: KeyPerson.of(xwBoard(keySent: true)), canChoose: false)),
        act: open);
  });

  testWidgets('the preview', (t) async {
    await expectNoLayoutErrors(
        t,
        () => opener(KeyPreviewSheet(
            people: people.where((p) => p.graded).toList(), first: people.last, load: (_) async => (answers: keyViewAnswers(xwKeyView), error: null))),
        act: open);
  });

  testWidgets('what the sheet answers', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1200, 1600);
    addTearDown(t.view.reset);
    KeySendPick? pick;
    await t.pumpWidget(layoutHost(opener(KeySendPanel(subtitle: 'x', people: people), (v) => pick = v as KeySendPick?), scale: 1));
    await open(t);
    expect(find.text('يصل إلى ١٠ طلاب الآن. وطالبان بعد تصحيح ورقتيهما.'), findsOneWidget);
    await t.tap(find.text('أرسل إلى ١٠ طلاب'));
    await t.pump(const Duration(seconds: 1));
    expect(pick!.all, isTrue);
    expect(pick!.explain, isTrue);

    await open(t);
    await t.tap(find.byKey(const ValueKey('xw.key.choose')));
    await t.pump();
    expect(find.text('أرسل النموذج'), findsOneWidget); // nobody ticked: disabled
    await t.tap(find.byKey(const ValueKey('xw.key.person.101')), warnIfMissed: false); // not graded: stays off
    await t.enterText(find.descendant(of: find.byKey(const ValueKey('xw.key.search')), matching: find.byType(TextField)), 'عمر');
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byKey(const ValueKey('xw.key.person.103')));
    await t.pump();
    await t.tap(find.text('أرسل إلى طالب واحد'));
    await t.pump(const Duration(seconds: 1));
    expect(pick!.attemptIds, [103]);
  });
}
