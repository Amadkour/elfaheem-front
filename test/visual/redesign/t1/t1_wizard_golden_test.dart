// VISUAL review renders of the teacher's course wizard (Tea1Wizard, four steps since D-2311): the steps, the review's
// "More options" open, the price-on-home card and the weekly-slot sheet at
// 390x844 and 1360x900, CAST demo data (test/support/redesign/t1_wizard_fakes.dart), compared by eye with
// D:/platform/redesign-ref/ref/teacher/018..025_Tea1Wizard_*.png. Not a CI suite.
//
//   flutter test test/visual/redesign/t1/t1_wizard_golden_test.dart --update-goldens [--plain-name pricing]
@Tags(['visual'])
library;


import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_steps.dart';
import 'package:flutter_education_app/features/courses/course_setup_views.dart' show CourseSubjectField;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/redesign/t1_wizard_fakes.dart';
import '../kit_golden_harness.dart';

Future<void> _next(WidgetTester t, int n) async {
  for (var i = 0; i < n; i++) {
    final b = find.byKey(const ValueKey('wizard.next'));
    await t.ensureVisible(b);
    await t.tap(b);
    for (var k = 0; k < 4; k++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }
}

void main() {
  late StorageService storage;
  late MyAuthProvider auth;
  setUp(() async {
    storage = await kitGoldenSetUp();
    await storage.saveUser({'id': 7, 'name': 'أ. كريم منصور', 'gmail': 'teacher@example.test', 'role': 'teacher'});
    auth = MyAuthProvider(storage: storage)..loadCachedUser();
  });

  Future<void> render(WidgetTester tester, String name, int step, {List<String> langs = const ['ar'], bool create = false, bool root = false, Future<void> Function(WidgetTester)? after}) async {
    await t1WizardSetUp(t1WizardApi());
    await kitRender(
      tester,
      't1/wizard_$name',
      () => t1WizardForm(course: create ? null : t1WizardCourse(), auth: auth),
      storage: storage,
      modes: const [false],
      langs: langs,
      scaffold: false,
      root: root,
      grow: !root,
      act: (t) async {
        await _next(t, step);
        await after?.call(t);
      },
    );
  }

  const both = ['ar', 'en'];
  testWidgets('wizard basics', (t) => render(t, 'basics', CourseWizardStep.basics.index, langs: both));
  Future<void> fill(WidgetTester t) async {
    await t.enterText(find.byType(TextFormField).at(0), 'الرياضيات ٣ ثانوي، مجموعة أ');
    await t.enterText(find.byType(TextFormField).at(1), 'Math Grade 12, Group A');
    await t.enterText(find.byType(TextFormField).at(2), 'مراجعة شاملة لمنهج الصف الثالث الثانوي مع حل نماذج الاختبارات.');
    await t.ensureVisible(find.byKey(const ValueKey('wizard.type.live')));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const ValueKey('wizard.type.live')));
    await t.pump(const Duration(milliseconds: 300));
  }

  testWidgets('wizard new subject', (t) => render(t, 'subject_create', 0, create: true, after: (t) async {
        await t.tap(find.byKey(const ValueKey('wizard.kind.subject')));
        for (var k = 0; k < 4; k++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        t.widget<CourseSubjectField>(find.byKey(const ValueKey('wizard.subject'))).onSubject(
            t.widget<CourseSubjectField>(find.byKey(const ValueKey('wizard.subject'))).subjects.first.id);
        await t.pump(const Duration(milliseconds: 300));
      }));
  testWidgets('wizard new basics', (t) => render(t, 'basics_create', 0, create: true, after: fill));
  Future<void> openMore(WidgetTester t) async {
    for (final m in WizardMore.values) {
      final f = find.byKey(ValueKey('wizard.more.${m.name}'));
      if (f.evaluate().isEmpty) continue;
      // near the top: the pinned footer covers the viewport's foot
      await Scrollable.ensureVisible(t.element(f), alignment: .2);
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.descendant(of: f, matching: find.byType(InkWell)).first);
      for (var k = 0; k < 4; k++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }
  }

  testWidgets('wizard new pricing', (t) => render(t, 'pricing_create', 0, create: true, langs: both, after: (t) async {
        await fill(t);
        await _next(t, 2);
        for (final (i, v) in const ['450', '260', '85', '15', '10'].indexed) {
          await t.enterText(find.byType(TextFormField).at(i), v);
        }
        await t.pump(const Duration(milliseconds: 300));
      }));
  testWidgets('wizard new review', (t) => render(t, 'review_create', 0, create: true, after: (t) async {
        await fill(t);
        await _next(t, 3);
      }));
  testWidgets('wizard pricing', (t) => render(t, 'pricing', CourseWizardStep.pricing.index, langs: both));
  testWidgets('wizard audience', (t) => render(t, 'audience', CourseWizardStep.audience.index));
  testWidgets('wizard review more', (t) => render(t, 'review_more', CourseWizardStep.review.index, after: openMore));
  testWidgets('wizard schedadd', (t) => render(t, 'schedadd', CourseWizardStep.review.index, root: true, after: (t) async {
        await openMore(t);
        await t.ensureVisible(find.byKey(const ValueKey('wizard.slot.new')));
        await t.tap(find.byKey(const ValueKey('wizard.slot.new')));
        for (var k = 0; k < 6; k++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        await t.tap(find.text('الثلاثاء').last);
        await t.pump(const Duration(milliseconds: 400));
      }));
  testWidgets('wizard review', (t) => render(t, 'review', CourseWizardStep.review.index, langs: both));
}
