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

AdminHomeData a2xHome() => AdminHomeData.fromOverview(a2xOverview());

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

Map<String, FakeHandler> a2xRoutes() => {
      'GET /api/v1/admin/finance/ledger-report': (_) => a2xLedger(),
      'GET /api/v1/admin/overview': (_) => a2xOverview(),
      'GET /api/v1/admin/overview/income-breakdown': (_) => a2xIncomeBreakdown(),
      'GET /api/v1/admin/recommendations/stats': (_) => a2xRecStats(),
    };
