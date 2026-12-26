// A teacher has ONE profile: what they teach comes from their courses, the page shows the courses beside the packages,
// the hub's courses start folded, and the course wizard asks the subject only for a study subject (its name starts both
// titles and never replaces a title the teacher wrote).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/teacher/course_form_provider.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/course_form_draft.dart';
import 'package:flutter_education_app/features/profile/public_profile/public_profile.dart';
import 'package:flutter_education_app/features/profile/public_profile/public_profile_page.dart' show TeacherVisibilityView;
import 'package:flutter_education_app/features/teachers/course_packages/my_courses_section.dart';
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart' show TeacherProfileView;
import 'package:flutter_education_app/features/teachers/teacher_onboarding.dart' show TeacherHubCard;
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show kPackagesFeature;
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/redesign/t1_wizard_fakes.dart';
import 'layout_harness.dart';
import 'teachers_models_test.dart' show packageJson, profileJson;

Map<String, dynamic> _card({bool packages = false}) => {
      ...profileJson(),
      'subjects': ['quran'],
      'teaches': [
        {'name_ar': 'الذكاء الاصطناعي', 'name_en': 'Artificial intelligence'},
        {'name_ar': 'علوم الحاسب وهندسة البرمجيات المتقدمة', 'name_en': 'Advanced computer science and engineering'},
      ],
      'courses': [
        for (var i = 1; i < 4; i++) {...t1WizardCourseJson(), 'id': i, 'is_enrolled': false, 'is_published': true, 'teacher': {'id': 7}},
        'broken',
      ],
      'packages': packages ? [packageJson()] : [],
    };

