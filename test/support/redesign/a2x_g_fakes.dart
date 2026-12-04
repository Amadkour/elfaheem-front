// Redesign split v7/sup2-g (admin students and teachers): demo data near the reference's numbers (AdmStudents,
// AdmTeachers) on top of FakeApi and the A1 fakes. NextBrain-neutral: EGP, generic names.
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
