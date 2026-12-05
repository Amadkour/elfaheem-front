// Group A2 split i (super admin · SupPricing, SupAdmins, SupAccount): demo payloads near the reference's numbers
// (EGP, generic names) on top of FakeApi, for the goldens and the layout test.
library;

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_time.dart';

import '../fake_api.dart';

Map<String, dynamic> _gw(String method, String ar, String en, double pct, double fixed,
        {String group = 'card', double dp = 2.4, double df = 0}) =>
    {
      'method': method,
      'group': group,
      'label_ar': ar,
      'label_en': en,
      'percent': pct,
      'fixed': fixed,
      'default_percent': dp,
      'default_fixed': df,
      'is_default': pct == dp && fixed == df,
    };

/// GET /api/v1/admin/fees: a 15 % platform fee, 14 % VAT on it, no teacher tax, one gateway changed.
Map<String, dynamic> a2iFees({String bearer = 'split', double share = .4}) => {
      'items': [
        _gw('mada', 'مدى', 'Mada', 1.5, 0, dp: 1.5),
        _gw('visa', 'فيزا', 'Visa', 2.4, 1, dp: 2.5),
        _gw('mastercard', 'ماستركارد', 'Mastercard', 2.4, 1, df: 1),
        _gw('apple_pay', 'Apple Pay', 'Apple Pay', 2.4, 0),
        _gw('instapay', 'إنستاباي', 'InstaPay', 0, 0, group: 'manual', dp: 0),
        _gw('bank_transfer', 'تحويل بنكي', 'Bank transfer', 0, 0, group: 'manual', dp: 0),
      ],
      'platform': {'percent': 15.0, 'fixed': 0.0, 'default_percent': 15.0, 'default_fixed': 0.0, 'is_default': true},
      'vat': {'percent': 14.0, 'default_percent': 14.0, 'is_default': true},
      'teacher_vat': {'percent': 0.0, 'default_percent': 0.0, 'is_default': true},
      'vat_percent': 14.0,
      'policy': {
        'fee_bearer': bearer,
        'student_share': share,
        'vat_on': 'fee',
        'default_fee_bearer': 'both',
        'default_vat_on': 'fee',
        'is_default': bearer == 'both',
      },
    };

Map<String, dynamic> _plan(int id, String code, String ar, String en, double price, int days, {bool active = true}) =>
    {'id': id, 'code': code, 'name_ar': ar, 'name_en': en, 'price': price, 'currency': 'EGP', 'duration_days': days, 'is_active': active};

/// GET /api/v1/admin/payment-methods: cards, wallets, a bank transfer with its account, InstaPay missing its address.
Map<String, dynamic> a2iMethods() => {
      'items': [
        {'method': 'card', 'label': 'البطاقات', 'label_en': 'Cards', 'enabled': true},
        {'method': 'apple_pay', 'label': 'Apple Pay', 'label_en': 'Apple Pay', 'enabled': true},
        {'method': 'google_pay', 'label': 'Google Pay', 'label_en': 'Google Pay', 'enabled': false},
        {'method': 'bank_transfer', 'label': 'تحويل بنكي', 'label_en': 'Bank transfer', 'enabled': true, 'bank_name': 'البنك الأهلي', 'iban': 'EG380019000500000000263180002'},
        {'method': 'instapay', 'label': 'إنستاباي', 'label_en': 'InstaPay', 'enabled': false, 'instapay_id': ''},
      ],
    };

Map<String, dynamic> _rule(int id, String trigger, String kind, double value, bool active,
        {String? scope, int? from, int? to, int? threshold, String? window, int? cap, double? budget, int days = 14}) =>
    {
      'id': id,
      'trigger': trigger,
      'scope_kind': scope,
      'rank_from': from,
      'rank_to': to,
      'threshold': threshold,
      'window': window,
      'reward_kind': kind,
      'value': value,
      'currency': 'EGP',
      'applies_to': 'any',
      'valid_days': days,
      'per_user_month_cap': cap,
      'month_budget': budget,
      'active': active,
    };

Map<String, dynamic> _user(int id, String name) => {'id': id, 'name': name, 'username': 'u$id'};

Map<String, dynamic> _coupon(int id, String code, String status, String kind, double value, String user, {String? expires}) => {
      'id': id,
      'code': code,
      'status': status,
      'kind': kind,
      'value': value,
      'currency': 'EGP',
      'applies_to': 'any',
      'source': 'champion_weekly',
      'issued_at': '2026-11-20T10:00:00',
      'expires_at': expires,
      'user': _user(id, user),
    };

