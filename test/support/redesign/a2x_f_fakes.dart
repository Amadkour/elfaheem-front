// Redesign group A2x/f (data center, exports, course trash, support, content): demo data near the reference's numbers
// (D:/platform/redesign-ref/ref/super/097-105, ref/admin/039-052) on top of FakeApi, Alfaheem-neutral.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../fake_api.dart';

String _day(int back) => DateTime.utc(2026, 11, 26).subtract(Duration(days: back)).toIso8601String();

const _people = ['فيصل أحمد', 'ريم حسن', 'سلمى زكي', 'عمر فؤاد', 'لمى سامي', 'نوف عادل'];
const _mails = ['faisal.a@gmail.com', 'reem.h@gmail.com', 'salma.z@outlook.com', 'omar.d@gmail.com', 'lama.q@gmail.com', 'nouf.o@gmail.com'];
const _heights = [40, 52, 48, 60, 58, 44, 38, 62, 70, 66, 72, 68, 54, 50, 74, 80, 78, 84, 70, 64, 82, 88, 90, 86, 76, 70, 92, 96, 94, 100];

/// GET /api/v1/datacenter/users: the reference's students table.
Map<String, dynamic> a2xfUsers() => {
      'key': 'users',
      'total': 15840,
      'page': 1,
      'size': 30,
      'pages': 528,
      'columns': [
        {'key': 'id', 'ar': '#', 'en': '#'},
        {'key': 'name', 'ar': 'الاسم', 'en': 'Name'},
        {'key': 'email', 'ar': 'البريد', 'en': 'E-mail'},
        {'key': 'phone', 'ar': 'الهاتف', 'en': 'Phone'},
        {'key': 'role', 'ar': 'الدور', 'en': 'Role'},
        {'key': 'status', 'ar': 'الحالة', 'en': 'Status'},
        {'key': 'created_at', 'ar': 'تاريخ التسجيل', 'en': 'Joined'},
      ],
      'items': [
        for (var i = 0; i < 6; i++)
          {
            'id': 4100 + i,
            'name': _people[i],
            'email': _mails[i],
            'phone': '+20100${4412230 + i}',
            'role': 'student',
            'status': i == 3 || i == 5 ? 'disabled' : 'active',
            'created_at': '2026-09-${(2 + i * 3).toString().padLeft(2, '0')}T09:00:00',
          },
      ],
      'summary': {
        'delta_pct': 11,
        'field': 'status',
        'by': {'active': 12980, 'disabled': 1900, 'pending': 960},
        'per_day': [
          for (var i = 0; i < 30; i++) {'date': _day(29 - i).substring(0, 10), 'count': _heights[i]},
        ],
      },
    };

