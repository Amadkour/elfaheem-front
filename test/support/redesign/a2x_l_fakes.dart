// Group A2x split l (the admin parents directory, reference rows 027 / 028): demo payloads near the reference's
// numbers (generic names, phone numbers of the demo range) on top of FakeApi, for the goldens and the layout checks.
library;

import '../fake_api.dart';
import 'a1_fakes.dart' show a1Routes;

Map<String, dynamic> _row(int id, String name, String phone, List<String> kids, String status, String? login,
        {List<String> methods = const ['advanced'], int pending = 0}) =>
    {
      'id': id,
      'name': name,
      'phone': phone,
      'email': 'parent$id@alfheemacademy.com',
      'username': null,
      'image_url': null,
      'is_active': status != 'inactive',
      'status': status,
      'last_login': login,
      'created_at': '2025-07-28T09:00:00Z',
      'children': [for (var i = 0; i < kids.length; i++) {'id': id * 10 + i, 'name': kids[i]}],
      'children_count': kids.length,
      'link_methods': kids.isEmpty ? const [] : methods,
      'pending_requests': pending,
    };

/// The list's rows (page 1 of the demo directory).
List<Map<String, dynamic>> a2lParentRows() => [
      _row(501, 'عبدالله الحربي', '+201004412237', ['ريم', 'سلطان'], 'active', '2026-12-04T05:00:00Z'),
      _row(502, 'منيرة العنزي', '+201553317720', ['فيصل'], 'active', '2026-12-03T09:00:00Z', methods: ['easy']),
      _row(503, 'ناصر الشمري', '+201061182044', ['عبدالرحمن', 'لين', 'مها'], 'active', '2026-12-01T09:00:00Z',
          methods: ['direct']),
      _row(504, 'هيفاء القحطاني', '+201098824410', ['لمى'], 'never', null, methods: ['easy'], pending: 1),
      _row(505, 'محمد المطيري', '+201007719032', ['سعود'], 'active', '2026-12-04T04:00:00Z', methods: ['external']),
      _row(506, 'أمل الزهراني', '+201041200981', ['جود', 'يزيد'], 'active', '2026-11-27T09:00:00Z'),
      _row(507, 'خالد السبيعي', '+201069981204', ['تركي'], 'inactive', '2026-09-05T09:00:00Z', methods: ['created']),
      _row(508, 'سارة الدوسري', '+201112003344', const [], 'never', null),
    ];

const _stats = {
  'total': 6204,
  'active': 5920,
  'inactive': 0,
  'never_signed_in': 284,
  'linked_students': 9880,
  'linked_parents': 6175,
  'avg_children': 1.6,
  'pending_requests': 3,
};

/// GET /api/v1/admin/parents/{id}: the reference's parent, two children, the link history.
Map<String, dynamic> a2lParentDetail(int id) => id == 508
    ? {
        ..._row(508, 'سارة الدوسري', '+201112003344', const [], 'never', null),
        'country': 'EG',
        'email_verified': true,
        'phone_verified': false,
        'login_times': 0,
        'messages_sent': 0,
        'children': const [],
        'requests': const [],
        'history': const [],
      }
    : {
        ..._row(id, 'عبدالله الحربي', '+201004412237', const ['ريم', 'سلطان'], 'active', '2026-12-04T05:00:00Z'),
        'email': 'a.harbi@alfheemacademy.com',
        'country': 'EG',
        'email_verified': true,
        'phone_verified': true,
        'login_times': 41,
        'messages_sent': 14,
        'messages_by_teacher': [
          {'teacher_id': 31, 'name': 'أ. خالد الغامدي', 'image_url': null, 'sent': 5, 'received': 4, 'total': 9, 'last_at': '2026-12-04T10:00:00Z'},
          {'teacher_id': 32, 'name': 'أ. سارة المالكي', 'image_url': null, 'sent': 3, 'received': 2, 'total': 5, 'last_at': '2026-11-28T10:00:00Z'},
        ],
        'pending_requests': 0,
        'children': [
          {'id': 5010, 'name': 'ريم الحربي', 'image_url': null, 'is_active': true, 'link_id': 1,
            'linked_at': '2026-07-19T09:00:00Z', 'method': 'advanced', 'courses_count': 6,
            'stage_ar': 'الثانوي', 'stage_en': 'Secondary', 'grade_ar': 'الثاني الثانوي', 'grade_en': 'Grade 11'},
          {'id': 5011, 'name': 'سلطان الحربي', 'image_url': null, 'is_active': true, 'link_id': 2,
            'linked_at': '2026-09-02T09:00:00Z', 'method': 'easy', 'courses_count': 2,
            'stage_ar': 'الابتدائي', 'stage_en': 'Primary', 'grade_ar': 'الخامس الابتدائي', 'grade_en': 'Grade 5'},
        ],
        'requests': [
          {'id': 9, 'student_id': 5010, 'student_name': 'ريم الحربي', 'mode': 'advanced', 'status': 'approved',
            'created_at': '2026-07-18T09:00:00Z', 'reviewed_at': '2026-07-19T08:00:00Z', 'decision_note': null},
        ],
        'history': [
          {'kind': 'contact', 'at': '2026-10-11T09:00:00Z', 'field': 'phone', 'change': 'changed'},
          {'kind': 'linked', 'at': '2026-09-02T09:00:00Z', 'student_name': 'سلطان الحربي', 'method': 'easy'},
          {'kind': 'linked', 'at': '2026-07-19T09:00:00Z', 'student_name': 'ريم الحربي', 'method': 'advanced'},
          {'kind': 'approved', 'at': '2026-07-19T08:00:00Z', 'student_name': 'ريم الحربي', 'method': 'advanced'},
          {'kind': 'requested', 'at': '2026-07-18T09:00:00Z', 'student_name': 'ريم الحربي', 'method': 'advanced'},
        ],
      };

/// The parents directory on top of the A1 routes; [empty] = no parent accounts yet.
Map<String, FakeHandler> a2lParentRoutes({bool empty = false}) => {
      ...a1Routes(),
      'GET /api/v1/admin/parents': (_) => {
            'items': empty ? const [] : a2lParentRows(),
            'total': empty ? 0 : 6204,
            'page': 1,
            'size': 20,
            'pages': empty ? 1 : 311,
            'stats': empty
                ? const {'total': 0, 'active': 0, 'inactive': 0, 'never_signed_in': 0, 'linked_students': 0,
                    'linked_parents': 0, 'avg_children': 0, 'pending_requests': 0}
                : _stats,
          },
      for (final id in const [501, 502, 503, 504, 505, 506, 507, 508])
        'GET /api/v1/admin/parents/$id': (_) => a2lParentDetail(id),
    };