Map<String, FakeHandler> a2iRewardsRoutes() => {
      'GET /api/v1/admin/rewards/rules': (_) => {
            'items': [
              _rule(1, 'champion_weekly', 'coupon_percent', 20, true, scope: 'platform', from: 1, to: 3, cap: 1, budget: 5000),
              _rule(2, 'referrals', 'coupon_amount', 50, true, threshold: 3, window: 'month', days: 14),
              _rule(3, 'referee_welcome', 'points', 200, true),
              _rule(4, 'shares', 'coupon_percent', 10, false, threshold: 20, window: 'week'),
            ],
          },
      'GET /api/v1/admin/rewards/coupons': (o) => o.queryParameters['limit'] == 1
          ? {'items': <Object>[], 'total': 320, 'has_more': true}
          : {
              'items': [
                _coupon(1, 'WEEK-7Q2K', 'active', 'percent', 20, 'ريم الحربي', expires: '2026-12-08T10:00:00'),
                _coupon(2, 'INV-33AB', 'locked', 'amount', 50, 'فيصل العنزي'),
                _coupon(3, 'HAND-0912', 'redeemed', 'amount', 100, 'سلمى الزهراني'),
                _coupon(4, 'WEEK-4M8P', 'revoked', 'percent', 20, 'عمر الدوسري'),
              ],
              'total': 4,
              'has_more': false,
            },
      'GET /api/v1/admin/rewards/referrals': (_) => {'items': <Object>[], 'total': 3, 'has_more': false},
      'GET /api/v1/admin/rewards/champions': (_) => {'items': <Object>[], 'total': 0, 'has_more': false},
    };

Map<String, dynamic> _person(int id, String name, String mail, String role,
        {bool active = true, String? last, bool verified = true, String username = ''}) =>
    {
      'id': id,
      'name': name,
      'gmail': mail,
      'phone': null,
      'username': username.isEmpty ? null : username,
      'role': role,
      'image_url': null,
      'is_active': active,
      'is_verified': verified,
      'email_verified': verified,
      'created_at': '2026-03-0${id % 9 + 1}T09:00:00',
      'last_login': last,
      'login_times': last == null ? 0 : 40 + id,
    };

/// GET /api/v1/admin/users?role=admin: two super admins (the first is the signed-in one) and four admins.
List<Map<String, dynamic>> a2iAdmins() => [
      _person(1, 'سلطان مراد', 'sultan@alfheemacademy.com', 'super-admin', last: '2026-12-04T08:58:00', username: 'sultan'),
      _person(2, 'هند عبد الله', 'hind@alfheemacademy.com', 'super-admin', last: '2026-12-04T08:00:00'),
      _person(3, 'فهد القاضي', 'fahd@alfheemacademy.com', 'admin', last: '2026-12-04T08:20:00'),
      _person(4, 'نورا سالم', 'noura@alfheemacademy.com', 'admin', last: '2026-12-03T14:00:00'),
      _person(5, 'بدر حسين', 'badr@alfheemacademy.com', 'admin', last: '2026-12-01T10:00:00'),
      _person(6, 'لمى شاكر', 'lama@alfheemacademy.com', 'admin', active: false, verified: false),
    ];

List<Map<String, dynamic>> _viewAsRows(String role) => switch (role) {
      'teacher' => [
          _person(21, 'ريم المالكي', 'reem.m@example.com', 'teacher', last: '2026-12-03T10:00:00'),
          _person(22, 'خالد منصور', 'khaled@example.com', 'teacher', last: '2026-12-02T10:00:00'),
        ],
      'admin' => a2iAdmins(),
      _ => [
          _person(11, 'ريم الحربي', 'reem.h@example.com', 'student', last: '2026-12-04T07:00:00', username: 'reem'),
          _person(12, 'ريما السبيعي', 'reema@example.com', 'student', last: '2026-12-02T07:00:00'),
          _person(13, 'عمر فاروق', 'omar.f@example.com', 'student', active: false),
          _person(14, 'سلمى يوسف', 'salma@example.com', 'student', last: '2026-11-30T07:00:00'),
        ],
    };

Map<String, dynamic> _role(int id, String key, String ar, String en, List<String> perms, int admins, {bool builtin = false}) =>
    {'id': id, 'key': key, 'name_ar': ar, 'name_en': en, 'builtin': builtin, 'permissions': perms, 'admins_count': admins};