Map<String, FakeHandler> a2xfDataRoutes() => {
      'GET /api/v1/datacenter/datasets': (_) => {
            'items': [
              {'key': 'users', 'title_ar': 'المستخدمون', 'title_en': 'Users'},
              {'key': 'parents', 'title_ar': 'أولياء الأمور', 'title_en': 'Parents', 'can_import': true},
              {'key': 'app_complaints', 'title_ar': 'شكاوى التطبيق', 'title_en': 'App complaints'},
              {'key': 'requests', 'title_ar': 'الطلبات', 'title_en': 'Requests'},
              {'key': 'questionnaires', 'title_ar': 'الاستبيانات', 'title_en': 'Questionnaires'},
              {'key': 'ads', 'title_ar': 'الإعلانات', 'title_en': 'Ads'},
            ]
          },
      'GET /api/v1/datacenter/users': (_) => a2xfUsers(),
      'GET /api/v1/datacenter/users/template': (_) => {
            'config': {'title': 'تقرير الطلاب، نوفمبر', 'footer': 'سري', 'columns': ['name', 'email', 'role', 'status', 'created_at']},
            'columns': [
              for (final c in (a2xfUsers()['columns'] as List)) c,
            ],
          },
      'POST /api/v1/datacenter/users/template/preview': (_) => {'image_base64': null},
      'GET /api/v1/exports/log': (o) => o.queryParameters['size'] == 1 || o.queryParameters['size'] == '1'
          ? {'total': 42, 'page': 1, 'size': 1, 'pages': 42, 'items': []}
          : {
              'total': 42,
              'page': 1,
              'size': 50,
              'pages': 1,
              'items': [
                for (final (i, (who, key, fmt, rows, ch)) in const [
                  ('سلمان فؤاد', 'admin.users', 'xlsx', 15840, 'interactive'),
                  ('بندر حسن', 'admin.ledger', 'pdf', 212, 'interactive'),
                  (null, 'attendance.weekly', 'xlsx', 4210, 'schedule'),
                  ('هند سالم', 'admin.withdrawals', 'xlsx', 38, 'link'),
                  ('نورة سالم', 'admin.complaints', 'docx', 46, 'interactive'),
                ].indexed)
                  {
                    'id': 900 - i,
                    'user': who == null ? null : {'id': 10 + i, 'name': who},
                    'channel': ch,
                    'page_key': key,
                    'format': fmt,
                    'rows': rows,
                    'columns': ['name', 'email', 'status'],
                    'created_at': DateTime.now().toUtc().subtract(Duration(hours: 1 + i * 9)).toIso8601String(),
                  },
              ],
            },
      'GET /api/v1/exports/schedules': (_) => {
            'items': [
              {
                'id': 1, 'name': 'الحضور الأسبوعي', 'dataset': 'attendance', 'format': 'xlsx', 'cadence': 'weekly', 'hour': 6,
                'minute': 0, 'weekday': 6, 'timezone': 'Africa/Cairo', 'delivery': 'email',
                'recipients': ['a@alfheemacademy.com', 'b@alfheemacademy.com', 'c@alfheemacademy.com'], 'status': 'active',
                'next_run_at': '2026-11-29T04:00:00Z',
              },
              {
                'id': 2, 'name': 'الدفتر الشهري', 'dataset': 'ledger', 'format': 'pdf', 'cadence': 'monthly', 'hour': 8,
                'minute': 0, 'monthday': 1, 'timezone': 'Africa/Cairo', 'delivery': 'list', 'status': 'active',
                'next_run_at': '2026-12-01T06:00:00Z',
              },
              {
                'id': 3, 'name': 'الشكاوى المفتوحة', 'dataset': 'complaints', 'format': 'docx', 'cadence': 'daily', 'hour': 21,
                'minute': 0, 'timezone': 'Africa/Cairo', 'delivery': 'email', 'recipients': ['ops@alfheemacademy.com'],
                'status': 'paused', 'pause_reason': 'file_too_large', 'fail_count': 3,
              },
            ]
          },
      'GET /api/v1/exports/links': (_) => {
            'items': [
              {
                'id': 1, 'file_name': 'تقرير الدفتر، نوفمبر.pdf', 'audience': 'me', 'download_count': 4,
                'expires_at': DateTime.now().toUtc().add(const Duration(days: 6)).toIso8601String(),
                'created_at': '2026-11-20T09:00:00Z',
              },
              {
                'id': 2, 'file_name': 'طلبات السحب.xlsx', 'audience': 'me', 'download_count': 2,
                'expires_at': '2026-11-20T09:00:00Z', 'created_at': '2026-11-13T09:00:00Z',
              },
              {
                'id': 3, 'file_name': 'الحضور، أكتوبر.xlsx', 'audience': 'me', 'download_count': 0,
                'expires_at': '2026-12-20T09:00:00Z', 'revoked_at': '2026-11-02T09:00:00Z', 'created_at': '2026-11-01T09:00:00Z',
              },
            ]
          },
      'GET /api/v1/exports/datasets': (_) => {'items': []},
      'GET /api/v1/exports/runs': (_) => {'items': [], 'total': 0, 'page': 1, 'pages': 1},
    };

Map<String, dynamic> _trashItem(int id, String ar, String teacher, String by, int daysAgo, int students, int paid) => {
      'course_id': id,
      'name_ar': ar,
      'name_en': '',
      'teacher': {'id': id + 1, 'name': teacher, 'role': 'teacher'},
      'deleted_by': {'id': 2, 'name': by, 'role': 'admin'},
      'deleted_at': DateTime.now().toUtc().subtract(Duration(days: daysAgo)).toIso8601String(),
      'via': 'admin',
      'was_published': true,
      'students': students,
      'paid_students': paid,
      'sessions': 38,
      'payments': paid,
      'purge_at': DateTime.now().toUtc().add(Duration(days: 30 - daysAgo, hours: 1)).toIso8601String(),
      'can_skip_students': true,
      'expired_students': students > 40 ? 3 : 0,
    };

