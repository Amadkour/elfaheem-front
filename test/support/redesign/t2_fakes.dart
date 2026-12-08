// Redesign group T2 (teacher: analysis, money, certificates, exams, teaching): demo data from docs/redesign/CAST.md
// (أ. ماجد الشهري, his maths and physics groups) on top of FakeApi, for the layout tests and the review renders.
import 'package:flutter/foundation.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/courses/teacher/teacher_courses_provider.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fake_api.dart';

/// The teacher's four classes (CAST: maths and qudurat, boys' groups).
List<Map<String, dynamic>> t2CourseJson() => [
      {'id': 41, 'name_ar': 'الرياضيات ٣ ث، أ', 'name_en': 'Maths 3 S, A', 'students_count': 18, 'sessions_count': 24},
      {'id': 42, 'name_ar': 'الرياضيات ٣ ث، ب', 'name_en': 'Maths 3 S, B', 'students_count': 16, 'sessions_count': 24},
      {'id': 43, 'name_ar': 'تحصيلي رياضيات', 'name_en': 'Tahsili maths', 'students_count': 12, 'sessions_count': 16},
      {'id': 44, 'name_ar': 'قدرات كمي', 'name_en': 'Qudurat quantitative', 'students_count': 10, 'sessions_count': 12},
    ];

/// The class snapshots of GET /api/v1/data-lab/overview.
Map<String, dynamic> t2Overview() => {
      'items': [
        {
          'course_id': 41,
          'enabled': true,
          'progress': 71,
          'attendance': 88,
          'exam_avg': 74,
          'exam_pass_rate': 82,
          'at_risk': 3,
          'published_columns': 2,
          'at_risk_preview': [
            {'student_id': 101, 'name': 'تركي السبيعي', 'attendance': 44, 'exam_avg': 35},
            {'student_id': 102, 'name': 'عبدالله الدوسري', 'attendance': 72, 'exam_avg': 41},
          ],
        },
        {
          'course_id': 42,
          'enabled': true,
          'progress': 64,
          'attendance': 69,
          'exam_avg': 58,
          'exam_pass_rate': 54,
          'at_risk': 2,
          'published_columns': 1,
          'at_risk_preview': [
            {'student_id': 103, 'name': 'سلطان العمري', 'attendance': 52, 'exam_avg': 61},
          ],
        },
        {
          'course_id': 43,
          'enabled': true,
          'progress': 58,
          'attendance': 81,
          'exam_avg': 66,
          'exam_pass_rate': 70,
          'at_risk': 1,
          'published_columns': 0,
          'at_risk_preview': [],
        },
        {
          'course_id': 44,
          'enabled': true,
          'progress': 79,
          'attendance': 90,
          'exam_avg': 84,
          'exam_pass_rate': 91,
          'at_risk': 0,
          'published_columns': 3,
          'at_risk_preview': [],
        },
      ],
    };

/// Payouts: what can be withdrawn, two accounts, one request in progress.
Map<String, dynamic> t2PayoutStatus() => {
      'allowed': true,
      'min_amount': 200,
      'methods': [
        {'id': 'bank_account', 'label_ar': 'حساب بنكي', 'label_en': 'Bank account', 'automatic': false},
      ],
      'accounts': [
        {
          'id': 1,
          'method': 'bank_account',
          'label': 'مصرف الراجحي',
          'is_default': true,
          'details': {'bank_name': 'مصرف الراجحي', 'account_name': 'ماجد الشهري', 'iban': 'SA4480000000000000002207'},
        },
        {
          'id': 2,
          'method': 'bank_account',
          'label': 'البنك الأهلي',
          'details': {'bank_name': 'البنك الأهلي', 'account_name': 'ماجد الشهري', 'iban': 'SA0310000000608010167519'},
        },
      ],
      'summary': {'pending_balance': 8420.5, 'withdrawn_total': 36200, 'pending_withdrawal': 2360, 'total_net': 46980},
    };

Map<String, dynamic> t2Withdrawals() => {
      'items': [
        {
          'id': 9,
          'amount': 2360,
          'status': 'approved',
          'requested_at': '2026-11-22T09:00:00Z',
          'payout_method': 'bank_account',
          'bank_snapshot': {'method': 'bank_account', 'bank_name': 'مصرف الراجحي', 'iban': 'SA4480000000000000002207'},
        },
        {
          'id': 8,
          'amount': 6000,
          'status': 'paid',
          'requested_at': '2026-11-02T09:00:00Z',
          'payout_method': 'bank_account',
          'bank_reference': 'TRX-88214',
          'receipt_url': 'https://example.invalid/r/8',
          'bank_snapshot': {'method': 'bank_account', 'iban': 'SA4480000000000000002207'},
        },
        {
          'id': 7,
          'amount': 1500,
          'status': 'rejected',
          'requested_at': '2026-10-28T09:00:00Z',
          'payout_method': 'bank_account',
          'rejected_reason': 'اسم الحساب ما يطابق الهوية',
          'bank_snapshot': {'method': 'bank_account', 'iban': 'SA4480000000000000002207'},
        },
        {
          'id': 6,
          'amount': 8200,
          'status': 'paid',
          'requested_at': '2026-10-03T09:00:00Z',
          'payout_method': 'bank_account',
          'bank_reference': 'TRX-80117',
          'receipt_url': 'https://example.invalid/r/6',
          'bank_snapshot': {'method': 'bank_account', 'iban': 'SA4480000000000000002207'},
        },
      ],
    };