void main() {
  setUp(() async {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    AppConfig.lang = 'ar';
    AppConfig.disableList = [];
  });

  test('what a teacher teaches: the courses, else the verified specialties', () {
    final p = TeacherProfile.fromJson(_card());
    expect(p.taughtNames, ['الذكاء الاصطناعي', 'علوم الحاسب وهندسة البرمجيات المتقدمة']);
    expect(p.courses.length, 3);
    AppConfig.lang = 'en';
    expect(p.taughtNames.first, 'Artificial intelligence');
    final old = TeacherProfile.fromJson({...profileJson(), 'subjects': ['quran']});
    expect(old.taughtNames, [teacherSubjectLabel('quran')]);
  });

  testWidgets('the page shows the courses; "no packages" is not said beside them', (t) async {
    await t.pumpWidget(layoutHost(TeacherProfileView(teacher: TeacherProfile.fromJson(_card()))));
    await t.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('teacher.courses')), findsOneWidget);
    expect(find.text('ما فيه باقات مفتوحة الحين'), findsNothing);
    // a woman teacher's page speaks of her: «تقييمها», never «تقييمه»
    expect(find.text('تقييمها'), findsOneWidget);
    expect(find.text('تقييمه'), findsNothing);
    await expectNoLayoutErrors(t, () => TeacherProfileView(teacher: TeacherProfile.fromJson(_card(packages: true)), onPackage: (_) {}, onCourse: (_) {}));
  });

  testWidgets('the hub card and the visibility card lay out', (t) async {
    await expectNoLayoutErrors(t, () => SingleChildScrollView(child: TeacherHubCard(profile: TeacherProfile.fromJson(_card()), onPreview: () {})));
    const m = MyPublicProfile(
        isPublic: true, live: true, username: 'ahmed', usernameConfirmed: true, link: 'https://alfheemacademy.com/@ahmed',
        available: ['bio', 'stats', 'courses', 'growth', 'reviews'], fields: {'bio': true}, landingCard: false);
    await expectNoLayoutErrors(t, () => SingleChildScrollView(child: TeacherVisibilityView(mine: m, onPublic: (_) {}, onField: (_, _) {}, onShare: () {}, onAccount: () {})));
    AppConfig.lang = 'ar'; // the harness ends in English
    String? field;
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: TeacherVisibilityView(mine: m, onPublic: (_) {}, onField: (k, _) => field = k))));
    expect(find.text('التقييمات'), findsNothing, reason: 'the sections start folded');
    await t.tap(find.byKey(const ValueKey('teacher.visibility.sections')));
    await t.pump();
    await t.ensureVisible(find.text('التقييمات'));
    await t.tap(find.text('التقييمات'));
    expect(field, 'reviews');
  });

  testWidgets('my courses: every course starts folded and opens on a tap', (t) async {
    final api = t1WizardApi(extra: {
      'GET /api/v1/me/courses-packages': (_) => {
            'items': [
              for (var i = 1; i < 4; i++)
                {
                  'course': {'id': i, 'name_ar': 'دورة $i', 'is_published': true, 'booking_closed': i == 2, 'modes': ['online'], 'state': i == 2 ? 'closed' : 'open'},
                  'packages': [], 'packages_total': 0, 'packages_open': 0,
                },
            ],
          },
    });
    await t1WizardSetUp(api);
    await t.pumpWidget(layoutHost(const SingleChildScrollView(child: MyCoursesSection())));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const ValueKey('mycourses.head.1')), findsOneWidget);
    expect(find.byKey(const ValueKey('mycourses.booking.1')), findsNothing);
    expect(find.byKey(const ValueKey('mycourses.no_packages')), findsNothing);
    expect(find.byKey(const ValueKey('mycourses.closed.2')), findsOneWidget, reason: 'a folded course still says it is closed');
    await t.ensureVisible(find.byKey(const ValueKey('mycourses.head.1')));
    await t.tap(find.byKey(const ValueKey('mycourses.head.1')));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('mycourses.booking.1')), findsOneWidget);
    expect(find.byKey(const ValueKey('mycourses.no_packages')), findsOneWidget);
  });

  testWidgets('the subject starts both titles and never replaces a written one', (t) async {
    final d = CourseFormDraft(null);
    addTearDown(d.dispose);
    d.fillTitles('الفيزياء', 'Physics');
    expect((d.titleAr.text, d.titleEn.text), ('الفيزياء', 'Physics'));
    d.fillTitles('الكيمياء', 'Chemistry');
    expect((d.titleAr.text, d.titleEn.text), ('الكيمياء', 'Chemistry'));
    d.titleAr.text = 'الكيمياء مع أحمد';
    d.fillTitles('الأحياء', 'Biology');
    expect((d.titleAr.text, d.titleEn.text), ('الكيمياء مع أحمد', 'Biology'));
    d.fillTitles('', '');
    expect((d.titleAr.text, d.titleEn.text), ('الكيمياء مع أحمد', ''));
  });

  test('only a study subject sends a subject; going back to it brings the choice back', () {
    final p = CourseFormProvider()
      ..setProgramKind('subject')
      ..setSubject(4);
    expect(p.setupBodyForTest()['subject_id'], 4);
    p.setProgramKind('course');
    expect(p.setupBodyForTest().containsKey('subject_id'), isFalse);
    p.setProgramKind('subject');
    expect(p.setupBodyForTest()['subject_id'], 4);
  });

  testWidgets('the wizard asks the subject under "study subject" only', (t) async {
    t.view.physicalSize = const Size(1000, 2600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    AppConfig.disableList = [kPackagesFeature];
    await t1WizardSetUp(t1WizardApi());
    await t.pumpWidget(layoutHost(t1WizardForm(), scale: 1, scaffold: false));
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();
    expect(find.byKey(const ValueKey('wizard.subject')), findsNothing);
    await t.tap(find.byKey(const ValueKey('wizard.kind.subject')));
    await settle();
    expect(find.byKey(const ValueKey('wizard.subject')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('wizard.kind.course')));
    await settle();
    expect(find.byKey(const ValueKey('wizard.subject')), findsNothing);
  });
}