Map<String, FakeHandler> a2xfTrashRoutes() => {
      'GET /api/v1/admin/course-trash': (o) => o.queryParameters['state'] == 'purged'
          ? {
              'total': 2,
              'page': 1,
              'size': 20,
              'items': [
                {
                  'course_id': 77, 'name_ar': 'الأحياء ١ ث (تجريبية)', 'state': 'purged',
                  'purged_at': '2026-11-01T10:00:00Z', 'purged_by': {'id': 1, 'name': 'سلمان فؤاد'},
                  'deleted_at': '2026-10-02T10:00:00Z', 'purge_summary': {'mode': 'purged', 'rows_removed': 640, 'files': 214},
                },
                {
                  'course_id': 61, 'name_ar': 'دورة اختبار المنصة', 'state': 'erased',
                  'purged_at': '2026-10-20T10:00:00Z', 'purged_by': {'id': 3, 'name': 'عبدالرحمن علي'},
                  'deleted_at': '2026-09-22T10:00:00Z', 'purge_summary': {'mode': 'erased', 'rows_removed': 20, 'files': 12},
                },
              ],
            }
          : {
              'total': 3,
              'retention_days': 30,
              'purged_this_year': 14,
              'page': 1,
              'size': 20,
              'items': [
                _trashItem(41, 'الكيمياء العضوية ٣ ث', 'أ. ريم مالك', 'هند سالم', 4, 42, 42),
                _trashItem(42, 'مهارات الكتابة الإبداعية', 'أ. هيا سمير', 'فهد منصور', 9, 0, 0),
                _trashItem(43, 'تأسيس الرياضيات (نسخة قديمة)', 'أ. نورة منصور', 'أ. نورة منصور', 22, 8, 8),
              ],
            },
      'GET /api/v1/admin/course-trash/41': (_) => {
            ..._trashItem(41, 'الكيمياء العضوية ٣ ث', 'أ. ريم مالك', 'هند سالم', 4, 42, 42),
            'history': [],
            'purge_plan': {
              'mode': 'purged',
              'removed': {'sessions': 38, 'materials': 124, 'exams': 6},
              'kept': {'payments': 42},
              'detached': {},
            },
          },
    };

/// The parents import's answer (admin 051).
Map<String, dynamic> a2xfImportResult() => {
      'created': 42,
      'linked': 68,
      'errors': [
        {'row': 14, 'error': 'رقم الجوال ناقص'},
        {'row': 22, 'error': 'رقم الجوال مكرر'},
        {'row': 37, 'error': 'رقم الجوال مكرر'},
      ],
      'credentials': [
        for (final (n, p) in const [('ناصر شريف', 'Qm7-4hRt'), ('أمل زكي', 'Zx2-9pLk'), ('خالد سمير', 'Wd5-1sNe'), ('سارة عادل', 'Hy8-3vBc')])
          {'name': n, 'email': 'p${p.substring(0, 2).toLowerCase()}@mail.com', 'password': p},
      ],
    };

/// A still copy of the kit's drawer (drawer: true, flush to the end edge) or dialog panel over a scrimmed page, for
/// the review renders: the real ones are routes, outside the golden's frame.
Widget a2xfOverlay(Widget page, {required String title, required Widget body, List<Widget> actions = const [], bool drawer = true, double width = 520, IconData? icon, String? subtitle}) =>
    Builder(builder: (context) {
      final c = context.colors;
      final wide = MediaQuery.sizeOf(context).width >= 600;
      final panel = Material(
        color: c.cardBg,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(AppRadius.sheet),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: drawer ? MainAxisSize.max : MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.sm),
            child: Row(children: [
              if (icon != null) ...[
                Container(
                  width: AppTouch.min - AppSpace.xs,
                  height: AppTouch.min - AppSpace.xs,
                  decoration: BoxDecoration(color: c.primaryTint, borderRadius: AppRadius.controlAll),
                  child: Icon(icon, color: c.primary),
                ),
                AppSpace.gapSm,
              ],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title, style: AppType.headline(context)),
                  if (subtitle != null) Text(subtitle, style: AppType.meta(context)),
                ]),
              ),
              Icon(Icons.close_rounded, color: c.textMedium),
            ]),
          ),
          Divider(height: 1, color: c.divider),
          if (drawer)
            Expanded(child: SingleChildScrollView(padding: const EdgeInsets.all(AppSpace.lg), child: body))
          else
            Flexible(child: SingleChildScrollView(padding: const EdgeInsets.all(AppSpace.lg), child: body)),
          if (actions.isNotEmpty) ...[
            Divider(height: 1, color: c.divider),
            Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, alignment: WrapAlignment.end, children: actions),
            ),
          ],
        ]),
      );
      return Stack(children: [
        page,
        Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: .45))),
        if (drawer && wide)
          PositionedDirectional(top: 0, bottom: 0, end: 0, width: width, child: panel)
        else if (drawer)
          Positioned(left: 0, right: 0, bottom: 0, top: 80, child: panel)
        else
          Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520, maxHeight: 760), child: panel),
            ),
          ),
      ]);
    });

/// A confirm sheet over a scrimmed page: at the bottom on a phone, centred on a wide window.
Widget a2xfSheet(Widget page, Widget sheet) => Builder(builder: (context) {
      final wide = MediaQuery.sizeOf(context).width >= 600;
      return Stack(children: [
        page,
        Positioned.fill(child: ColoredBox(color: appScrimColor(context))),
        Align(
          alignment: wide ? Alignment.center : Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: wide ? AppConfirmDialog.maxWidth + AppSpace.xxl : double.infinity),
            child: Material(
              color: context.colors.cardBg,
              borderRadius: wide ? BorderRadius.circular(AppRadius.sheet) : const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
              child: SingleChildScrollView(child: sheet),
            ),
          ),
        ),
      ]);
    });

