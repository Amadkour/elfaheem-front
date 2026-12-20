// VISUAL review renders of Tea2Teach: my teacher page (approved with packages, refused), the profile wizard's four
// steps, the package wizard's three, the Quran page and its record sheet. 390x844 and 1360x900, Arabic, light.
// Compared by eye with D:/platform/design-match/ref/teacher/090 .. 100. Not a CI suite.
//
//   flutter test test/visual/redesign/t2/t2_teach_golden_test.dart --update-goldens [--plain-name "teach hub"]
@Tags(['visual'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppButton;
import 'package:flutter_education_app/features/quran/quran_teacher_hub.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart';
import 'package:flutter_education_app/features/teachers/teacher_onboarding.dart';
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart' show TeacherProfilePage;
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_api.dart';
import '../../../support/redesign/t1_wizard_fakes.dart' show t1WizardCourseJson;
import '../../../support/redesign/t2_fakes.dart';
import '../../../ui/teachers_layout_test.dart' show specialtiesFixture;
import '../../../ui/teachers_models_test.dart' show packageJson, profileJson;
import '../kit_golden_harness.dart';

Map<String, dynamic> _profile({String status = 'approved'}) => {
      ...profileJson(status: status),
      'name': 'أ. كريم منصور',
      'avatar_url': null,
      'gender': 'male',
      'subjects': ['quran', 'nahw'],
      'teaches': [
        {'name_ar': 'الرياضيات', 'name_en': 'Maths'},
        {'name_ar': 'الذكاء الاصطناعي', 'name_en': 'Artificial intelligence'},
      ],
      'bio': 'معلم خبرته ١٢ سنة، أشرح الفكرة قبل القاعدة وأتابع كل طالب أسبوعيًا.',
      'qualifications': 'بكالوريوس تربية، إجازة برواية حفص عن عاصم',
      'years_experience': 12,
      'rejection_reason': status == 'rejected' ? 'صورة الشهادة غير واضحة، ارفع نسخة أوضح.' : null,
      'documents': [
        {'id': 3, 'doc_type': 'id', 'required_document_type_id': 1, 'file_name': 'id_card.pdf', 'status': 'approved', 'size': 820000},
        {'id': 4, 'doc_type': 'ijazah', 'required_document_type_id': 2, 'file_name': 'ijazah.pdf', 'status': status == 'rejected' ? 'rejected' : 'pending', 'size': 1400000, 'rejection_reason': status == 'rejected' ? 'الصورة غير واضحة' : null},
      ],
    };

Map<String, dynamic> _pkg(int id, String title, {String subject = 'quran', int taken = 3, int max = 10, String status = 'published', double price = 300, String overbook = 'waitlist'}) => {
      ...packageJson(owner: true, seatsTaken: taken, max: max, status: status, price: price, overbook: overbook),
      'id': id,
      'title': title,
      'subject': subject,
      'teacher': {'user_id': 7, 'name': 'أ. كريم منصور', 'avatar_url': null, 'gender': 'male'},
    };

Map<String, FakeHandler> _routes({String status = 'approved'}) => {
      'GET /api/v1/me/teacher-profile': (_) => _profile(status: status),
      'GET /api/v1/me/public-profile': (_) => {
            'settings': {'is_public': true, 'fields': {'bio': true, 'stats': true, 'courses': true, 'growth': false, 'reviews': true}, 'landing_card': false},
            'available': ['bio', 'stats', 'courses', 'growth', 'reviews'], 'username': 'karim', 'username_confirmed': true, 'live': true,
            'link': 'https://alfheemacademy.com/@karim',
          },
      'GET /api/v1/me/courses-packages': (_) => {
            'items': [
              for (final (i, n) in const ['الرياضيات للصف الثالث', 'مقدمة في الذكاء الاصطناعي', 'الفيزياء الحديثة'].indexed)
                {
                  'course': {'id': 60 + i, 'name_ar': n, 'is_published': i != 2, 'state': i == 2 ? 'draft' : (i == 1 ? 'closed' : 'open'), 'booking_closed': i == 1, 'modes': ['online'], 'sells_by_package': true},
                  'packages': [if (i == 0) _pkg(11, 'باقة الشهر')], //
                },
            ],
          },
      'GET /api/v1/teachers/7': (_) => {
            ..._profile(status: status),
            'courses': [for (final (i, n) in const ['الرياضيات للصف الثالث', 'مقدمة في الذكاء الاصطناعي', 'الفيزياء الحديثة'].indexed) {...t1WizardCourseJson(), 'id': 60 + i, 'name_ar': n, 'is_enrolled': false, 'is_published': true}],
            'packages': [_pkg(11, 'باقة الشهر')],
          },
      'GET /api/v1/me/packages': (_) => [
            _pkg(11, 'تثبيت جزء عم', taken: 6),
            _pkg(12, 'أحكام النون الساكنة', taken: 10, overbook: 'none', price: 450),
            _pkg(13, 'النحو الميسر', subject: 'nahw', taken: 2, max: 8, price: 380),
            _pkg(14, 'مراجعة قبل الاختبار', subject: 'nahw', taken: 0, max: 12, status: 'draft', price: 250),
          ],
      'GET /api/v1/packages/11/enrollments': (_) => [
            for (final (i, n) in const ['مروان حسن', 'يوسف عادل', 'سيف الدين طارق'].indexed)
              {'id': 70 + i, 'user_id': 900 + i, 'name': n, 'avatar_url': null, 'status': 'active', 'paid': true, 'created_at': '2026-12-0${i + 1}T10:00:00'},
          ],
      'GET /api/v1/quran/meta': (_) => jsonDecode(File('test/fixtures/quran_meta.json').readAsStringSync()),
      'GET /api/v1/edu/countries': (_) => <dynamic>[],
      'GET /api/v1/courses/24/enrolled-students': (_) => [
            {'student_id': 1, 'name': 'مروان حسن', 'image_url': null},
            {'student_id': 2, 'name': 'يوسف عادل', 'image_url': null},
          ],
      'GET /api/v1/courses/25/enrolled-students': (_) => [
            {'student_id': 3, 'name': 'سيف الدين طارق', 'image_url': null},
          ],
      'GET /api/v1/me/quran/teacher-profile': (_) {
        final now = DateTime.now().toUtc();
        Map<String, dynamic> st(int id, String n, int course, int from, int to, int pct, int grade, int days) => {
              'student_id': id, 'name': n, 'image_url': null, 'course_id': course, 'from_surah': from, 'to_surah': to, 'percent': pct, 'last_grade': grade,
              'last_at': now.subtract(Duration(days: days)).toIso8601String(), //
            };
        return {
          'user_id': 7,
          'name': 'أ. كريم منصور',
          'gender': 'm',
          'status': 'published',
          'verified': true,
          'bio': 'مجاز برواية حفص عن عاصم، أدرّس الحفظ والتجويد للناشئة من ١٠ سنوات.',
          'ijazah': 'حفص عن عاصم',
          'riwaya': 'حفص عن عاصم',
          'goals': ['memorization', 'tajweed'],
          'session_types': ['group'],
          'recitations_7d': 18,
          'juz_done': 3,
          'students': [
            st(1, 'مروان حسن', 24, 78, 79, 72, 5, 0),
            st(2, 'يوسف عادل', 24, 80, 80, 58, 4, 1),
            st(3, 'سيف الدين طارق', 25, 81, 81, 41, 1, 3),
            st(4, 'آدم وليد', 24, 82, 82, 35, 3, 1),
            st(5, 'زياد خالد', 25, 114, 114, 100, 5, 2),
          ],
          'courses': [
            {'id': 24, 'name_ar': 'حلقة الفجر', 'name_en': 'Dawn circle', 'fees': 100, 'currency': 'EGP', 'delivery_mode': 'online'},
            {'id': 25, 'name_ar': 'تثبيت جزء عم', 'name_en': 'Juz Amma revision', 'fees': 80, 'currency': 'EGP', 'delivery_mode': 'in_person'},
          ],
        };
      },
    };

void main() {
  late StorageService storage;
  setUp(() async => storage = await kitGoldenSetUp());

  Future<void> render(WidgetTester tester, String name, Widget Function() build,
      {String status = 'approved', bool root = false, Future<void> Function(WidgetTester tester)? act}) async {
    await t2SetUp(t2Api(extra: _routes(status: status)));
    await kitRender(tester, 't2/$name', build,
        storage: storage, modes: const [false], langs: const ['ar'], scaffold: false, grow: !root, act: act, root: root);
  }

  testWidgets('teach hub', (t) => render(t, 'teach_hub', () => const TeacherHubPage()));
  testWidgets('teacher page', (t) => render(t, 'teacher_page', () => const TeacherProfilePage(teacherId: 7)));
  testWidgets('teach rejected', (t) => render(t, 'teach_rejected', () => const TeacherHubPage(), status: 'rejected'));
  for (final s in TeacherStep.values) {
    testWidgets('teach profile ${s.name}', (t) => render(t, 'teach_profile_${s.name}',
        () => TeacherOnboardingWizard(initial: TeacherProfile.fromJson(_profile(status: 'draft')), startAt: s, specialties: specialtiesFixture())));
  }
  testWidgets('teach package', (t) => render(t, 'teach_package',
      () => PackageWizardPage(initial: TeacherPackage.fromJson(_pkg(11, 'تثبيت جزء عم', status: 'draft')))));
  testWidgets('teach quran', (t) => render(t, 'quran', () => const QuranTeacherHubPage()));
  testWidgets('teach record', (t) async {
    final was = offlineReadsOnline;
    offlineReadsOnline = () => ValueNotifier<bool>(false);
    addTearDown(() => offlineReadsOnline = was);
    await render(t, 'quran_record', () => const QuranTeacherHubPage(), root: true, act: (t) async {
      unawaited(Future.sync(t.widget<AppButton>(find.byKey(const ValueKey('quran.hub.record'))).onPressed!));
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    });
  });
}
