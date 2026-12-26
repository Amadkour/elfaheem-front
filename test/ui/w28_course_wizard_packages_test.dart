// The course wizard's courses -> packages flow (a new personal course sold by package), as a Saudi teacher walks it:
// one Arabic title (the English pair is a tap away), the stage right under the subject, the course created in the
// country's currency (SAR), ONE primary button on the packages step, and a review that leads to "Add a package"
// instead of a Publish the server would refuse. Every step lays out at 320 px.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/edu/edu_countries.dart';
import 'package:flutter_education_app/features/courses/course_setup.dart' show CourseTarget;
import 'package:flutter_education_app/features/courses/course_setup_views.dart' show CourseSubjectField;
import 'package:flutter_education_app/features/courses/teacher/course_form_provider.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/course_form_draft.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/package_flow.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/step_panels.dart' show WizardStepBody;
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_steps.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrency;
import 'package:flutter_education_app/features/teachers/teachers_models.dart' show TeacherPackage;
import 'package:flutter_education_app/main.dart' as app show navigatorKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../support/fake_api.dart';
import '../support/redesign/t1_wizard_fakes.dart';
import 'layout_harness.dart';

Future<void> _settle(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester t, String key) async {
  final f = find.byKey(ValueKey(key));
  await t.ensureVisible(f);
  await t.pump(const Duration(milliseconds: 100));
  await t.tap(f);
  await _settle(t, 5);
}

Map<String, dynamic> _course() => {
      'id': 77,
      'name_ar': 'رياضيات',
      'name_en': 'Mathematics',
      'type': 'both',
      'fees': 0.0,
      'price': 0.0,
      'currency': 'SAR',
      'students_count': 0,
      'is_published': false,
      'sells_by_package': true,
      'delivery_mode': 'online',
      'country_code': 'SA',
      'program_kind': 'subject',
      'subject': {'id': 22, 'name_ar': 'رياضيات', 'name_en': 'Mathematics'},
      'targets': [
        {'stage_id': 11, 'stage_ar': 'الثانوية', 'stage_en': 'Secondary', 'grade_id': null},
      ],
    };

Map<String, dynamic> _package(int id, {String status = 'published', double price = 400}) => {
      'id': id,
      'teacher_id': 7,
      'title': 'باقة ٨ حصص',
      'subject': 'math',
      'sessions_count': 8,
      'max_students': 5,
      'price': price,
      'final_price': price,
      'currency': 'SAR',
      'status': status,
      'course_id': 77,
    };

/// The Saudi platform: the country list starts with SA (currency SAR) and its catalog.
FakeApi _api({void Function(Map body)? onCreate, List<Map<String, dynamic>> packages = const []}) {
  final sa = jsonDecode(File('test/fixtures/wizard/edu_catalog_sa.json').readAsStringSync());
  return t1WizardApi(extra: {
    'GET /api/v1/edu/countries': (_) => [
          {'code': 'SA', 'name_ar': 'المملكة العربية السعودية', 'name_en': 'Saudi Arabia', 'currency': 'SAR', 'default': true},
          {'code': 'EG', 'name_ar': 'مصر', 'name_en': 'Egypt', 'currency': 'EGP'},
        ],
    'GET /api/v1/edu/catalog': (_) => sa,
    'GET /api/v1/categories': (_) => [],
    'GET /api/v1/my-courses': (_) => {'items': [], 'total': 0},
    'POST /api/v1/courses': (o) {
      onCreate?.call(o.data as Map);
      return _course();
    },
    'PUT /api/v1/courses/77': (_) => _course(),
    'GET /api/v1/courses/77': (_) => _course(),
    'GET /api/v1/me/courses-packages': (_) => [
          {
            'course': {'id': 77, 'name_ar': 'رياضيات', 'modes': ['live', 'recorded'], 'sells_by_package': true, 'currency': 'SAR'},
            'packages': packages,
          }
        ],
  });
}

/// "What I teach": a study subject, mathematics, the whole secondary stage.
Future<void> _what(WidgetTester t) async {
  await _tap(t, 'wizard.kind.subject');
  t.widget<CourseSubjectField>(find.byKey(const ValueKey('wizard.subject'))).onSubject(22);
  await _settle(t, 3);
  final p = Provider.of<CourseFormProvider>(t.element(find.byType(WizardStepBody)), listen: false);
  p.toggleTarget(const CourseTarget(stageId: 11, stageAr: 'الثانوية', stageEn: 'Secondary'));
  await _settle(t, 3);
}

