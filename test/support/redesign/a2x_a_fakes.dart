// Group A2x, split a (super admin analytics and money pages): demo routes on top of FakeApi, near the reference's
// numbers but NextBrain-neutral (EGP, generic names).
library;

import 'package:flutter_education_app/features/admin/admin_home_data.dart';

import '../fake_api.dart';
import 'a2_fakes.dart';

/// The overview in EGP.
Map<String, dynamic> a2xOverview() {
  final o = a2Overview();
  Map<String, dynamic> egp(dynamic m) => {for (final e in (m as Map).entries) 'EGP': e.value};
  return {
    ...o,
    'income_by_currency': egp(o['income_by_currency']),
    'collected_by_currency': egp(o['collected_by_currency']),
    'subscription_income_by_currency': egp(o['subscription_income_by_currency']),
    'series': [
      for (final p in o['series'] as List) {...(p as Map<String, dynamic>), 'revenue': egp(p['revenue'])},
    ],
  };
}

AdminHomeData a2xHome({bool extra = false}) => AdminHomeData.fromOverview({...a2xOverview(), if (extra) 'analytics': a2xAnalytics()});

/// The overview's optional `analytics` (need_last.md).
Map<String, dynamic> a2xAnalytics() => {
      'stats': [
        {'key': 'active_monthly', 'value': 18420, 'change': 9},
        {'key': 'retention_4w', 'value': 63, 'change': 2},
        {'key': 'live_hours', 'value': 2400, 'change': 18},
        {'key': 'first_payments', 'value': 940, 'change': -4},
      ],
      'funnel': [
        for (final (k, n) in const [('visited', 98400), ('signed_up', 3204), ('profile_done', 2510), ('enrolled', 1862), ('first_paid', 940)])
          {'key': k, 'count': n},
      ],
      'cities': [
        for (final (k, n) in const [('القاهرة', 6210), ('الإسكندرية', 3840), ('الجيزة', 2100), ('المنصورة', 1900), ('طنطا', 1240), ('أسيوط', 820)])
          {'name': k, 'count': n},
      ],
      'monthly': [
        for (final (i, v) in const [(48, 30), (40, 26), (62, 41), (95, 70), (84, 60), (100, 72)].indexed)
          {'month': '2026-${'${i + 6}'.padLeft(2, '0')}', 'students': v.$1 * 30, 'parents': v.$2 * 30, 'net': {'EGP': v.$1 * 700.0}},
      ],
      'cohorts': [
        {'from': '2026-10-04', 'weeks': [100, 71, 63, 58, 55]},
        {'from': '2026-10-11', 'weeks': [100, 74, 66, 60]},
        {'from': '2026-10-18', 'weeks': [100, 69, 61]},
        {'from': '2026-10-25', 'weeks': [100, 77]},
        {'from': '2026-11-01', 'weeks': [100]},
      ],
      'teachers': [
        for (final (k, n) in const [('أ. نورة القاضي', 41200), ('أ. ماجد شاهين', 31800), ('أ. خالد منصور', 29400), ('أ. سارة غانم', 15000)])
          {'id': n, 'name': k, 'currency': 'EGP', 'amount': n},
      ],
      'hours': [3, 2, 1, 1, 1, 3, 6, 12, 18, 24, 28, 32, 36, 33, 38, 50, 62, 73, 85, 93, 97, 88, 58, 20],
      'devices': [
        for (final (k, n) in const [('android', 46), ('ios', 26), ('web', 22), ('desktop', 6)]) {'platform': k, 'count': n},
      ],
      'features': [
        for (final (k, n, w) in const [('live', 2400, 1.0), ('exams', 38200, .82), ('assistant', 29800, .7), ('games', 18600, .48), ('quran', 4100, .22), ('store', 1240, .14)])
          {'key': k, 'count': n, 'share': w},
      ],
    };

