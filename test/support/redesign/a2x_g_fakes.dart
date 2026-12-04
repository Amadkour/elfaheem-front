// Redesign split v7/sup2-g (admin students and teachers): demo data near the reference's numbers (AdmStudents,
// AdmTeachers) on top of FakeApi and the A1 fakes. NextBrain-neutral: EGP, generic names.
import 'package:dio/dio.dart' show RequestOptions;

import '../fake_api.dart';
import 'a1_fakes.dart';

const _students = [
  ('ريم الحربي', 'reem.alharbi@mail.com'),
  ('فيصل العنزي', 'faisal.anzi@mail.com'),
  ('عبدالرحمن الشمري', 'abdulrahman.sh@mail.com'),
  ('لمى القحطاني', 'lama.q@mail.com'),
  ('سعود المطيري', 'saud.m@mail.com'),
  ('جود الزهراني', 'jood.z@mail.com'),
  ('تركي السبيعي', 'turki.s@mail.com'),
  ('نوف العتيبي', 'nouf.o@mail.com'),
];

const _teachers = [
  ('أ. نورة القحطاني', 'noura.q@mail.com'),
  ('أ. ماجد الشهري', 'majed.sh@mail.com'),
  ('أ. ريم السبيعي', 'reem.s@mail.com'),
  ('أ. خالد الغامدي', 'khaled.g@mail.com'),
  ('أ. هند الدوسري', 'hind.d@mail.com'),
  ('أ. فهد المطيري', 'fahad.m@mail.com'),
];

/// One row of GET /api/v1/admin/users, near the reference's rows.
Map<String, dynamic> gUser(int i, String role) {
  final (name, mail) = role == 'teacher' ? _teachers[i % _teachers.length] : _students[i % _students.length];
  final now = DateTime.now().toUtc();
  final last = [
    const Duration(hours: 2),
    const Duration(minutes: 20),
    const Duration(days: 1),
    const Duration(days: 41),
    const Duration(days: 3),
    const Duration(days: 6),
    const Duration(days: 90),
    const Duration(hours: 1),
  ][i % 8];
  final sub = switch (i % 8) {
    0 || 1 || 4 || 7 => {'status': 'active', 'plan_code': 'yearly', 'amount': 990, 'currency': 'EGP'},
    2 => {'status': 'pending', 'plan_code': 'monthly', 'amount': 99, 'currency': 'EGP'},
    5 => {'status': 'expired', 'plan_code': 'monthly', 'amount': 99, 'currency': 'EGP'},
    _ => null,
  };
  return {
    'id': 100 + i,
    'name': name,
    'gmail': mail,
    'phone': '+2010041${1000 + i}',
    'role': role,
    'country': 'EG',
    'is_active': i % 8 != 3,
    'is_verified': i % 3 != 2,
    'pending_deletion': i % 8 == 6,
    'created_at': DateTime.utc(2025, 1 + i % 12, 5 + i).toIso8601String(),
    'last_login': now.subtract(last).toIso8601String(),
    'login_times': 40 + i * 37,
    'courses_count': role == 'teacher' ? [4, 6, 3, 2, 5, 1][i % 6] : 0,
    'enrolled_courses': role == 'student'
        ? [for (var k = 0; k < [6, 4, 2, 1, 5, 3, 0, 7][i % 8]; k++) {'id': 41 + k, 'name': 'الرياضيات', 'status': 'active'}]
        : [],
    'subscription': role == 'student' ? sub : null,
    'image_url': null,
  };
}

/// The routes of the students and teachers pages.
Map<String, FakeHandler> gRoutes() => {
      ...a1Routes(),
      'GET /api/v1/admin/users': (o) {
        final q = o.uri.queryParameters;
        final role = q['role'] ?? 'student';
        final size = int.tryParse(q['size'] ?? '') ?? 20;
        final teacher = role == 'teacher';
        // the hero's counts ask for one row with a filter: answer with the filter's total
        final total = switch ((q['status'], q['created_from'], q['subscription_status'], q['subscribed'] ?? q['verified'])) {
          ('active', _, _, _) => teacher ? 291 : 21902,
          ('pending_deletion', _, _, _) => teacher ? 2 : 12,
          (_, final String _, _, _) => teacher ? 9 : 612,
          (_, _, 'pending', _) => 48,
          (_, _, _, 'true') => teacher ? 246 : 8430,
          _ => teacher ? 318 : 24810,
        };
        final n = size < 5 ? size : (teacher ? 6 : 8);
        return {
          'items': [for (var i = 0; i < n; i++) gUser(i, role)],
          'total': total,
          'page': 1,
          'size': size,
          'pages': 1,
        };
      },
      'GET /api/v1/admin/teachers': (_) => {'items': [], 'total': 14, 'page': 1},
    };