void _bigView(WidgetTester t) {
  t.view.physicalSize = const Size(1000, 3000);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

void main() {
  setUp(() async {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    AppConfig.disableList = []; // packages on: a new personal course is sold by package
    AppConfig.lang = 'ar';
  });
  tearDown(() {
    CourseWizardStep.packagesFlow = false;
    AppConfig.lang = 'ar';
  });

  test('the country says its currency', () {
    final c = parseEduCountries([
      {'code': 'sa', 'currency': 'sar'},
      {'code': 'EG'},
    ]);
    expect(c.first.currency, 'SAR');
    expect(c.last.currency, '');
  });

  test('the packages line counts in Arabic and English', () {
    TeacherPackage pk(int id, String status) => TeacherPackage.fromJson(_package(id, status: status));
    AppConfig.lang = 'ar';
    expect(packagesFlowSummary(const []), 'ما فيه باقات للحين');
    expect(packagesFlowSummary([pk(1, 'published')]), 'باقة وحدة · وحدة مفتوحة');
    expect(packagesFlowSummary([pk(1, 'published'), pk(2, 'draft')]), 'باقتين · وحدة مفتوحة');
    expect(packagesFlowSummary([pk(1, 'draft')]), 'باقة وحدة · ما فيها باقة مفتوحة');
    AppConfig.lang = 'en';
    expect(packagesFlowSummary([pk(1, 'published'), pk(2, 'published')]), '2 packages · 2 open');
  });

  test('"Get your course ready" asks for a package when the course is sold by package', () {
    final d = CourseFormDraft(null);
    final p = CourseFormProvider();
    final legacy = wizardReadyItems(d, p).map((e) => e.$1).toList();
    expect(legacy, contains('t1_wz_rd_first'.tr));
    final none = wizardReadyItems(d, p, packages: 0);
    expect(none.map((e) => e.$1), isNot(contains('t1_wz_rd_first'.tr)));
    expect(none.firstWhere((e) => e.$1 == 'w28_wz_rd_package'.tr).$2, isFalse);
    expect(wizardReadyItems(d, p, packages: 1).firstWhere((e) => e.$1 == 'w28_wz_rd_package'.tr).$2, isTrue);
    d.dispose();
  });

  test('the cover tag of a course sold by package says how it is taught', () {
    final p = CourseFormProvider();
    p.setTeachingType('live');
    expect(wizardHowTag(p), 't1_wz_type_live'.tr);
    p.setTeachingType('both');
    expect(wizardHowTag(p), 'w28_wz_tag_live_rec'.tr);
    p.setDeliveryMode('in_person');
    expect(wizardHowTag(p), 'r2_wz_mode_in_person'.tr);
    p.setDeliveryMode('both');
    expect(wizardHowTag(p), 'w28_wz_tag_both'.tr);
  });

  testWidgets('Arabic: one title and one description; the English pair opens on a tap', (t) async {
    _bigView(t);
    await t1WizardSetUp(_api());
    await t.pumpWidget(layoutHost(t1WizardForm(), scale: 1, scaffold: false));
    await _settle(t, 8);
    expect(find.text('w28_wz_title'.tr), findsWidgets);
    expect(find.text('t1_wz_title_en'.tr), findsNothing, reason: 'the English title is not asked up front');
    final fields = find.byType(TextFormField).evaluate().length;
    await _tap(t, 'wizard.basics.english');
    expect(find.byKey(const ValueKey('wizard.basics.english')), findsNothing);
    expect(find.byType(TextFormField).evaluate().length, fields + 2, reason: 'the English title and description');
  });

  testWidgets('the stage sits right under the subject, before the title', (t) async {
    _bigView(t);
    await t1WizardSetUp(_api());
    await t.pumpWidget(layoutHost(t1WizardForm(), scale: 1, scaffold: false));
    await _settle(t, 8);
    await _tap(t, 'wizard.kind.subject');
    final subject = t.getTopLeft(find.byKey(const ValueKey('wizard.subject'))).dy;
    final audience = t.getTopLeft(find.text('t1_wz_audience_q'.tr)).dy;
    final title = t.getTopLeft(find.byKey(const ValueKey('wizard.section.basics'))).dy;
    expect(subject < audience && audience < title, isTrue, reason: 'subject $subject, audience $audience, title $title');
  });

  testWidgets('a new course is created in SAR, sold by package; the packages step has ONE primary button', (t) async {
    _bigView(t);
    Map? body;
    await t1WizardSetUp(_api(onCreate: (b) => body = b));
    await t.pumpWidget(layoutHost(t1WizardForm(), scale: 1, scaffold: false));
    await _settle(t, 8);
    final p = Provider.of<CourseFormProvider>(t.element(find.byType(WizardStepBody)), listen: false);
    expect(p.selectedCurrency, AppCurrency.sar, reason: 'the country (SA) sets the currency of a new course');
    await _what(t);
    await _tap(t, 'wizard.next'); // -> how I teach
    expect(find.byKey(const ValueKey('wizard.delivery.online')), findsOneWidget);
    await _tap(t, 'wizard.next'); // -> the packages (saves the course first)
    await _settle(t, 8);
    expect(body, isNotNull, reason: 'the course is saved as a draft before its packages');
    expect(body!['currency'], 'SAR');
    expect(body!['sells_by_package'], true);
    expect(body!['name_ar'], 'رياضيات', reason: 'the subject names the course');
    expect(find.byKey(const ValueKey('wizard.card.pricing')), findsOneWidget);
    // one primary action: the footer's "Add the first package"; nothing else on the step adds one
    expect(find.text('أضف الباقة الأولى'), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard.package.add')), findsNothing);
    expect(find.text('إنشاء الباقة الأولى'), findsNothing);
  });

  testWidgets('D33: leaving after the draft was made says so, also when the page is closed without its Back', (t) async {
    _bigView(t);
    for (final byBack in [true, false]) {
      await t1WizardSetUp(_api());
      await t.pumpWidget(t1WizardThemed(MaterialApp(navigatorKey: app.navigatorKey, home: Builder(builder: (context) {
        return TextButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => t1WizardForm())), child: const Text('open'));
      }))));
      await t.pump();
      await t.tap(find.text('open'));
      await _settle(t, 10);
      await _what(t);
      await _tap(t, 'wizard.next');
      await _tap(t, 'wizard.next');
      await _settle(t, 8);
      final nav = Navigator.of(t.element(find.byType(WizardStepBody)));
      if (byBack) {
        nav.maybePop();
      } else {
        nav.popUntil((r) => r.isFirst); // what a tap on the open tab does
      }
      await _settle(t, 10);
      expect(find.byType(WizardStepBody), findsNothing);
      expect(find.textContaining('حفظنا مسودتك'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await _settle(t, 80);
    }
  });

  testWidgets('the review of a course with no package leads to "Add a package", not to a refused Publish', (t) async {
    _bigView(t);
    await t1WizardSetUp(_api());
    await t.pumpWidget(layoutHost(t1WizardForm(), scale: 1, scaffold: false));
    await _settle(t, 8);
    await _what(t);
    await _tap(t, 'wizard.next');
    await _tap(t, 'wizard.next');
    await _settle(t, 8);
    // the steps strip takes the teacher to the review
    await t.tap(find.text(CourseWizardStep.review.label).first);
    await _settle(t, 6);
    expect(find.byKey(const ValueKey('wizard.card.review')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard.add_package')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard.publish')), findsNothing);
    expect(find.byKey(const ValueKey('wizard.review.nopackage')), findsOneWidget);
  });

  testWidgets('with an open package the review publishes, and the steps list each package', (t) async {
    _bigView(t);
    await t1WizardSetUp(_api(packages: [_package(5), _package(6, price: 250)]));
    await t.pumpWidget(layoutHost(t1WizardForm(), scale: 1, scaffold: false));
    await _settle(t, 8);
    await _what(t);
    await _tap(t, 'wizard.next');
    await _tap(t, 'wizard.next');
    await _settle(t, 8);
    expect(find.byKey(const ValueKey('wizard.package.5')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard.package.add')), findsOneWidget, reason: 'more packages are added from the list');
    await _tap(t, 'wizard.next');
    expect(find.byKey(const ValueKey('wizard.publish')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard.add_package')), findsNothing);
    expect(find.byKey(const ValueKey('wizard.review.nopackage')), findsNothing);
  });

  group('every step lays out', () {
    Future<void> lay(WidgetTester t, int nexts, {List<Map<String, dynamic>> packages = const []}) async {
      await t1WizardSetUp(_api(packages: packages));
      await expectNoLayoutErrors(t, () => t1WizardForm(), scaffold: false, frames: 8, act: (t) async {
        await _what(t);
        for (var i = 0; i < nexts; i++) {
          await _tap(t, 'wizard.next');
          await _settle(t, 4);
        }
      });
    }

    testWidgets('what I teach', (t) => lay(t, 0));
    testWidgets('how I teach', (t) => lay(t, 1));
    testWidgets('the first package', (t) => lay(t, 2));
    testWidgets('the packages and the review', (t) => lay(t, 3, packages: [_package(5), _package(6, status: 'draft')]));
  });
}
