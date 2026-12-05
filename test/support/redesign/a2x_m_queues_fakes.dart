// Group A2x split m (v8 queues, D-2010): demo payloads for the course publish queue (reference row 038) and the
// admins' certificate queue (row 037) on top of the A1 routes, near the reference's numbers (generic names).
library;

import '../fake_api.dart';
import 'a1_fakes.dart' show a1Routes;

Map<String, dynamic> _course(int id, String name, String teacher, String at, {bool full = true}) => {
      'course_id': id,
      'name_ar': name,
      'name_en': name,
      'image_url': null,
      'fees': 540,
      'currency': 'EGP',
      'teacher': {'id': 30 + id, 'name': teacher},
      'review_status': 'pending_review',
      'review_reason': null,
      'submitted_at': at,
      'decided_at': null,
      'decided_by': null,
      'is_published': false,
      'description_ar': full
          ? 'دورة كاملة لمنهج الأحياء للثاني الثانوي: تركيب الخلية، الانقسام، والوراثة المندلية، مع حصص مباشرة لحل المسائل.'
          : 'مراجعة سريعة.',
      'description_en': null,
      'level': full ? 'intermediate' : null,
      'type': 'both',
      'delivery_mode': 'online',
      'prices': {'monthly': 79, 'six_months': 360, 'yearly': 540},
      'has_intro_video': false,
      'lessons': {
        'total': 12,
        'live': 4,
        'recorded': 8,
        'items': [
          {'id': 1, 'name': 'تركيب الخلية', 'type': 'pre-recorded', 'duration_minutes': 24, 'scheduled_at': null},
          {'id': 2, 'name': 'العضيات ووظائفها', 'type': 'pre-recorded', 'duration_minutes': 31, 'scheduled_at': null},
          {'id': 3, 'name': 'حصة مباشرة: أسئلة الخلية', 'type': 'live', 'duration_minutes': 60, 'scheduled_at': '2026-12-06T18:00:00Z'},
          {'id': 4, 'name': 'الانقسام المتساوي', 'type': 'pre-recorded', 'duration_minutes': 28, 'scheduled_at': null},
          {'id': 5, 'name': 'اختبار الوحدة الأولى', 'type': 'pre-recorded', 'duration_minutes': 15, 'scheduled_at': null},
        ],
      },
    };

const _pqStats = {'pending': 2, 'approved_month': 11, 'rejected': 3, 'avg_review_hours': 26.0};

/// GET /api/v1/admin/publish-queue (+ settings): two waiting courses, review on; [empty] = nothing waiting.
Map<String, FakeHandler> a2mPublishRoutes({bool empty = false, bool on = true}) => {
      ...a1Routes(),
      'GET /api/v1/admin/publish-queue/settings': (_) => {'require_review': on, 'pending': empty ? 0 : 2},
      'GET /api/v1/admin/publish-queue': (o) => switch (o.queryParameters['status']) {
            'approved' || 'rejected' => {'items': const [], 'total': 0, 'page': 1, 'size': 100, 'has_more': false, 'require_review': on, 'stats': _pqStats},
            _ => {
                'items': empty
                    ? const []
                    : [
                        _course(1, 'الأحياء: الخلية والوراثة', 'أ. ماجد الشهري', '2026-12-02T08:00:00Z'),
                        _course(2, 'الكيمياء العضوية', 'أ. سارة المالكي', '2026-12-03T09:00:00Z', full: false),
                      ],
                'total': empty ? 0 : 2,
                'page': 1,
                'size': 100,
                'has_more': false,
                'require_review': on,
                'stats': empty ? {..._pqStats, 'pending': 0} : _pqStats,
              },
          },
    };

Map<String, dynamic> _cert(int id, String student, String course, String teacher, String at, int days,
        {bool late = false, String? reminded, double? grade}) =>
    {
      'request_id': id,
      'certificate_id': 10 + id,
      'certificate_title': 'شهادة إتمام',
      'course': {'id': 40 + id, 'name_ar': course, 'name_en': course},
      'teacher': {'id': 30 + id, 'name': teacher},
      'student': {'id': 100 + id, 'name': student, 'image_url': null},
      'progress': 100.0,
      'progress_at_request': 100.0,
      'note': null,
      'status': 'pending',
      'rejection_reason': null,
      'requested_at': at,
      'reviewed_at': null,
      'teacher_reminded_at': reminded,
      'can_remind': reminded == null,
      'waiting_days': days,
      'late': late,
      'final_grade': grade,
    };

/// GET /api/v1/admin/certificates/queue: one late request, two waiting on the teacher; [empty] = nothing waiting.
Map<String, FakeHandler> a2mCertRoutes({bool empty = false}) => {
      ...a1Routes(),
      'GET /api/v1/admin/certificates/queue': (o) => {
            'items': empty || o.queryParameters['status'] != 'pending'
                ? const []
                : [
                    _cert(1, 'نوف العتيبي', 'Python للمبتدئين', 'أ. خالد الغامدي', '2026-11-30T08:00:00Z', 4, late: true, grade: 94),
                    _cert(2, 'جود الزهراني', 'الإنجليزي من الصفر', 'أ. سارة المالكي', '2026-12-03T08:00:00Z', 1,
                        reminded: '2026-12-04T06:00:00Z', grade: 88.4),
                  ],
            'total': empty ? 0 : 2,
            'page': 1,
            'size': 100,
            'has_more': false,
            'stats': {
              'pending': empty ? 0 : 2,
              'late': empty ? 0 : 1,
              'waiting_teacher': empty ? 0 : 1,
              'issued_month': 412,
              'avg_issue_days': 2.0,
              'late_days': 3,
            },
          },
    };
