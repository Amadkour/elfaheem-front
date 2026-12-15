// Redesign group T1 (teacher: the course page): demo data from docs/redesign/CAST.md (أ. هشام فؤاد, the course
// "الرياضيات ٣ ث، أ") on top of FakeApi, for the layout tests and the review renders.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/features/home/teacher/teacher_models.dart';

import '../fake_api.dart';
import 't1_class_fakes.dart' hide t1Api, t1SetUp;
import 't2_fakes.dart';

/// GET /courses/41: a published live course (CAST).
Map<String, dynamic> t1CourseJson({bool draft = false}) => {
      'id': 41,
      'name_ar': draft ? 'كيمياء ١ ثانوي' : 'الرياضيات ٣ ثانوي، مجموعة أ',
      'name_en': draft ? 'Chemistry 1 secondary' : 'Maths 3 secondary, group A',
      'description_ar': 'الحد العام ومجموع متتابعة هندسية منتهية، مع تطبيقات من أسئلة الامتحانات.',
      'description_en': 'The general term and the sum of a finite geometric sequence.',
      'students_count': draft ? 0 : 8,
      'sessions_count': draft ? 0 : 24,
      'type': 'live',
      'is_private': !draft,
      'is_published': !draft,
      'currency': 'EGP',
      'price': draft ? 350 : 450,
      'final_price': draft ? 350 : 450,
      'total_hours': 20,
      'expected_hours': 30,
      'category': {'id': 1, 'name_ar': 'الرياضيات', 'name_en': 'Mathematics'},
    };

/// The course page payload (GET /course-profile/41) from a real server payload, retargeted at the demo course.
Map<String, dynamic> t1ProfileJson({bool draft = false}) {
  final raw = jsonDecode(File('test/fixtures/payloads/course_page_staff.json').readAsStringSync()) as Map<String, dynamic>;
  final p = Map<String, dynamic>.from(raw['payload'] as Map);
  final course = Map<String, dynamic>.from(p['course'] as Map)
    ..['id'] = 41
    ..['name_ar'] = t1CourseJson(draft: draft)['name_ar']
    ..['name_en'] = t1CourseJson(draft: draft)['name_en'];
  final page = Map<String, dynamic>.from(p['page'] as Map);
  final now = DateTime.now().toUtc();
  String at(Duration d) => now.add(d).toIso8601String().replaceAll('Z', '');
  page['counts'] = Map<String, dynamic>.from(page['counts'] as Map)
    ..['students'] = draft ? 0 : 8
    ..['sessions_total'] = draft ? 0 : 24
    ..['sessions_done'] = draft ? 0 : 18
    ..['lectures'] = draft ? 0 : 20
    ..['sections'] = draft ? 0 : 4
    ..['hours'] = 20.0;
  if (draft) {
    page['setup'] = {
      'steps': [
        {'key': 'cover', 'done': true},
        {'key': 'description', 'done': true},
        {'key': 'schedule', 'done': false},
        {'key': 'rules', 'done': false},
        {'key': 'first_exam', 'done': false},
      ],
      'done': 2,
      'total': 5,
    };
    page
      ..['next'] = null
      ..['week'] = {'source': 'course', 'slots': <dynamic>[]}
      ..['rules'] = {'items': <dynamic>[]}
      ..['attendance'] = null
      ..['personal'] = {'rating': null, 'reviews': 0, 'distribution': <dynamic>[], 'path': <dynamic>[]};
    return {
      ...p,
      'course': course,
      'page': page,
      'tracks': {'lecture': <dynamic>[], 'section': <dynamic>[]},
    };
  }
  Map<String, dynamic> row(int id, String name, String track, Duration d, {int materials = 3}) => {
        'id': id,
        'name': name,
        'type': 'live',
        'track': track,
        'scheduled_at': at(d),
        'duration_minutes': 50,
        'order': id,
        'group_no': track == 'section' ? 1 : null,
        'attendance_enabled': true,
        'live_now': false,
        'materials_count': materials,
        'materials': <dynamic>[],
        'upcoming': !d.isNegative,
      };
  page
    ..['setup'] = null
    ..['next'] = {
      'id': 104,
      'name': 'المتتابعات الهندسية',
      'track': 'lecture',
      'group_no': null,
      'scheduled_at': at(const Duration(hours: 2, minutes: 5)),
      'duration_minutes': 50,
      'live_now': false,
      'attendance_enabled': true,
    }
    ..['week'] = {
      'source': 'course',
      'slots': [
        {'day': 'sunday', 'start': '19:30', 'end': '20:20', 'track': 'lecture', 'group_no': null},
        {'day': 'tuesday', 'start': '19:30', 'end': '20:20', 'track': 'lecture', 'group_no': null},
        {'day': 'thursday', 'start': '16:00', 'end': '16:50', 'track': 'lecture', 'group_no': null},
      ],
    }
    ..['rules'] = t1Rules()
    ..['sections'] = t1Sections()
    ..['attendance'] = {
      'rate': 87.0,
      'at_risk': 0,
      'recent': [
        for (final (i, r) in [92, 88, 74, 90, 85].indexed) {'at': at(Duration(days: i * 3 - 14)), 'rate': r},
      ],
    }
    ..['personal'] = {
      'rating': 4.8,
      'reviews': 7,
      'distribution': [6, 1, 0, 0, 0],
      'path': [
        {'id': 51, 'name_ar': 'الرياضيات: المراجعة النهائية', 'name_en': 'Maths: final review', 'image_url': null},
      ],
      'earnings': {'currency': 'EGP', 'weeks': [300, 450, 600, 450, 900, 1200, 1800, 2500], 'total': 8200.0},
    };
  return {
    ...p,
    ...t1ProfilePayload(),
    'course': {...course, if (t1OrgCourse) 'kind': 'org', if (t1OrgCourse) 'org': {'id': 3, 'name': 'مدرسة النور'}},
    'page': page,
    'tracks': {
      'lecture': [
        row(100, 'الدوال الأسية', 'lecture', const Duration(days: -8)),
        row(101, 'اللوغاريتمات وخصائصها', 'lecture', const Duration(days: -6), materials: 0),
        row(102, 'المتتابعات الحسابية', 'lecture', const Duration(days: -4), materials: 0),
        row(104, 'المتتابعات الهندسية', 'lecture', const Duration(hours: 2, minutes: 5)),
        row(105, 'مراجعة الوحدة الثالثة', 'lecture', const Duration(days: 4)),
      ],
      'section': [row(103, 'حل تمارين المتتابعات', 'section', const Duration(days: 2))],
    },
  };
}

