// The demo payloads of the finance goldens (SupFinance, SupPricing, SupAdmins): splits a, i and k together, plus the
// optional fields of need_finance.md, so every state of the three reference files can be rendered over one FakeApi.
library;

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_time.dart';

import '../fake_api.dart';
import 'a2x_a_fakes.dart';
import 'a2x_i_fakes.dart';
import 'a2x_k_fakes.dart';

/// The day the demo data is read on.
final finNow = DateTime.utc(2026, 11, 24, 10);

Map<String, dynamic> _withdrawal(int i) {
  const who = ['أ. نورة القحطاني', 'أ. ماجد الشهري', 'أ. سارة الغامدي', 'أ. خالد المطيري', 'أ. هيا السبيعي', 'أ. عبدالله الزهراني'];
  const day = [20, 21, 22, 18, 23, 17];
  return {
    ...a2xWithdrawal(i % 5),
    'id': 10294 + i,
    'teacher_name': who[i],
    'amount': const [4200.0, 6800.0, 5400.0, 3100.0, 2500.0, 1800.0][i],
    'balance_after': const [3000.0, 1200.0, 900.0, 0.0, 400.0, 0.0][i],
    'status': const ['pending', 'pending', 'pending', 'approved', 'approved', 'paid'][i],
    'payout_method': const ['moyasar', 'bank_account', 'instapay', 'paymob', 'moyasar', 'bank_account'][i],
    'payout_automatic': const [true, false, false, true, true, false][i],
    'payout_provider': const [null, null, null, 'paymob', 'moyasar', null][i],
    'payout_state': const ['none', 'none', 'none', 'unknown', 'processing', 'none'][i],
    'bank_snapshot': {'method': 'bank_account', 'bank_name': 'البنك الأهلي', 'account_name': who[i], 'iban': 'EG380019000500000000263184821'},
    'requested_at': '2026-11-${day[i]}T09:30:00',
  };
}

Map<String, dynamic> _payment(int i, String status, String who, String course, double amount, String method) => {
      ...a2xPayment(i % 4, pending: false),
      'id': const [48211, 48207, 48199, 48190, 48188][i],
      'amount': amount,
      'refundable_amount': status == 'completed' ? amount : 0,
      'status': status,
      'method': method,
      'student': {'id': 30 + i, 'name': who},
      'course': {'id': 41 + i, 'name_ar': course, 'name_en': course},
    };

/// [route] of [base] with each row of its `items` (and the answer itself) extended.
FakeHandler _more(Map<String, FakeHandler> base, String route, Map<String, dynamic> Function(int i, Map<String, dynamic> row) row, [Map<String, dynamic> extra = const {}]) => (o) {
      final m = Map<String, dynamic>.from(base[route]!(o) as Map);
      final items = [for (final x in m['items'] as List) Map<String, dynamic>.from(x as Map)];
      return {...m, 'items': [for (var i = 0; i < items.length; i++) {...items[i], ...row(i, items[i])}], ...extra};
    };

Map<String, dynamic> _champ(int id, String name, int points, String age, {List<String> flags = const []}) => {
      'id': id,
      'rank': 1,
      'name': name,
      'points': points,
      'games': 12,
      'flags': flags,
      'reward_status': 'pending',
      'period': {'id': 60 + id, 'period_kind': 'weekly', 'scope_kind': 'age', 'scope_key': age, 'period_start': '2026-11-16T22:00:00', 'period_end': '2026-11-23T22:00:00'},
    };

Map<String, dynamic> _referral(int id, String a, String b, String? reason) => {
      'id': id,
      'referrer': {'id': id, 'name': a},
      'referee': {'id': id + 10, 'name': b},
      'status': 'review',
      'reason': reason,
      'created_at': '2026-11-21T09:00:00',
      'referee_profile_complete': true,
    };

