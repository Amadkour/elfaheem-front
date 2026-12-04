// Redesign group A2x-h (admin courses, people, approvals): demo data near the reference's numbers on top of FakeApi
// and the A1 routes (a1_fakes.dart), NextBrain-neutral (EGP, generic names).
import '../fake_api.dart';
import 'a1_fakes.dart';

const _courseNames = [
  ('الرياضيات: الدوال الأسية', 'Maths: exponential functions', 'الرياضيات', 'Maths'),
  ('الفيزياء: قوانين نيوتن', 'Physics: Newton\'s laws', 'الفيزياء', 'Physics'),
  ('الكيمياء العضوية', 'Organic chemistry', 'الكيمياء', 'Chemistry'),
  ('الأحياء: الخلية والوراثة', 'Biology: cells and genetics', 'الأحياء', 'Biology'),
  ('مراجعة شاملة للثانوية', 'Full secondary review', 'مراجعات', 'Reviews'),
  ('اللغة الإنجليزية: القواعد', 'English: grammar', 'اللغة الإنجليزية', 'English'),
];
const _courseTeachers = ['أ. نورة القحطاني', 'أ. فهد العتيبي', 'أ. ريم السبيعي', 'أ. ماجد الشهري', 'أ. نورة القحطاني', 'أ. خالد العتيبي'];

/// One row of GET /api/v1/admin/courses (the fields of the server's _course_rows).
Map<String, dynamic> a2hCourse(int i) {
  final (ar, en, cat, catEn) = _courseNames[i % _courseNames.length];
  final students = const [312, 228, 214, 0, 540, 96][i % 6];
  return {
    'id': 41 + i,
    'name': en,
    'name_ar': ar,
    'name_en': en,
    'description': 'شرح كامل مع تمارين الكتاب واختبار بعد كل وحدة.',
    'fees': const [750.0, 600.0, 690.0, 540.0, 890.0, 450.0][i % 6],
    'final_price': const [750.0, 600.0, 690.0, 540.0, 890.0, 450.0][i % 6],
    'list_price': const [750.0, 600.0, 690.0, 540.0, 890.0, 450.0][i % 6],
    'price_monthly': 99.0,
    'price_six_months': 450.0,
    'currency': 'EGP',
    'type': const ['both', 'live', 'recorded', 'both', 'live', 'recorded'][i % 6],
    'status': i == 4 ? 'completed' : 'in_progress',
    'is_published': i != 3,
    'is_private': i == 0,
    'access_code': i == 0 ? '481296' : null,
    'archived': false,
    'image_url': null,
    'category_id': 1 + i % 3,
    'category': {'id': 1 + i % 3, 'name_ar': cat, 'name_en': catEn},
    'teacher_id': 7 + i,
    'teacher_name': _courseTeachers[i % _courseTeachers.length],
    'teacher': {'id': 7 + i, 'name': _courseTeachers[i % _courseTeachers.length]},
    'students_count': students,
    'paid_count': students,
    'income': students * 600.0,
    'pending_payments': i == 2 ? 2 : 0,
    'completion_rate': const [62.0, 54.0, 48.0, 0.0, 71.0, 33.0][i % 6],
    'rating_avg': i == 3 ? null : const [4.9, 4.7, 4.8, 0, 4.8, 4.6][i % 6],
    'rating_count': const [188, 96, 71, 0, 302, 40][i % 6],
    'discount_active': false,
    'discount_percentage': 0,
    'created_at': '2026-0${1 + i % 9}-1${i % 9}T10:00:00Z',
  };
}

/// The admin courses, people and approvals routes on top of the A1 ones.
Map<String, FakeHandler> a2hRoutes() => {
      ...a1Routes(),
      'GET /api/v1/admin/courses': (o) => {
            'items': [for (var i = 0; i < 6; i++) a2hCourse(i)],
            'total': switch ((o.uri.queryParameters['published'], o.uri.queryParameters['status'])) {
              ('true', _) => 980,
              ('false', _) => 260,
              (_, 'completed') => 74,
              _ => 1240,
            },
            'page': 1,
            'size': 20,
            'pages': 62,
            'totals': {
              'income': 486200.0,
              'income_by_currency': {'EGP': 486200.0},
            },
          },
      'GET /api/v1/admin/courses/41': (_) => a2hCourse(0),
      'GET /api/v1/admin/publish-queue': (_) => {
            'items': [
              {
                'course_id': 44,
                'name_ar': 'الأحياء: الخلية والوراثة',
                'name_en': 'Biology: cells and genetics',
                'teacher': {'id': 10, 'name': 'أ. ماجد الشهري'},
                'review_status': 'pending_review',
                'submitted_at': '2026-12-02T09:00:00Z',
              },
              {
                'course_id': 47,
                'name_ar': 'اللغة الإنجليزية: القواعد',
                'name_en': 'English: grammar',
                'teacher': {'id': 12, 'name': 'أ. خالد العتيبي'},
                'review_status': 'pending_review',
                'submitted_at': '2026-11-29T15:00:00Z',
              },
            ],
            'total': 2,
            'has_more': false,
            'require_review': true,
          },
    };