String _iso(DateTime d) => d.toIso8601String();

/// The course's sessions (GET /courses/41/sessions): done ones, one on air, one next.
List<Map<String, dynamic>> t1SessionsJson() {
  final base = DateTime.now().toUtc().subtract(const Duration(days: 8)).add(const Duration(hours: 2));
  const names = [
    ('الدوال الأسية', 'lecture', 4),
    ('اللوغاريتمات وخصائصها', 'lecture', 3),
    ('المتتابعات الحسابية', 'lecture', 5),
    ('سكشن حل المتتابعات', 'section', 2),
    ('المتتابعات الهندسية', 'lecture', 3),
  ];
  return [
    for (final (i, n) in names.indexed)
      {
        'id': 100 + i,
        'course_id': 41,
        'name': n.$1,
        'description': 'شرح وتطبيقات',
        'type': 'live',
        'track': n.$2,
        'scheduled_at': _iso(base.add(Duration(days: i * 2))),
        'created_at': _iso(base),
        'duration_minutes': 50,
        'order': i,
        'is_live_active': false,
        'total_materials': n.$3,
        'complete_materials': n.$3,
      },
  ];
}

/// A class's material (GET /sessions/{id}/materials): the recording, the slides, a link, as many as the row says.
List<Map<String, dynamic>> t1MaterialsJson(int sessionId) {
  final total = t1SessionsJson().firstWhere((s) => s['id'] == sessionId)['total_materials'] as int;
  const items = [
    ('تسجيل الحصة', 'recorded', 420 * 1024 * 1024, 3000),
    ('شرائح المتتابعات', 'pdf', 2 * 1024 * 1024 + 400000, null),
    ('تمارين تفاعلية', 'link', null, null),
    ('ورقة عمل', 'document', 640 * 1024, null),
    ('صورة السبورة', 'image', 900 * 1024, null),
  ];
  return [
    for (final (i, m) in items.take(total).indexed)
      {
        'id': sessionId * 10 + i,
        'session_id': sessionId,
        'name': m.$1,
        'type': m.$2,
        'file_size': m.$3,
        'duration_seconds': m.$4,
        'order': i,
        'url': 'https://example.com/$i',
        'created_at': _iso(DateTime.now().toUtc().subtract(const Duration(days: 1))),
        if (m.$2 == 'recorded') ...{'captions_status': 'ready', 'captions_url': 'https://example.com/c.vtt'},
      },
  ];
}

Map<String, FakeHandler> t1CourseRoutes({bool draft = false}) => {
      if (!draft) ...t1Routes(),
      'GET /api/v1/courses/41': (_) => t1CourseJson(draft: draft),
      'GET /api/v1/courses/41/sessions': (_) => {'items': draft ? <dynamic>[] : t1SessionsJson(), 'total': draft ? 0 : 5},
      for (final s in t1SessionsJson()) 'GET /api/v1/sessions/${s['id']}/materials': (_) => t1MaterialsJson(s['id'] as int),
      'GET /api/v1/course-profile/41': (_) => t1ProfileJson(draft: draft),
      'GET /api/v1/data-lab/config': (_) => {'enabled': false},
      'GET /api/v1/exam/exams/mine': (_) => {'items': draft ? <dynamic>[] : t1ExamsJson()},
    };

/// The course's exams (GET /exam/exams/mine, Tea1Course "الاختبارات"): one waiting for grading, one with its results
/// out, one draft.
List<Map<String, dynamic>> t1ExamsJson() {
  Map<String, dynamic> g({required String state, int submitted = 8, int open = 0, bool degrees = false, bool published = false}) => {
        'ended': true,
        'state': state,
        'submitted': submitted,
        'answers_open': open,
        'has_degrees': degrees,
        'results_published': published,
      };
  return [
    {'id': 71, 'course_id': 41, 'title': 'اختبار الوحدة الثانية', 'status': 'closed', 'question_count': 15, 'ends_at': '2026-11-20T18:00:00Z', 'grading': g(state: 'waiting', open: 3)},
    {'id': 72, 'course_id': 41, 'title': 'اختبار قصير: الدوال', 'status': 'closed', 'question_count': 10, 'ends_at': '2026-11-10T18:00:00Z', 'grading': g(state: 'corrected', degrees: true, published: true)},
    {'id': 73, 'course_id': 41, 'title': 'اختبار الوحدة الثالثة', 'status': 'draft', 'question_count': 12},
  ];
}

TeacherCourse t1Course({bool draft = false}) => TeacherCourse.fromJson(t1CourseJson(draft: draft));

/// The T2 routes plus this group's.
FakeApi t1Api({bool draft = false, Map<String, FakeHandler>? extra}) =>
    t2Api(extra: {...t1CourseRoutes(draft: draft), ...?extra});