Map<String, FakeHandler> finRoutes() => {
      ...a2kStoreRoutes(),
      ...a2xRoutes(),
      ...a2kPayoutRoutes(),
      ...a2iRoutes(),
      ...finAdminRoutes(),
      'GET /api/v1/admin/finance/ledger-report': (_) => {
            ...a2xLedger(),
            'previous_totals': {'EGP': {'collected': 434100.0, 'platform': 61900.0, 'teacher_net': 301000.0, 'teacher_balance': 70000.0}},
            'pending_refunds_count': 3,
            'pending_refunds': [
              {'id': 31, 'payment_id': 20841, 'amount': 49.0, 'currency': 'EGP', 'status': 'pending', 'student_name': 'ريم الحربي'},
              {'id': 32, 'payment_id': 20856, 'amount': 120.0, 'currency': 'EGP', 'status': 'pending', 'student_name': 'فيصل العنزي'},
              {'id': 33, 'payment_id': 20902, 'amount': 540.0, 'currency': 'EGP', 'status': 'pending', 'student_name': 'مها الزهراني'},
            ],
          },
      'GET /api/v1/admin/store/orders': _more(a2kStoreRoutes(), 'GET /api/v1/admin/store/orders', (i, r) => {'payment_id': 900 + i, 'refundable_amount': r['method'] == 'points' ? 0 : r['total']}, {
        'summary': {'orders_30d': 1240, 'sales': {'EGP': 38900.0}, 'points_spent': 41200, 'needs_refund': 2},
      }),
      'GET /api/v1/admin/store/items': _more(a2kStoreRoutes(), 'GET /api/v1/admin/store/items', (i, r) => {
            'owner_name': const ['أ. ماجد الشهري', 'أ. خالد المطيري', 'أ. سارة الغامدي'][i % 3],
            'grade_name': const ['الثاني الثانوي', 'الثالث الثانوي', 'المرحلة الإعدادية'][i % 3],
            'preview_url': 'https://alfheemacademy.com/preview/$i',
          }),
      'GET /api/v1/admin/fees': (_) {
        final m = Map<String, dynamic>.from(a2iFees());
        Map<String, dynamic> edit(Object? x, String? at) => {...Map<String, dynamic>.from(x as Map), 'updated_at': at, 'updated_by_name': at == null ? null : 'هند العتيبي'};
        return {
          ...m,
          'currency': 'EGP',
          'items': [for (final x in m['items'] as List) edit(x, (x as Map)['is_default'] == true ? null : '2026-11-02T09:00:00')],
        };
      },
      'GET /api/v1/admin/payment-methods': _more(a2iRoutes(), 'GET /api/v1/admin/payment-methods', (i, r) => {if (r['method'] == 'google_pay') 'supported': false}),
      'GET /api/v1/admin/subscription-plans': (o) => {
            ...(a2iRoutes()['GET /api/v1/admin/subscription-plans']!(o) as Map).cast<String, dynamic>(),
            'can_create': true,
            'students_without_subscription': 12400,
          },
      'GET /api/v1/admin/subscriptions': (o) => {
            'items': <Object>[],
            'total': o.queryParameters['granted_by_admin'] != null ? 18 : const {'active': 2840, 'pending': 32, 'expired': 410}[o.queryParameters['status']] ?? 32,
            'page': 1,
            'size': 20,
            'pages': 1,
          },
      'GET /api/v1/admin/rewards/rules': _more(a2iRewardsRoutes(), 'GET /api/v1/admin/rewards/rules', (i, r) => {
            if (i == 0) ...{'scope_kind': 'age', 'max_discount': 60, 'min_order': 100},
            if (i == 1) ...{'reward_kind': 'coupon_fixed', 'applies_to': 'package'},
            if (i == 3) ...{'applies_to': 'store', 'window': 'month'},
          }, {'budget': {'spent': 2140.0, 'limit': 5000.0, 'currency': 'EGP'}}),
      'GET /api/v1/admin/rewards/coupons': (o) {
        final m = _more(a2iRewardsRoutes(), 'GET /api/v1/admin/rewards/coupons', (i, r) => {
              if (i == 0) 'max_discount': 60,
              if (i == 1) ...{'applies_to': 'package', 'source': 'referrals'},
              if (i == 2) 'source': 'manual',
            });
        return m(o);
      },
      'GET /api/v1/admin/rewards/champions': (_) => {
            'items': [
              _champ(1, 'سلمى الزهراني', 2480, '9-12'),
              _champ(2, 'عمر الدوسري', 3120, '13-15', flags: ['grade_mismatch']),
              _champ(3, 'ريم الحربي', 4050, '16-18'),
            ],
            'total': 3,
          },
      'GET /api/v1/admin/rewards/referrals': (_) => {
            'items': [
              _referral(1, 'فيصل العنزي', 'خالد العنزي', 'device_seen'),
              _referral(2, 'نوف العتيبي', 'سارة القرني', null),
              _referral(3, 'يوسف الشمري', 'يوسف ش.', 'self'),
            ],
            'total': 3,
          },
      'GET /api/v1/admin/points/settings': (_) => {
            'live_meeting_free_minutes': 10,
            'live_meeting_price_points': 300,
            'live_meeting_plan_days': 30,
            'points_price': 0.10,
            'points_currency': 'EGP',
            'points_topup_min': 100,
            'live_meeting_free_minutes_daily': 30,
            'points_card_enabled': true,
          },
      'GET /api/v1/admin/withdrawals': (o) {
        final st = o.uri.queryParameters['status'];
        final rows = [for (var i = 0; i < 6; i++) _withdrawal(i)];
        return {
          'items': st == 'pending' ? rows : rows.where((r) => st == null || r['status'] == st).toList(),
          'total': 7,
          'counts': {'pending': 7, 'approved': 2, 'paid': 12, 'rejected': 1, 'failed': 1, 'unknown': 1},
          'paid_month': {'EGP': 184000.0},
        };
      },
      'GET /api/v1/admin/finance/payments': (o) {
        final pending = (o.uri.queryParameters['status'] ?? '') == 'pending';
        if (pending) {
          const at = ['2026-11-24T08:00:00', '2026-11-24T05:00:00', '2026-11-23T08:00:00'];
          return {
            'items': [
              for (var i = 0; i < 3; i++)
                {
                  ...a2xPayment(i),
                  'created_at': at[i],
                  'fees': {'platform_fee': const [24.0, 112.0, 24.0][i], 'vat_on_platform': const [3.6, 16.8, 3.6][i], 'gateway_fee': const [8.4, 39.2, 8.4][i]},
                },
            ],
            'total': 12,
            'page': 1,
            'pages': 1,
          };
        }
        return {
          'items': [
            _payment(0, 'completed', 'فيصل العنزي', 'الرياضيات ٢ ث', 240, 'mada'),
            _payment(1, 'completed', 'لمى القحطاني', 'القدرات الكمي', 1120, 'apple_pay'),
            _payment(2, 'refunded', 'عمر الدوسري', 'الفيزياء', 240, 'visa'),
            _payment(3, 'failed', 'مها الزهراني', 'الإنجليزي من الصفر', 240, 'instapay'),
            _payment(4, 'completed', 'نوف العتيبي', 'الكيمياء', 320, 'bank_transfer'),
          ],
          'total': 6214,
          'page': 1,
          'pages': 1,
        };
      },
      'GET /api/v1/admin/payouts/settings': (_) => {
            'payouts_enabled_for_all': true,
            'payout_auto_enabled': true,
            'payout_min_amount': 200,
            'payout_max_amount': 20000,
            'default_min_amount': 100,
            'payout_allowed_methods': ['bank_account', 'instapay', 'moyasar'],
            'methods': [
              {'id': 'moyasar', 'label_ar': 'تحويل تلقائي عبر ميسر', 'label_en': 'Automatic via Moyasar', 'automatic': true, 'configured': true, 'currency': 'EGP'},
              {'id': 'bank_account', 'label_ar': 'تحويل بنكي يدوي', 'label_en': 'Manual bank transfer', 'automatic': false, 'configured': true},
              {'id': 'instapay', 'label_ar': 'إنستاباي', 'label_en': 'InstaPay', 'automatic': false, 'configured': true},
              {'id': 'paymob', 'label_ar': 'تحويل تلقائي عبر باي موب', 'label_en': 'Automatic via Paymob', 'automatic': true, 'configured': false, 'currency': 'EGP'},
            ],
          },
    };

