// The CAST data for the discovery / teachers / analysis review renders (stu_discover_golden_test.dart).
import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter/widgets.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/student/list/courses_list_screen.dart';
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_api.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_provider.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_screen.dart';
import 'package:flutter_education_app/features/data_lab/data_lab_models.dart';
import 'package:flutter_education_app/features/attendance/analysis/student/student_attendance_model.dart';
import 'package:provider/provider.dart';
import 'package:flutter_test/flutter_test.dart';

String stuT(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

class DiscoverShot {
  const DiscoverShot(this.name, this.page, {this.then, this.langs = const ['ar']});
  final String name;
  final Widget Function() page;
  final Future<void> Function(WidgetTester tester)? then;
  final List<String> langs;
}

const _subjects = [
  (1, 'الرياضيات', 'Mathematics'),
  (2, 'الفيزياء', 'Physics'),
  (3, 'الكيمياء', 'Chemistry'),
  (4, 'الأحياء', 'Biology'),
  (5, 'اللغة الإنجليزية', 'English'),
  (6, 'لغتي', 'Arabic'),
  (7, 'القدرات والتحصيلي', 'Qudurat and Tahsili'),
  (8, 'البرمجة', 'Programming'),
];

Map<String, dynamic> catalogCourse(int id, String ar, String en, int cat, String teacher, int lessons,
        {num fees = 149, double rating = 4.8, String type = 'online', bool enrolled = false}) =>
    {
      'id': id,
      'name_ar': ar,
      'name_en': en,
      'image_url': '',
      'is_enrolled': enrolled,
      'is_subscribed': enrolled,
      'is_published': true,
      'is_private': false,
      'sessions_count': lessons,
      'materials_total': lessons,
      'rating': rating,
      'reviews_count': 120,
      'students_count': 340,
      'teacher': {'id': id + 100, 'name': teacher, 'created_at': '2026-01-01T00:00:00'},
      'category': {'id': cat, 'name_ar': _subjects[cat - 1].$2, 'name_en': _subjects[cat - 1].$3},
      'type': type,
      'fees': fees,
      'currency': 'SAR',
    };

Map<String, dynamic> catalog() {
  final items = [
    catalogCourse(41, 'القدرات الكمي: تأسيس كامل', 'Qudurat quantitative: full foundation', 7,
        stuT('أ. خالد المطيري', 'Mr. Khalid Al-Mutairi'), 20, type: 'hybrid'),
    catalogCourse(42, 'الرياضيات ٢ ثانوي، الفصل الأول', 'Maths 2, term 1', 1, stuT('أ. ماجد الشهري', 'Mr. Majed Al-Shehri'), 24,
        type: 'hybrid'),
    catalogCourse(43, 'الكيمياء: المحاليل والأحماض', 'Chemistry: solutions and acids', 3, stuT('أ. ماهر السبيعي', 'Mr. Maher'), 14,
        fees: 0),
    catalogCourse(44, 'الفيزياء: الكهرباء', 'Physics: electricity', 2, stuT('أ. فهد المطيري', 'Mr. Fahad Al-Mutairi'), 18),
    catalogCourse(45, 'الإنجليزي: محادثة', 'English: conversation', 5, stuT('أ. خالد العتيبي', 'Mr. Khalid Al-Otaibi'), 30),
    catalogCourse(46, 'البرمجة بالبايثون', 'Python programming', 8, stuT('أ. سارة القحطاني', 'Ms. Sara'), 22),
  ];
  return {'items': items, 'total': items.length};
}

Map<String, Object? Function(RequestOptions o)> discoverRoutes() => {
      'GET /api/v1/categories': (_) => [
            for (final (id, ar, en) in _subjects) {'id': id, 'name_ar': ar, 'name_en': en, 'description': '', 'image_url': null},
          ],
      'GET /api/v1/courses': (_) => catalog(),
      'GET /api/v1/teachers': (_) => {'items': teachersList(), 'total': 6, 'page': 1},
    };

final discoverShots = <DiscoverShot>[
  DiscoverShot('explore', () => const CoursesListScreen(homeCourses: [], forMyCourses: false), langs: const ['ar', 'en']),
  DiscoverShot('teachers', () => const TeachersTab(), langs: const ['ar', 'en']),
  DiscoverShot('analysis',
      () => ChangeNotifierProvider(create: (_) => StudentAnalyticsProvider(api: StuAnalyticsApi()), child: const StudentAnalyticsScreen()),
      langs: const ['ar', 'en']),
];

Map<String, dynamic> teacherJson(int id, String ar, String en, String g, List<String> subs, List<String> del, double r, int n,
        {List<String> types = const ['group', 'individual'], int packages = 2}) =>
    {
      'user_id': id,
      'name': stuT(ar, en),
      'gender': g,
      'subjects': subs,
      'delivery': del,
      'session_types': types,
      'rating': r,
      'reviews_count': n,
      'packages_count': packages,
      'status': 'approved',
      'bio': stuT('أحفّظ بالتكرار والربط بين الآيات، وأتابع كل طالب أسبوعيًا حتى يتقن.',
          'I teach memorisation by repetition and linking the verses, and follow every student each week.'),
      'qualifications': stuT('إجازة برواية حفص عن عاصم', 'An ijazah in Hafs from Asim'),
      'languages': ['ar', 'en'],
      'years_experience': 12,
    };

List<Map<String, dynamic>> teachersList() => [
      teacherJson(1, 'أ. ماجد الشهري', 'Mr. Majed Al-Shehri', 'male', ['quran', 'tajweed'], ['online'], 4.9, 213),
      teacherJson(2, 'أ. فهد المطيري', 'Mr. Fahad Al-Mutairi', 'male', ['fiqh'], ['online', 'offline'], 4.8, 140),
      teacherJson(3, 'أ. خالد العتيبي', 'Mr. Khalid Al-Otaibi', 'male', ['nahw'], ['online'], 5.0, 98, types: const ['individual']),
      teacherJson(4, 'أ. سلطان العتيبي', 'Mr. Sultan Al-Otaibi', 'male', ['tajweed', 'quran'], ['online', 'offline'], 4.7, 76),
      teacherJson(5, 'أ. خالد الزهراني', 'Mr. Khalid Al-Zahrani', 'male', ['fiqh', 'nahw'], ['online'], 4.8, 302, types: const ['group']),
      teacherJson(6, 'أ. عبدالله الغامدي', 'Mr. Abdullah Al-Ghamdi', 'male', ['nahw'], ['offline'], 4.9, 65),
    ];

/// The CAST analysis (Stu2Analysis): maths 64, physics 71, English 81, chemistry 32 (needs a push).
class StuAnalyticsApi extends StudentAnalyticsApi {
  static const _c = [
    (1, 'الرياضيات', 'Mathematics', 'أ. ماجد الشهري', 'Mr. Majed Al-Shehri', 24, 64.0, (11, 12), [('الدوال الأسية', 'Exponential functions', 88.0, true)], 2),
    (2, 'الفيزياء', 'Physics', 'أ. فهد المطيري', 'Mr. Fahad Al-Mutairi', 18, 71.0, (9, 10), [('الحركة الدائرية', 'Circular motion', 48.0, false)], 4),
    (3, 'الإنجليزي', 'English', 'أ. خالد العتيبي', 'Mr. Khalid Al-Otaibi', 30, 81.0, (12, 12), [('Unit 3 Quiz', 'Unit 3 Quiz', 94.0, true)], 1),
    (5, 'الكيمياء', 'Chemistry', 'أ. ماهر السبيعي', 'Mr. Maher Al-Subaie', 16, 32.0, (4, 7), <(String, String, double, bool)>[], 2),
  ];

  @override
  Future<List<EnrolledCourse>> fetchMyEnrollments() async => [
        for (final c in _c)
          EnrolledCourse(id: c.$1, title: stuT(c.$2, c.$3), teacherName: stuT(c.$4, c.$5), sessionsCount: c.$6, progress: c.$7.round()),
      ];

  @override
  Future<DlProfile?> fetchMyProfile({int? courseId}) async => DlProfile.fromJson({
        'student': {'id': 7, 'name': stuT('فيصل العنزي', 'Faisal Al-Anazi')},
        'overall': {'progress': 62, 'attendance': 92, 'exam_avg': 86, 'review_flags': 9, 'read_flags': 2},
        'courses': [
          for (final c in _c)
            {
              'course': {'id': c.$1, 'title': stuT(c.$2, c.$3)},
              'progress': c.$7,
              'attendance': {'rate': c.$8.$1 / c.$8.$2 * 100, 'attended': c.$8.$1, 'held': c.$8.$2},
              'exams': {
                'avg': c.$9.isEmpty ? null : c.$9.first.$3,
                'items': [for (final e in c.$9) {'name': stuT(e.$1, e.$2), 'best_percentage': e.$3, 'attempts': 1, 'passed': e.$4}],
              },
              'flags': {'review': c.$10, 'read': 0},
              'columns': [
                {'key': 'progress', 'label': 'Progress', 'kind': 'builtin', 'value': c.$7, 'class_avg': 60},
                {'key': 'attendance', 'label': 'Attendance', 'kind': 'builtin', 'class_avg': 85},
                {'key': 'exam_avg', 'label': 'Exam average', 'kind': 'builtin', 'class_avg': 75},
              ],
            },
        ],
      });
}