/// The admin's support tickets (AdmSupport tickets): open, in progress, waiting, resolved, with one urgent.
Map<String, FakeHandler> a2xfSupportRoutes() {
  Map<String, dynamic> c(int id, String user, String title, String cat, String status, String pri, String at, {int replies = 0}) => {
        'id': id,
        'user_id': 100 + id,
        'user_name': user,
        'title': title,
        'description': title,
        'category': cat,
        'status': status,
        'priority': pri,
        'created_at': at,
        'updated_at': at,
        'is_read_by_user': true,
        'replies_count': replies,
      };
  final items = [
    c(1204, 'سارة المطيري', 'الدفع ما اكتمل والمبلغ انخصم', 'payment', 'open', 'urgent', '2026-12-03T09:10:00'),
    c(1203, 'خالد العتيبي', 'الصوت يقطع في القاعة المباشرة', 'technical', 'in_progress', 'high', '2026-12-03T08:00:00', replies: 2),
    c(1201, 'منى الحربي', 'ابني ما يقدر يدخل على الدورة', 'account', 'open', 'medium', '2026-12-02T18:30:00'),
    c(1198, 'يوسف الشهري', 'طلب تعديل درجة الاختبار', 'exam', 'waiting', 'medium', '2026-12-02T11:00:00', replies: 1),
    c(1190, 'ريم القحطاني', 'الشهادة فيها خطأ في الاسم', 'other', 'resolved', 'low', '2026-11-30T14:00:00', replies: 3),
    c(1185, 'عبدالله الدوسري', 'استرجاع مبلغ اشتراك', 'payment', 'closed', 'medium', '2026-11-28T10:00:00', replies: 4),
  ];
  return {
    'GET /api/v1/complaints': (_) => {'items': items, 'total': items.length},
    'GET /api/v1/org/public/me/complaints': (_) => {'items': const [], 'total': 0},
    'GET /api/v1/org/public/me/complaints/to-resolve': (_) => {'items': const [], 'total': 0},
  };
}

/// The admin activity log (AdmSupport audit): approvals, edits, an export, a suspension, a refused call.
Map<String, FakeHandler> a2xfAuditRoutes() {
  Map<String, dynamic> r(int id, String action, String who, String method, int code, String at, String? type, int? tid,
          {String summary = '', Map<String, dynamic> changes = const {}}) =>
      {
        'id': id,
        'at': at,
        'actor': {'id': 3, 'name': who, 'role': 'admin'},
        'method': method,
        'path': '/api/v1/admin/$action',
        'action': action,
        'target': type == null ? null : {'type': type, 'id': tid},
        'status_code': code,
        'ok': code < 400,
        'ip': '185.24.0.12',
        'user_agent': 'Windows · Chrome',
        'summary': summary,
        'changes': changes,
      };
  final items = [
    r(901, 'publish_queue.approve', 'سلمان فؤاد', 'POST', 200, '2026-12-03T09:50:00', 'course', 41,
        summary: 'وافق على نشر الدورة', changes: {'status': 'pending → published'}),
    r(900, 'courses.update', 'سلمان فؤاد', 'PUT', 200, '2026-12-03T09:00:00', 'course', 37, changes: {'price': '620 → 690'}),
    r(899, 'exports.run', 'نورة سالم', 'POST', 200, '2026-12-03T08:00:00', 'export', 12),
    r(898, 'users.suspend', 'سلمان فؤاد', 'PUT', 200, '2026-12-02T15:00:00', 'user', 512),
    r(897, 'roles.update', 'نورة سالم', 'PUT', 403, '2026-12-02T11:00:00', 'role', 4),
    r(896, 'categories.delete', 'سلمان فؤاد', 'DELETE', 200, '2026-12-01T10:00:00', 'category', 9),
  ];
  return {
    'GET /api/v1/admin/audit-log': (o) {
      final q = o.queryParameters;
      if ('${q['size']}' == '1') return {'items': const [], 'total': q['ok'] == false || q['ok'] == 'false' ? 7 : 1284, 'has_more': false};
      return {'items': items, 'total': 1284, 'page': 1, 'size': 50, 'has_more': true};
    },
    'GET /api/v1/admin/audit-log/facets': (_) => {
          'actors': [
            {'id': 3, 'name': 'سلمان فؤاد', 'count': 840},
            {'id': 4, 'name': 'نورة سالم', 'count': 444},
          ],
          'actions': [
            for (final a in ['publish_queue.approve', 'courses.update', 'exports.run', 'users.suspend', 'roles.update']) {'action': a, 'count': 10},
          ],
        },
  };
}