/// GET /api/v1/admin/users/{id} of a student near the reference's account tab: a yearly subscription with history,
/// two devices, both contacts verified.
Map<String, dynamic> gStudentDetail(int id) {
  final now = DateTime.now().toUtc();
  String at(Duration d) => now.subtract(d).toIso8601String();
  String ahead(Duration d) => now.add(d).toIso8601String();
  return {
    ...gUser(0, 'student'),
    'id': id,
    'dob': '2009-07-03',
    'login_times': 412,
    'email_verified': true,
    'phone_verified': true,
    'created_at': DateTime.utc(2025, 9, 5).toIso8601String(),
    'last_device_switch_at': at(const Duration(days: 12)),
    'devices': [
      {'id': 1, 'device_name': 'iPhone 13, NextBrain app', 'bound_at': at(const Duration(days: 120)), 'last_seen_at': at(const Duration(hours: 2))},
      {'id': 2, 'device_name': 'Windows laptop, Chrome', 'bound_at': at(const Duration(days: 75)), 'last_seen_at': at(const Duration(days: 12))},
    ],
    'subscriptions': [
      {'id': 9, 'plan_code': 'yearly', 'status': 'active', 'starts_at': at(const Duration(days: 78)), 'ends_at': ahead(const Duration(days: 287)), 'amount': 990, 'currency': 'EGP', 'payment_method': 'card'},
      {'id': 8, 'plan_code': 'monthly', 'status': 'expired', 'starts_at': at(const Duration(days: 140)), 'ends_at': at(const Duration(days: 110)), 'amount': 0, 'currency': 'EGP', 'payment_method': 'admin', 'granted_by_admin': true},
    ],
    'enrollments': [],
    'payments': [],
  };
}

/// The detail's routes: the entity payloads (with `can.manage`) and the admin's user detail.
Map<String, FakeHandler> gDetailRoutes(Map<String, FakeHandler> entity, Object? Function(RequestOptions o) entities) => {
      ...gRoutes(),
      ...entity,
      'GET /api/v1/entities/students/*': (o) {
        final r = entities(o);
        if (r is! Map) return r;
        return Map<String, dynamic>.from(r)
          ..['can'] = {'manage': true, 'message': true, 'see_money': true}
          ..['sections'] = ['courses', 'timeline', 'payments', 'subscriptions'];
      },
      'GET /api/v1/admin/users/*': (o) => gStudentDetail(int.parse(o.uri.pathSegments.last)),
    };

/// The required documents near the reference's list (AdmTeachers, required documents).
List<Map<String, dynamic>> gRequiredDocs() => [
      {'id': 1, 'title_ar': 'الهوية الوطنية', 'title_en': 'National ID', 'icon_name': 'badge', 'is_required': true, 'is_active': true, 'uploads': 318, 'accept': ['pdf', 'jpg'], 'max_mb': 5},
      {'id': 2, 'title_ar': 'المؤهل الدراسي', 'title_en': 'University degree', 'icon_name': 'school', 'is_required': true, 'is_active': true, 'uploads': 315},
      {'id': 3, 'title_ar': 'السيرة الذاتية', 'title_en': 'CV', 'icon_name': 'contact_page', 'is_required': true, 'is_active': true, 'uploads': 302},
      {'id': 4, 'title_ar': 'رخصة مزاولة التدريس', 'title_en': 'Teaching license', 'icon_name': 'workspace_premium', 'is_required': true, 'is_active': true, 'uploads': 291},
      {'id': 5, 'title_ar': 'شهادة خبرة', 'title_en': 'Experience certificate', 'icon_name': 'work', 'is_required': false, 'is_active': true, 'uploads': 144},
      {'id': 6, 'title_ar': 'صورة شخصية', 'title_en': 'Personal photo', 'icon_name': 'photo_camera', 'is_required': false, 'is_active': false, 'uploads': 0},
    ];

const kSubjects = ['quran', 'tajweed', 'fiqh', 'nahw'];

/// One waiting teacher profile of the review queue.
Map<String, dynamic> gTeacherProfile(int i) {
  final (name, _) = _teachers[i % _teachers.length];
  return {
    'user_id': 200 + i,
    'name': name,
    'gender': i.isEven ? 'female' : 'male',
    'subjects': [kSubjects[i % 4]],
    'status': 'pending',
    'years_experience': 3 + i,
    'submitted_at': DateTime.now().toUtc().subtract(Duration(days: 5 - i, hours: 3)).toIso8601String(),
    'documents': [for (var k = 0; k < 4; k++) {'id': k, 'doc_type': 'other', 'file_name': 'doc$k.pdf', 'status': 'pending'}],
    'documents_missing': i == 2 ? [{'document_type_id': 4, 'key': 'license', 'title_ar': 'رخصة مزاولة التدريس', 'title_en': 'Teaching license'}] : [],
  };
}

/// A teacher account waiting for approval (D-1121), with its teacher profile.
Map<String, dynamic> gTeacherDetail(int id) => {
      ...gUser(1, 'teacher'),
      'id': id,
      'dob': '1992-02-09',
      'login_times': 6,
      'created_at': DateTime.now().toUtc().subtract(const Duration(days: 5)).toIso8601String(),
      'approval_required': true,
      'approved_at': null,
      'devices': [],
      'subscriptions': [],
      'enrollments': [],
      'payments': [],
      'teacher_profile': {'experience_years': 6, 'teaching_type': 'both', 'payment_type': 'paid'},
    };

/// The teacher pages' routes: the review queue, the specialties, the required documents, a teacher's detail.
Map<String, FakeHandler> gTeacherRoutes() => {
      ...gRoutes(),
      'GET /api/v1/admin/teachers': (o) => {
            'items': [for (var i = 0; i < 5; i++) gTeacherProfile(i)],
            'total': 7,
            'page': 1,
          },
      'GET /api/v1/teachers/specialties': (_) => {'items': []},
      'GET /api/v1/admin/required-documents': (_) => gRequiredDocs(),
      'GET /api/v1/admin/users/*': (o) => gTeacherDetail(int.parse(o.uri.pathSegments.last)),
    };