FakeApi finInstall([Map<String, FakeHandler>? extra]) {
  AppTime.configurePlatform(zone: 'Africa/Cairo', timeFormat: '12h');
  AppTime.nowOverride = () => finNow;
  final fake = FakeApi({...finRoutes(), ...?extra}, latency: const Duration(milliseconds: 10))..install();
  ApiClient.instance;
  return fake;
}

// ── SupAdmins ─────────────────────────────────────────────────────────────────

Map<String, dynamic> _user(int id, String name, String mail, String role, {String? last}) => {
      'id': id,
      'name': name,
      'gmail': mail,
      'phone': '',
      'role': role,
      'image_url': null,
      'is_active': true,
      'created_at': '2026-03-01T09:00:00',
      'last_login': last,
    };

List<Map<String, dynamic>> finAdmins() => [
      _user(1, 'م. سلطان مراد', 'sultan@alfheemacademy.com', 'super-admin', last: '2026-11-24T09:59:30'),
      _user(2, 'هند عبد الله', 'hind@alfheemacademy.com', 'super-admin', last: '2026-11-24T08:50:00'),
      _user(3, 'فهد القاضي', 'fahd@alfheemacademy.com', 'admin', last: '2026-11-24T03:20:00'),
      _user(4, 'نورا سالم', 'noura@alfheemacademy.com', 'admin', last: '2026-11-23T14:00:00'),
      _user(5, 'بدر حسين', 'badr@alfheemacademy.com', 'admin', last: '2026-11-21T10:00:00'),
      _user(6, 'عبد الرحمن غانم', 'dev@alfheemacademy.com', 'developer', last: '2026-11-24T07:50:00'),
      _user(7, 'لمى شاكر', 'lama@alfheemacademy.com', 'admin'),
    ];