Map<String, dynamic> _group(String id, String ar, String en, List<(String, String, String)> items) => {
      'id': id,
      'title_ar': ar,
      'title_en': en,
      'items': [for (final i in items) {'key': i.$1, 'title_ar': i.$2, 'title_en': i.$3}],
    };

/// GET /api/v1/admin/roles: the catalog (four groups), the two built-in roles and two custom ones.
Map<String, dynamic> a2iRoles() {
  final catalog = [
    _group('courses', 'الدورات والمحتوى', 'Courses and content', [
      ('courses.view', 'عرض الدورات', 'See courses'),
      ('courses.edit', 'تعديل ونشر', 'Edit and publish'),
    ]),
    _group('people', 'الطلاب والمعلمون', 'Students and teachers', [
      ('people.view', 'عرض الحسابات', 'See accounts'),
      ('people.edit', 'إضافة وتفعيل', 'Add and activate'),
    ]),
    _group('support', 'الدعم والشكاوى', 'Support and complaints', [
      ('support.view', 'عرض الشكاوى', 'See complaints'),
      ('support.reply', 'الرد والإغلاق', 'Reply and close'),
    ]),
    _group('money', 'المالية', 'Money', [
      ('money.view', 'عرض الدخل والطلبات', 'See income and requests'),
      ('money.pay', 'اعتماد ودفع', 'Approve and pay'),
    ]),
  ];
  final all = [for (final g in catalog) for (final i in g['items'] as List) '${(i as Map)['key']}'];
  return {
    'catalog': catalog,
    'roles': [
      _role(1, 'super_admin', 'مشرف عام', 'Super admin', all, 2, builtin: true),
      _role(2, 'admin', 'مشرف', 'Admin', [for (final k in all) if (!k.startsWith('money')) k], 2, builtin: true),
      _role(3, 'finance', 'المالية', 'Finance', ['money.view', 'money.pay', 'people.view'], 1),
      _role(4, 'support', 'الدعم', 'Support', ['support.view', 'support.reply', 'people.view'], 1),
    ],
    'admins': [
      for (final a in a2iAdmins())
        {
          'id': a['id'],
          'name': a['name'],
          'role': a['role'],
          'role_id': switch (a['id']) { 4 => 4, 5 => 3, _ => null },
        },
    ],
  };
}

Map<String, FakeHandler> a2iPeopleRoutes() => {
      'GET /api/v1/admin/users': (o) {
        final rows = o.queryParameters['role'] == 'admin' && o.queryParameters['admin_role'] == null
            ? a2iAdmins()
            : o.queryParameters['admin_role'] == 'super_admin'
                ? a2iAdmins().where((u) => u['role'] == 'super-admin').toList()
                : o.queryParameters['admin_role'] == 'admin'
                    ? a2iAdmins().where((u) => u['role'] == 'admin').toList()
                    : _viewAsRows('${o.queryParameters['role']}');
        return {'items': rows, 'total': rows.length, 'page': 1, 'size': 20, 'pages': 1};
      },
      'GET /api/v1/admin/roles': (_) => a2iRoles(),
    };


Map<String, FakeHandler> a2iRoutes() => {
      ...a2iRewardsRoutes(),
      ...a2iPeopleRoutes(),
      'GET /api/v1/admin/fees': (_) => a2iFees(),
      'GET /api/v1/admin/settings': (_) => {'default_payment_provider': 'moyasar', 'platform_fee_percent': 15, 'max_devices': 2},
      'GET /api/v1/admin/payment-methods': (_) => a2iMethods(),
      'GET /api/v1/admin/subscription-plans': (_) => {
            'required': false,
            'items': [
              _plan(1, 'monthly', 'شهري', 'Monthly', 149, 30),
              _plan(2, 'half', '٦ شهور', '6 months', 749, 180),
              _plan(3, 'yearly', 'سنوي', 'Yearly', 1349, 365),
            ],
          },
      'GET /api/v1/admin/subscriptions': (_) => {'items': <Object>[], 'total': 32, 'page': 1, 'size': 20, 'pages': 2},
    };

/// Plugs [routes] into the app's Dio for one test.
FakeApi a2iInstall([Map<String, FakeHandler>? routes]) {
  AppTime.configurePlatform(zone: 'Africa/Cairo', timeFormat: '12h');
  final fake = FakeApi(routes ?? a2iRoutes(), latency: const Duration(milliseconds: 10))..install();
  ApiClient.instance; // the client exists before the page asks
  return fake;
}