/// Earning rows for the monthly chart: six months up to this one (3.2K … 7.6K), this month split by course.
Map<String, dynamic> t2Earnings() {
  final now = DateTime.now().toUtc();
  final rows = <Map<String, dynamic>>[];
  var id = 1;
  void add(int back, double net, int course, String name) => rows.add({
        'id': id++,
        'teacher_id': 7,
        'course_id': course == 0 ? null : course,
        'course_name': course == 0 ? null : name,
        'gross_amount': net * 1.1,
        'platform_fee': net * .1,
        'net_amount': net,
        'status': 'pending',
        'earned_at': DateTime.utc(now.year, now.month - back, 3, 9).toIso8601String(),
      });
  add(0, 3496, 41, 'تحصيلي رياضيات');
  add(0, 2356, 42, 'الرياضيات ٣ ث');
  add(0, 1140, 43, 'قدرات كمي');
  add(0, 608, 0, '');
  for (final (back, v) in [(1, 8100.0), (2, 9400.0), (3, 6800.0), (4, 4100.0), (5, 3200.0)]) {
    add(back, v, 41, 'تحصيلي رياضيات');
  }
  return {'items': rows, 'total': rows.length};
}

/// Certificate requests (three students finished the course).
List<Map<String, dynamic>> t2CertRequests() => [
      for (final (i, name, p) in [(1, 'راكان الحربي', 100), (2, 'جواد الغامدي', 100), (3, 'تركي السبيعي', 86)])
        {
          'request_id': i,
          'certificate_id': 5,
          'certificate_title': 'شهادة إتمام',
          'course_id': 41,
          'course_name_ar': 'الرياضيات ٣ ث، أ',
          'course_name_en': 'Maths 3 S, A',
          'student_id': 100 + i,
          'student_name': name,
          'progress': p,
          'status': 'pending',
          'created_at': '2026-11-24T08:00:00Z',
        },
    ];

List<Map<String, dynamic>> t2CertDesigns() => [
      {'id': 1, 'name': 'الكلاسيكي الذهبي', 'orientation': 'landscape', 'can_edit': true, 'langs': ['ar', 'en'], 'apply_all': true},
      {'id': 2, 'name': 'الليلي', 'orientation': 'landscape', 'can_edit': true, 'langs': ['ar']},
    ];

Map<String, dynamic> t2DeviceRequests() => {
      'items': [
        {
          'id': 1,
          'student_id': 101,
          'student_name': 'راكان الحربي',
          'course_id': 41,
          'course_name': 'الرياضيات ٣ ث',
          'old_device_name': 'iPhone 12',
          'new_device_name': 'iPhone 15',
          'created_at': '2026-11-25T09:00:00Z',
        },
        {
          'id': 2,
          'student_id': 102,
          'student_name': 'نواف القحطاني',
          'course_id': 43,
          'course_name': 'تحصيلي رياضيات',
          'new_device_name': 'Galaxy S24',
          'created_at': '2026-11-24T09:00:00Z',
        },
      ],
      'approved_month': 9,
    };

Map<String, dynamic> t2Ads() => {
      'settings': {'price_per_day': 20, 'requires_approval': true},
      'items': [
        {
          'id': 1,
          'title': 'جهّز للتحصيلي مع أ. ماجد',
          'body': 'يفتح دورة تحصيلي رياضيات',
          'media_type': 'image',
          'status': 'approved',
          'is_active': true,
          'impressions': 8200,
          'clicks': 612,
          'ctr': 7.5,
        },
        {
          'id': 2,
          'title': 'القدرات الكمي في ٤ أسابيع',
          'body': 'يفتح دورة قدرات كمي',
          'media_type': 'video',
          'status': 'approved',
          'is_active': true,
          'impressions': 4200,
          'clicks': 248,
          'ctr': 5.9,
        },
        {
          'id': 3,
          'title': 'ملخص الدوال الأسية',
          'body': 'يفتح المتجر',
          'media_type': 'image',
          'status': 'pending',
          'is_active': true,
          'impressions': 0,
          'clicks': 0,
        },
        {
          'id': 4,
          'title': 'خصم ٥٠٪ لأول ١٠ طلاب',
          'body': 'رابط خارجي',
          'media_type': 'link',
          'status': 'rejected',
          'review_note': 'الروابط الخارجية للدفع غير مسموحة',
          'is_active': true,
          'impressions': 0,
          'clicks': 0,
        },
      ],
    };

