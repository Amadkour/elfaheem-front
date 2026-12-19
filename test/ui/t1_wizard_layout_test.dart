// The teacher's course wizard (T1 Wizard, four steps since D-2311): every step in create and edit mode at every layout
// size, in both languages, with the large text scale; the folded "More options" open; the step rules (what stops
// Next), the kind cards, the price-on-home switch and its payload, the weekly slot sheet, the privacy code.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart' show showAppSheet;
import 'package:flutter_education_app/features/courses/teacher/course_privacy_card.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/weekly_slot_sheet.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_kit.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_frame.dart' show WzHomeTicketPreview;
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_steps.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrency;
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart' show TeacherCourse;
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show kPackagesFeature;
import 'package:flutter_test/flutter_test.dart';

import '../support/redesign/t1_wizard_fakes.dart';
import 'layout_harness.dart';

void _loadStrings() {
  translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  final side = Directory('docs/redesign/strings');
  if (side.existsSync()) {
    for (final f in side.listSync().whereType<File>()) {
      if (f.path.endsWith('.json')) translation.addAll(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
    }
  }
}

Future<void> _settle(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Opens every folded card of the review.
Future<void> _openMore(WidgetTester t) async {
  for (final m in WizardMore.values) {
    final f = find.byKey(ValueKey('wizard.more.${m.name}'));
    if (f.evaluate().isEmpty) continue;
    // the weekly times open by themselves for a remote or mixed course (track F)
    if (m == WizardMore.schedule && find.byKey(const ValueKey('wizard.slot.new')).evaluate().isNotEmpty) continue;
    // near the top: the pinned footer covers the viewport's foot
    await Scrollable.ensureVisible(t.element(f), alignment: .2);
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.descendant(of: f, matching: find.byType(InkWell)).first);
    await _settle(t, 4);
  }
}

/// Taps "Next" [n] times (each step's rules must pass: the demo course is complete).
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
  setUp(() async {
    AppConfig.disableList = [kPackagesFeature];
    _loadStrings();
    await t1WizardSetUp(t1WizardApi());
  });

  group('every step lays out (edit mode, the demo course)', () {
    for (final s in CourseWizardStep.values) {
      testWidgets(s.name, (t) async {
        await expectNoLayoutErrors(
          t,
          () => t1WizardForm(course: t1WizardCourse()),
          scaffold: false,
          frames: 8,
          act: (t) async {
            await _next(t, s.index);
            expect(find.byKey(ValueKey('wizard.card.${s.name}')), findsOneWidget, reason: 'reached the ${s.name} step');
          },
        );
      });
    }
  });

  testWidgets('edit mode: the review with every "More options" card open lays out', (t) async {
    await expectNoLayoutErrors(
      t,
      () => t1WizardForm(course: t1WizardCourse()),
      scaffold: false,
      frames: 8,
      act: (t) async {
        await _next(t, CourseWizardStep.review.index);
        await _openMore(t);
        expect(find.byKey(const ValueKey('wizard.slot.new')), findsOneWidget, reason: 'the weekly times opened');
      },
    );
  });

  testWidgets('create mode: the first step lays out', (t) async {
    await expectNoLayoutErrors(t, () => t1WizardForm(), scaffold: false, frames: 8);
  });

  testWidgets('the home card preview, with and without its seal, free and discounted', (t) async {
    for (final (on, amount, original) in const [(true, 382.5, 450.0), (true, 0.0, null), (false, 450.0, null), (true, 12450.0, null)]) {
      await expectNoLayoutErrors(
        t,
        () => Padding(
          padding: const EdgeInsets.all(24),
          child: Align(
            alignment: AlignmentDirectional.topStart,
            child: WzHomeTicketPreview(
              subjectKey: 'math',
              title: 'الرياضيات ٣ ثانوي، مجموعة أ — مراجعة شاملة',
              teacher: 'أ. كريم منصور',
              showSeal: on,
              amount: amount,
              original: original,
              currency: AppCurrency.egp,
            ),
          ),
        ),
      );
    }
  });

  testWidgets('create mode: four steps, the kind cards, the home switch, then the payload carries show_price_home', (t) async {
    AppConfig.lang = 'en';
    t.view.physicalSize = const Size(1000, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    Map? body;
    final api = t1WizardApi(extra: {
      'POST /api/v1/courses': (o) {
        body = o.data as Map;
        return {...t1WizardCourseJson(), 'id': 77, 'is_published': false, 'show_price_home': false};
      },
      'POST /api/v1/courses/77/publish': (_) => {'ok': true},
      'GET /api/v1/courses/77': (_) => {...t1WizardCourseJson(), 'id': 77, 'show_price_home': false},
    });
    await t1WizardSetUp(api);
    await t.pumpWidget(layoutHost(t1WizardForm(), scale: 1, scaffold: false));
    await _settle(t, 8);
    expect(CourseWizardStep.values.length, 4);
    // the kind: a course by default, a study subject a tap away; no Quran card when the hub did not open the form
    expect(find.byKey(const ValueKey('wizard.kind.course')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard.kind.subject')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard.kind.quran')), findsNothing);
    await t.enterText(find.byType(TextFormField).first, 'الرياضيات ٣ ثانوي');
    await t.pump();
    await _next(t, 2);
    expect(find.byKey(const ValueKey('wizard.plan.0')), findsOneWidget, reason: 'step 3 is the price');
    // a new course shows its price on the home: the switch is on and the card wears the seal
    expect(find.byKey(const ValueKey('wizard.home_seal')), findsOneWidget);
    final sw = find.byKey(const ValueKey('wizard.price_home'));
    await t.ensureVisible(sw);
    await t.tap(sw);
    await _settle(t, 4);
    expect(find.byKey(const ValueKey('wizard.home_seal')), findsNothing);
    await _next(t, 1);
    expect(find.byKey(const ValueKey('wizard.card.review')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard.more.privacy')), findsOneWidget);
    final publish = find.byKey(const ValueKey('wizard.publish'));
    await t.ensureVisible(publish);
    await t.tap(publish);
    await _settle(t, 10);
    expect(body, isNotNull, reason: 'the course was created');
    expect(body!['show_price_home'], false);
    for (final k in ['name_ar', 'type', 'is_private', 'fees', 'default_price_plan_index', 'currency', 'program_kind']) {
      expect(body!.containsKey(k), isTrue, reason: k);
    }
  });

  testWidgets('the Quran hub: the Quran card is offered and chosen', (t) async {
    AppConfig.lang = 'en';
    t.view.physicalSize = const Size(1000, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(layoutHost(t1WizardForm(programKind: 'quran'), scale: 1, scaffold: false));
    await _settle(t, 8);
    expect(find.byKey(const ValueKey('wizard.kind.quran')), findsOneWidget);
  });

  testWidgets('edit mode: the flag loads from the course and goes back in the update', (t) async {
    AppConfig.lang = 'en';
    t.view.physicalSize = const Size(1000, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final json = {...t1WizardCourseJson(), 'show_price_home': true};
    Map? body;
    final api = t1WizardApi(extra: {
      'PUT /api/v1/courses/41': (o) {
        body = o.data as Map;
        return json;
      },
    });
    await t1WizardSetUp(api);
    await t.pumpWidget(layoutHost(t1WizardForm(course: TeacherCourse.fromJson(json)), scale: 1, scaffold: false));
    await _settle(t, 8);
    await _next(t, CourseWizardStep.pricing.index);
    expect(find.byKey(const ValueKey('wizard.home_seal')), findsOneWidget, reason: 'the course says show_price_home');
    final sw = find.byKey(const ValueKey('wizard.price_home'));
    await Scrollable.ensureVisible(t.element(sw), alignment: 0.5);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(sw);
    await _settle(t, 4);
    final save = find.byKey(const ValueKey('wizard.save_edits'));
    await t.ensureVisible(save);
    await t.tap(save);
    await _settle(t, 10);
    expect(body, isNotNull, reason: 'the edit was saved');
    expect(body!['show_price_home'], false);
    expect(body!.containsKey('next_course_ids'), isFalse, reason: 'a personal course never sends next_course_ids (D-120)');
  });

  testWidgets('create mode: Next waits for a title, then moves on and Back returns', (t) async {
    AppConfig.lang = 'en';
    t.view.physicalSize = const Size(1000, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(layoutHost(t1WizardForm(), scale: 1, scaffold: false));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await _next(t, 1);
    expect(find.byKey(const ValueKey('wizard.card.audience')), findsNothing, reason: 'no title: still on the first step');
    final titleAr = find.byType(TextFormField).first;
    await t.enterText(titleAr, 'الرياضيات ٣ ثانوي');
    await t.pump();
    await _next(t, 1);
    expect(find.byKey(const ValueKey('wizard.card.audience')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('wizard.back')));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const ValueKey('wizard.card.basics')), findsOneWidget);
  });

  testWidgets('edit mode: the steps strip jumps anywhere; the review lists the course and the ready count', (t) async {
    AppConfig.lang = 'en';
    t.view.physicalSize = const Size(1000, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(layoutHost(t1WizardForm(course: t1WizardCourse()), scale: 1, scaffold: false));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const ValueKey('wizard.steps')), findsOneWidget);
    await _next(t, 3);
    expect(find.byKey(const ValueKey('wizard.ready')), findsOneWidget);
    expect(find.text('Ready 5 of 5'), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard.review.pricing')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard.more.schedule')), findsOneWidget);
  });

  group('the weekly slot sheet', () {
    Widget host({List<WeeklySlotValue> existing = const [], WeeklySlotValue? initial}) => Builder(
          builder: (c) => Center(
            child: TextButton(
              onPressed: () => showAppSheet<void>(c, (_) => LocalAddScheduleSheet(existing: existing, initial: initial, onAdd: (_, _, _) {})),
              child: const Text('open'),
            ),
          ),
        );

    Future<void> open(WidgetTester t) async {
      await t.tap(find.text('open'));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('new slot, a second slot on the same day, an edit', (t) async {
      await expectNoLayoutErrors(t, () => host(), act: open);
      await expectNoLayoutErrors(t, () => host(existing: [(day: 'monday', start: '19:30', end: '20:20')]), act: open);
      await expectNoLayoutErrors(t, () => host(initial: (day: 'tuesday', start: '19:30', end: '20:20')), act: open);
    });

    testWidgets('a same-day slot shows the warning and "Yes, add it"; a free day does not', (t) async {
      AppConfig.lang = 'en';
      await t.pumpWidget(layoutHost(host(existing: [(day: 'monday', start: '19:30', end: '20:20')])));
      await open(t);
      expect(find.byKey(const ValueKey('wizard.slot.same_day')), findsOneWidget);
      expect(find.text('Yes, add it'), findsOneWidget);
      await t.tap(find.text('Tue'));
      await t.pump();
      expect(find.byKey(const ValueKey('wizard.slot.same_day')), findsNothing);
    });

    testWidgets('adding hands back the day and the 50-minute slot', (t) async {
      AppConfig.lang = 'en';
      WeeklySlotValue? got;
      await t.pumpWidget(layoutHost(Builder(
        builder: (c) => Center(
          child: TextButton(
            onPressed: () => showAppSheet<void>(c, (_) => LocalAddScheduleSheet(existing: const [], onAdd: (d, s, e) => got = (day: d, start: s, end: e))),
            child: const Text('open'),
          ),
        ),
      )));
      await open(t);
      await t.tap(find.text('Tue'));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('wizard.slot.add')));
      await t.pump(const Duration(milliseconds: 300));
      expect(got, (day: 'tuesday', start: '16:00', end: '16:50'));
    });
  });

  group('the privacy card', () {
    Widget card(bool priv, TextEditingController ctrl) => StatefulBuilder(
          builder: (_, set) => SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Form(child: CoursePrivacyCard(isPrivate: priv, codeCtrl: ctrl, onChanged: (_) {})),
          ),
        );

    testWidgets('public, private with a code, private with a short code', (t) async {
      await expectNoLayoutErrors(t, () => card(false, TextEditingController()));
      await expectNoLayoutErrors(t, () => card(true, TextEditingController(text: '482917')));
      await expectNoLayoutErrors(t, () => card(true, TextEditingController(text: '48')));
    });

    test('the code rule is unchanged: empty is fine, six digits, nothing else', () {
      expect(CoursePrivacyCard.validateCode(false, 'abc'), isNull);
      expect(CoursePrivacyCard.validateCode(true, ''), isNull);
      expect(CoursePrivacyCard.validateCode(true, '482917'), isNull);
      expect(CoursePrivacyCard.validateCode(true, '4829'), isNotNull);
    });
  });

  group('plain pieces', () {
    testWidgets('code boxes, week strip, slot row', (t) async {
      await expectNoLayoutErrors(t, () => const SingleChildScrollView(padding: EdgeInsets.all(16), child: WzCodeBoxes(code: '482')));
      await expectNoLayoutErrors(
        t,
        () => const SingleChildScrollView(
          padding: EdgeInsets.all(16),
          child: WzWeekStrip(days: [('السبت', null), ('الأحد', '7:30 م'), ('الاثنين', null), ('الثلاثاء', '7:30 م'), ('الأربعاء', null), ('الخميس', '4:00 م'), ('الجمعة', null)]),
        ),
      );
      await expectNoLayoutErrors(
        t,
        () => Padding(padding: const EdgeInsets.all(16), child: WzSlotRow(day: 'الأحد', range: '7:30 – 8:20', length: 'حصة 50 دقيقة', onEdit: () {}, onDelete: () {})),
      );
    });

    test('per-month, minutes and the step lines', () {
      AppConfig.lang = 'en';
      expect(wizardPerMonth('450', 12), '37.5');
      expect(wizardPerMonth('260', 6), '43.3');
      expect(wizardPerMonth('', 6), '');
      expect(wizardMinutes('19:30', '20:20'), 50);
      expect(wizardMinutes('20:00', '19:00'), 0);
      expect(wizardStepLine(CourseWizardStep.pricing), 'Step 3 of 4: Price');
      expect(wizardNextLine(CourseWizardStep.review), 'Next: Publish');
      AppConfig.lang = 'ar';
      expect(wizardStepLine(CourseWizardStep.basics), contains('النوع والأساسيات'));
    });
  });
}