/// GET /api/v1/admin/admins: what the list adds to each row.
List<Map<String, dynamic>> finAdminExtras() => [
      for (final (id, mfa, role, perms) in const [
        (1, true, null, 'كل الصلاحيات'),
        (2, true, null, 'كل الصلاحيات'),
        (3, true, null, 'المحتوى والمستخدمون'),
        (4, false, 'الدعم', 'الشكاوى والمساعدة'),
        (5, true, 'المالية', 'المدفوعات والتحويلات'),
        (6, true, null, 'النماذج والمساعد الذكي'),
        (7, false, null, 'المحتوى والمستخدمون'),
      ])
        {'id': id, 'mfa_enabled': mfa, 'custom_role_name': role, 'permissions_label': perms},
    ];

/// GET /api/v1/admin/roles: thirteen areas of two permissions each; 1 = the first of the two, 2 = both.
Map<String, dynamic> finRoles() {
  const areas = [
    ('courses', 'الدورات والمحتوى', 'نشر وتعديل', 'نقل إلى السلة', [2, 0, 0, 0]),
    ('people', 'الطلاب والمعلمون', 'إضافة وتفعيل', 'توثيق', [2, 0, 0, 0]),
    ('approvals', 'الموافقات', 'الحسابات', 'ربط أولياء الأمور', [2, 0, 2, 0]),
    ('support', 'الدعم والشكاوى', 'الردود', 'الإغلاق', [2, 0, 2, 0]),
    ('money', 'المالية: عرض', 'الدخل', 'الدفتر والطلبات', [1, 1, 0, 2]),
    ('pay', 'المالية: اعتماد ودفع', 'تحويلات وسحب', 'استرداد', [0, 0, 0, 2]),
    ('fees', 'الرسوم والسياسات', 'النسب', 'البوابات', [0, 0, 0, 1]),
    ('admins', 'المشرفون والأدوار', 'دعوة وحذف', 'صلاحيات', [0, 0, 0, 0]),
    ('settings', 'إعدادات المنصة', 'الوحدات', 'الدخول والبث', [1, 1, 0, 0]),
    ('releases', 'الإصدارات', 'بناء ونشر', 'رسالة التحديث', [0, 0, 0, 0]),
    ('ads', 'الإعلانات والرسائل', 'موافقة', 'رسالة للجميع', [1, 0, 0, 0]),
    ('data', 'البيانات والتصدير', 'مركز البيانات', 'السجل', [1, 1, 0, 1]),
    ('viewas', 'عرض كمستخدم', 'كطالب', 'كمعلم', [2, 0, 0, 0]),
  ];
  List<String> held(int col) => [
        for (final a in areas)
          for (var i = 0; i < (col < 0 ? 2 : a.$5[col]); i++) '${a.$1}.${i == 0 ? 'a' : 'b'}',
      ];
  Map<String, dynamic> role(int id, String key, String ar, String en, int col, int n, {bool builtin = false, String? about}) =>
      {'id': id, 'key': key, 'name_ar': ar, 'name_en': en, 'builtin': builtin, 'permissions': held(col), 'admins_count': n, 'description': about};
  return {
    'catalog': [
      for (final a in areas)
        {
          'id': a.$1,
          'title_ar': a.$2,
          'title_en': a.$1,
          'items': [
            {'key': '${a.$1}.a', 'title_ar': a.$3, 'title_en': 'First'},
            {'key': '${a.$1}.b', 'title_ar': a.$4, 'title_en': 'Second'},
          ],
        },
    ],
    'roles': [
      role(1, 'super_admin', 'مشرف عام', 'Super admin', -1, 2, builtin: true),
      role(2, 'admin', 'مشرف', 'Admin', 0, 2, builtin: true),
      role(3, 'developer', 'مطوّر', 'Developer', 1, 1, builtin: true),
      role(5, 'custom_5', 'المالية', 'Finance', 3, 1, about: 'دور مخصص لفريق المحاسبة. يرى الدخل ويعتمد التحويلات، ولا يغيّر الرسوم.'),
      role(4, 'custom_4', 'الدعم', 'Support', 2, 1, about: 'الشكاوى والمساعدة فقط'),
    ],
    'grantable': ['super_admin', 'admin', 'developer'],
    'invites': true,
    'admins': [
      for (final a in finAdmins())
        {'id': a['id'], 'name': a['name'], 'role': a['role'], 'role_id': switch (a['id']) { 1 || 2 => 1, 4 => 4, 5 => 5, 6 => 3, _ => 2 }},
    ],
  };
}