/// GET /api/v1/admin/overview/income-breakdown in EGP, with methods and top courses.
Map<String, dynamic> a2xIncomeBreakdown() => {
      'currencies': [
        {
          'currency': 'EGP',
          'count': 6214,
          'course_income': 398400.0,
          'platform_fee': 67730.0,
          'vat': 10160.0,
          'gateway_fee': 9800.0,
          'other_fees': 0.0,
          'collected': 486200.0,
          'refunded': 6900.0,
          'teacher_net': 312400.0,
        },
      ],
      'by_plan': [
        {'currency': 'EGP', 'plan': 'monthly', 'count': 3100, 'course_income': 180000.0, 'collected': 212000.0},
        {'currency': 'EGP', 'plan': 'six_months', 'count': 900, 'course_income': 101000.0, 'collected': 124800.0},
        {'currency': 'EGP', 'plan': 'yearly', 'count': 300, 'course_income': 60000.0, 'collected': 98400.0},
      ],
      'by_method': [
        {'currency': 'EGP', 'method': 'card', 'count': 3400, 'collected': 223600.0},
        {'currency': 'EGP', 'method': 'wallet', 'count': 1500, 'collected': 136100.0},
        {'currency': 'EGP', 'method': 'instapay', 'count': 900, 'collected': 72900.0},
        {'currency': 'EGP', 'method': 'bank_transfer', 'count': 414, 'collected': 53600.0},
      ],
      'top_courses': [
        {'currency': 'EGP', 'course_id': 41, 'name': 'الرياضيات ٢ ث: الدوال', 'count': 840, 'collected': 62400.0},
        {'currency': 'EGP', 'course_id': 42, 'name': 'الفيزياء: قوانين نيوتن', 'count': 612, 'collected': 48100.0},
        {'currency': 'EGP', 'course_id': 43, 'name': 'القدرات الكمي', 'count': 1120, 'collected': 44900.0},
        {'currency': 'EGP', 'course_id': 44, 'name': 'الإنجليزي من الصفر', 'count': 520, 'collected': 21300.0},
      ],
      'subscriptions': [],
    };

/// GET /api/v1/admin/recommendations/stats.
Map<String, dynamic> a2xRecStats() => {
      'days': 30,
      'students': 8210,
      'total': {'shown': 24600, 'opened': 8364, 'dismissed': 1200, 'enrolled': 412},
      'by_reason': [],
      'weights': {'similar_students': .4, 'content': .3, 'same_teacher': .2, 'popularity': .1},
      'defaults': {'similar_students': .4, 'content': .3, 'same_teacher': .2, 'popularity': .1},
    };

Map<String, double> _led(double col, double ref, double paid, double bal) => {
      'collected': col,
      'refunded': ref,
      'teacher_net': (col - ref) * .82,
      'clawback': 0,
      'paid_out': paid,
      'teacher_balance': bal,
      'platform': (col - ref) * .14,
      'tax': (col - ref) * .02,
      'gateway': (col - ref) * .02,
    };

/// GET /api/v1/admin/finance/ledger-report?group_by=teacher.
Map<String, dynamic> a2xLedger() => {
      'group_by': 'teacher',
      'rows': [
        {'key': '7', 'label': 'أ. نورة القحطاني', 'currency': 'EGP', ..._led(62400, 800, 44000, 7200)},
        {'key': '8', 'label': 'أ. ماجد الشهري', 'currency': 'EGP', ..._led(48100, 0, 39800, 0)},
        {'key': '9', 'label': 'أ. خالد المطيري', 'currency': 'EGP', ..._led(44900, 1200, 28000, 8100)},
        {'key': '10', 'label': 'أ. سارة الغامدي', 'currency': 'EGP', ..._led(21300, 0, 17466, 0)},
      ],
      'totals': {'EGP': _led(486200, 4200, 230000, 81910)},
      'integrity': {'groups': 6214, 'unbalanced_groups': 0},
    };

const _payTeachers = ['أ. نورة القحطاني', 'أ. ماجد الشهري', 'أ. سارة الغامدي', 'أ. خالد المطيري', 'أ. هيا السبيعي'];