Map<String, dynamic> t2Flags() => {
      'thresholds': {'min_students': 3, 'min_wrong_tries': 2},
      'items': [
        {
          'question_id': 1,
          'exam_id': 7,
          'exam_name': 'اختبار الدوال الأسية',
          'title': 'ما حل المعادلة 2^(x+1) = 32؟',
          'options': ['x = 4', 'x = 5', 'x = 16', 'x = 6'],
          'correct_answer': 'x = 4',
          'students_failed': 12,
          'students_total': 16,
          'option_shares': [28, 51, 14, 7],
          'max_wrong_tries': 4,
          'avg_wrong_tries': 2.4,
          'total_wrong': 29,
          'score': 72,
          'students': [
            {'student_id': 101, 'name': 'فيصل العنزي', 'wrong_count': 3},
            {'student_id': 102, 'name': 'راكان الحربي', 'wrong_count': 2},
          ],
        },
        {
          'question_id': 2,
          'exam_id': 8,
          'exam_name': 'تجريبي ٣',
          'title': 'إذا كان ميل المستقيم ٣ ويمر بالنقطة (١، ٢)، فما معادلته؟',
          'options': ['y = 3x + 2', 'y = 3x − 1', 'y = x + 3', 'y = 2x + 3'],
          'correct_answer': 'y = 3x − 1',
          'students_failed': 12,
          'max_wrong_tries': 3,
          'avg_wrong_tries': 1.9,
          'total_wrong': 23,
          'score': 66,
          'students': [
            {'student_id': 103, 'name': 'سعد المطيري', 'wrong_count': 3},
            {'student_id': 104, 'name': 'نواف القحطاني', 'wrong_count': 2},
          ],
        },
      ],
    };

Map<String, dynamic> t2StoreItems() => {
      'total': 3,
      'income': [
        {'currency': 'EGP', 'amount': 5325, 'sales': 186},
      ],
      'items': [
        {
          'id': 1,
          'kind': 'summary',
          'title_ar': 'ملخص الدوال الأسية',
          'title_en': 'Exponential functions summary',
          'status': 'published',
          'base_price': 25,
          'currency': 'EGP',
          'has_file': true,
          'sales_count': 84,
        },
        {
          'id': 2,
          'kind': 'ebook',
          'title_ar': 'بنك أسئلة القدرات الكمي',
          'title_en': 'Qudurat question bank',
          'status': 'published',
          'base_price': 45,
          'currency': 'EGP',
          'has_file': true,
          'sales_count': 102,
        },
        {
          'id': 3,
          'kind': 'notes',
          'title_ar': 'ملخص التحصيلي الشامل',
          'title_en': 'Tahsili summary',
          'status': 'draft',
          'base_price': 30,
          'currency': 'EGP',
        },
      ],
    };

/// Every route the T2 screens call, answered with the demo data.
Map<String, FakeHandler> t2Routes() => {
      'GET /api/v1/data-lab/overview': (_) => t2Overview(),
      'GET /api/v1/teacher/payout/status': (_) => t2PayoutStatus(),
      'GET /api/v1/teacher/withdrawals': (_) => t2Withdrawals(),
      'GET /api/v1/teacher/earnings': (_) => t2Earnings(),
      'GET /api/v1/teacher/payout/methods': (_) => {
            'country': 'SA',
            'methods': [
              {
                'id': 'bank_account',
                'fields': [
                  {'key': 'account_name', 'required': true},
                  {'key': 'bank_name', 'required': true},
                  {'key': 'iban', 'required': true},
                  {'key': 'swift_code', 'required': false},
                ],
              },
            ],
          },
      'GET /api/v1/teacher/certificate-requests': (_) => t2CertRequests(),
      'GET /api/v1/certificate-designs': (_) => t2CertDesigns(),
      'GET /api/v1/devices/teacher/switch-requests': (_) => t2DeviceRequests(),
      'GET /api/v1/teacher/ads': (_) => t2Ads(),
      'GET /api/v1/teacher/courses/41/read-flags': (_) => t2Flags(),
      'GET /api/v1/store/manage/items': (_) => t2StoreItems(),
      'GET /api/v1/categories': (_) => <dynamic>[],
    };

/// A course list that is already loaded (no request).
class T2CoursesProvider extends TeacherCoursesProvider {
  T2CoursesProvider({List<TeacherCourse>? courses})
      : _courses = courses ?? [for (final j in t2CourseJson()) TeacherCourse.fromJson(j)],
        super(followMode: false);

  final List<TeacherCourse> _courses;

  @override
  List<TeacherCourse> get allCourses => List.unmodifiable(_courses);

  @override
  bool get loadedOnce => true;

  @override
  Future<void> ensureLoaded() async {}
}

/// Installs [api] (the T2 routes plus [extra]) for the current test and signs the demo teacher in.
Future<MyAuthProvider> t2SetUp(FakeApi api) async {
  SharedPreferences.setMockInitialValues({});
  mockRequestPlugins();
  final storage = await StorageService.getInstance();
  await storage.saveUser({'id': 7, 'name': 'ماجد الشهري', 'gmail': 'teacher@example.test', 'role': 'teacher'});
  api.install();
  addTearDown(api.uninstall);
  return MyAuthProvider(storage: storage)..loadCachedUser();
}

FakeApi t2Api({Map<String, FakeHandler>? extra}) =>
    FakeApi({...t2Routes(), ...?extra}, latency: kDebugMode ? const Duration(milliseconds: 10) : Duration.zero);