Map<String, dynamic> _log(int id, String who, String action, String at, String method, {String? target, int? minutes}) => {
      'id': id,
      'action': action,
      'actor': {'id': id, 'name': who, 'role': 'admin'},
      'at': at,
      'method': method,
      'path': '/',
      'status_code': 200,
      'target': {'type': 'user', 'id': id, 'name': target},
      'minutes': minutes,
    };

Map<String, FakeHandler> finAdminRoutes() => {
      'GET /api/v1/admin/users': (o) {
        final role = o.queryParameters['role'];
        final rows = switch (role) {
          'admin' => [
              for (final u in finAdmins())
                if (switch (o.queryParameters['admin_role']) { 'super_admin' => u['role'] == 'super-admin', 'admin' => u['role'] == 'admin', _ => true }) u,
            ],
          'teacher' => [_user(21, 'ريم المالكي', 'reem.m@example.com', 'teacher')],
          _ => [_user(11, 'ريم الحربي', 'reem.h@example.com', 'student'), _user(12, 'ريما السبيعي', 'reema@example.com', 'student')],
        };
        return {'items': rows, 'total': rows.length, 'page': 1, 'size': 20, 'pages': 1};
      },
      'GET /api/v1/admin/admins': (_) => {'items': finAdminExtras(), 'total': 7},
      'GET /api/v1/admin/roles': (_) => finRoles(),
      'GET /api/v1/admin/audit-log': (o) {
        final rows = o.queryParameters['action'] == 'view_as'
            ? [
                _log(1, 'فهد القاضي', 'view_as', '2026-11-24T07:42:00', 'GET', target: 'ريم الحربي', minutes: 6),
                _log(2, 'م. سلطان مراد', 'view_as', '2026-11-23T09:00:00', 'GET', target: 'أ. ماجد الشهري', minutes: 12),
                _log(3, 'هند عبد الله', 'view_as', '2026-11-21T09:00:00', 'GET', target: 'فهد القاضي', minutes: 3),
              ]
            : [
                _log(1, 'هند عبد الله', 'publish_queue.approve', '2026-11-24T08:50:00', 'POST', target: 'الفيزياء: قوانين نيوتن'),
                _log(2, 'بدر حسين', 'publish_queue.reject', '2026-11-24T06:50:00', 'POST'),
                _log(3, 'فهد القاضي', 'roles.assign', '2026-11-24T03:42:00', 'PUT', target: 'نورا سالم'),
                _log(4, 'عبد الرحمن غانم', 'roles.update', '2026-11-23T09:00:00', 'PUT', target: 'المالية'),
                _log(5, 'م. سلطان مراد', 'roles.create', '2026-11-23T08:00:00', 'POST', target: 'الدعم'),
              ];
        return {'items': rows, 'total': rows.length, 'has_more': false};
      },
    };