/// One withdrawal request (GET /api/v1/admin/withdrawals item).
Map<String, dynamic> a2xWithdrawal(int i, {String status = 'pending'}) => {
      'id': 10294 + i,
      'teacher_id': 7 + i,
      'teacher_name': _payTeachers[i % _payTeachers.length],
      'teacher_gmail': 'teacher${i + 1}@example.com',
      'amount': const [4200.0, 6800.0, 5400.0, 3100.0, 2500.0][i % 5],
      'payout_currency': 'EGP',
      'status': i == 3 ? 'approved' : status,
      'payout_method': const ['wallet', 'bank_account', 'instapay', 'wallet', 'bank_account'][i % 5],
      'payout_automatic': i % 2 == 0,
      'payout_provider': i == 3 ? 'paymob' : null,
      'payout_state': i == 3 ? 'unknown' : 'none',
      'note': i == 0 ? 'دخل دورة الدوال لشهر نوفمبر' : null,
      'bank_snapshot': {'bank_name': 'البنك الأهلي', 'iban': 'EG38••4821', 'holder_name': _payTeachers[i % _payTeachers.length]},
      'requested_at': '2026-11-${(20 + i).toString().padLeft(2, '0')}T09:30:00',
    };

/// GET /api/v1/admin/withdrawals.
Map<String, dynamic> a2xWithdrawals(String? status) => {
      'items': [for (var i = 0; i < 5; i++) a2xWithdrawal(i, status: status ?? 'pending')],
      'total': 5,
    };

const _students = ['ريم الحربي', 'يوسف الشمري', 'مها الزهراني', 'فيصل العنزي'];
const _courses = ['الفيزياء: قوانين نيوتن', 'القدرات الكمي', 'الإنجليزي من الصفر', 'الرياضيات ٢ ث: الدوال'];

/// One payment of the finance hub (GET /api/v1/admin/finance/payments item).
Map<String, dynamic> a2xPayment(int i, {bool pending = true}) => {
      'id': 77182 + i,
      'amount': const [240.0, 1120.0, 240.0, 450.0][i % 4],
      'currency': 'EGP',
      'status': pending ? 'pending' : 'completed',
      'pending_review': pending,
      'method': const ['bank_transfer', 'instapay', 'bank_transfer', 'instapay'][i % 4],
      'kind': 'course',
      'plan': const ['monthly', 'six_months', 'monthly', 'yearly'][i % 4],
      'created_at': '2026-11-2${i % 4}T08:00:00',
      'student': {'id': 30 + i, 'name': _students[i % 4], 'gmail': 'student${i + 1}@example.com', 'phone': '+2010000000${i + 1}'},
      'course': {'id': 41 + i, 'name': _courses[i % 4], 'name_ar': _courses[i % 4], 'name_en': _courses[i % 4], 'teacher': {'id': 7 + i, 'name': 'أ. ماجد الشهري'}},
      'transaction_id': 'TX-${90210 + i}',
      'proof': {
        'sender_name': _students[i % 4],
        'sender_phone': '+2010${(55421890 + i * 7731).toString()}',
        'transfer_reference': const ['ALR-77182', 'SNB-30019', 'STC-55120', 'ALR-77290'][i % 4],
        'status': pending ? 'pending' : 'approved',
        'image_url': null,
      },
    };

Map<String, dynamic> _agg(int n, double v) => {'count': n, 'by_currency': {'EGP': v}};

/// GET /api/v1/admin/finance/summary.
Map<String, dynamic> a2xFinanceSummary() => {
      'payments': {'completed': _agg(6214, 486200), 'pending_transfers': _agg(12, 5240), 'refunded': _agg(38, 4200)},
      'payouts': {'pending': _agg(7, 28600), 'paid': _agg(41, 184000)},
    };

Map<String, FakeHandler> a2xRoutes() => {
      'GET /api/v1/admin/finance/summary': (_) => a2xFinanceSummary(),
      'GET /api/v1/admin/finance/payments': (o) {
        final pending = (o.uri.queryParameters['status'] ?? '').contains('pending') || o.uri.queryParameters['pending_review'] == 'true';
        return {'items': [for (var i = 0; i < 4; i++) a2xPayment(i, pending: pending)], 'total': pending ? 12 : 6214, 'page': 1};
      },
      'GET /api/v1/admin/finance/payouts': (_) => {'items': [], 'total': 0, 'page': 1},
      'GET /api/v1/admin/withdrawals': (o) => a2xWithdrawals(o.uri.queryParameters['status']),
      'GET /api/v1/admin/finance/ledger-report': (_) => a2xLedger(),
      'GET /api/v1/admin/overview': (_) => a2xOverview(),
      'GET /api/v1/admin/overview/income-breakdown': (_) => a2xIncomeBreakdown(),
      'GET /api/v1/admin/recommendations/stats': (_) => a2xRecStats(),
    };
