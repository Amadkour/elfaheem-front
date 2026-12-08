// Group A2 (super admin) demo data: the overview payload near the reference's SupHome numbers.
library;

import 'package:flutter_education_app/features/admin/admin_home_data.dart';

/// GET /api/v1/admin/overview of a busy platform (SAR, 30 days of series, the queues of the reference).
Map<String, dynamic> a2Overview() => {
      'students': 15840,
      'teachers': 612,
      'admins': 9,
      'active_students': 6240,
      'courses': 1240,
      'published_courses': 980,
      'active_enrollments': 31200,
      'pending_transfers': 12,
      'pending_subscriptions': 0,
      'active_subscriptions': 2180,
      'subscription_required': true,
      'income_by_currency': {'SAR': 3310000.0},
      'collected_by_currency': {'SAR': 3480000.0},
      'subscription_income_by_currency': {'SAR': 920000.0},
      'store_income_by_currency': {'SAR': 310000.0},
      'ads_income_by_currency': {'SAR': 96000.0},
      'parents': 4120,
      'active_today': 5230,
      'live_now': {'sessions': 14, 'meetings': 3, 'top_session_title': 'الفيزياء: قوانين نيوتن'},
      'organizations': null,
      'series': [
        for (var i = 0; i < 30; i++)
          {
            'date': '2026-11-${(i + 1).toString().padLeft(2, '0')}',
            'signups': 80 + (i * 37) % 70,
            'enrollments': 45 + (i * 53) % 40,
            'revenue': {'SAR': 13500.0 + (i * 911) % 6000 + i * 120},
            'live_sessions': 58 + i % 9,
            'complaints': i % 3 == 0 ? 2 : 1,
          },
      ],
      'alerts': [
        {'key': 'transfers_pending', 'severity': 'warning', 'count': 12, 'deep_link': '/admin/transfers'},
        {'key': 'teacher_documents_pending', 'severity': 'info', 'count': 4, 'deep_link': '/admin/teachers/documents'},
        {'key': 'jobs_failed_24h', 'severity': 'danger', 'count': 3, 'deep_link': '/admin/ops/jobs', 'by_kind': {'outbox': 2, 'schedule_run': 1}},
        {'key': 'ads_pending', 'severity': 'info', 'count': 4, 'deep_link': '/admin/ads', 'oldest_at': '2026-11-28T08:00:00', 'amount': 1200.0, 'currency': 'EGP'},
        {'key': 'store_refunds_pending', 'severity': 'warning', 'count': 2, 'deep_link': '/admin/store/orders', 'oldest_at': null, 'amount': null, 'currency': null},
        {'key': 'release_ready', 'severity': 'info', 'count': 1, 'deep_link': '/admin/app-releases', 'oldest_at': null, 'version': '3.8.0', 'platform': 'android'},
        {'key': 'otp_provider_unconfigured', 'severity': 'warning', 'count': 1, 'deep_link': '/admin/settings/otp'},
      ],
      'realtime': {'events_24h': 28410},
    };

/// The assistant's health over 7 days (GET /api/v1/rag/admin/monitoring/summary).
AdminAssistantHealth a2Assistant() => const AdminAssistantHealth(
      days: 7,
      questions: 7840,
      noAnswerRate: .07,
      p50Ms: 2400,
      daily: [980, 1040, 1110, 960, 1180, 1364, 1206],
    );

/// GET /api/v1/admin/overview/income-breakdown (one currency, the reference's figures).
Map<String, dynamic> a2IncomeBreakdown() => {
      'currencies': [
        {
          'currency': 'SAR',
          'count': 6214,
          'course_income': 398400.0,
          'platform_fee': 67730.0,
          'vat': 10160.0,
          'gateway_fee': 9800.0,
          'other_fees': 0.0,
          'collected': 486200.0,
          'refunded': 4200.0,
          'teacher_net': 312400.0,
        },
      ],
      'by_plan': [
        {'currency': 'SAR', 'plan': 'monthly', 'count': 3100, 'course_income': 180000.0, 'collected': 212000.0},
        {'currency': 'SAR', 'plan': 'six_months', 'count': 900, 'course_income': 101000.0, 'collected': 124800.0},
        {'currency': 'SAR', 'plan': 'yearly', 'count': 300, 'course_income': 60000.0, 'collected': 71200.0},
      ],
      'by_method': [
        {'currency': 'SAR', 'method': 'card', 'count': 4100, 'collected': 301000.0, 'gateway_fee': 7000.0},
        {'currency': 'SAR', 'method': 'bank_transfer', 'count': 1200, 'collected': 98000.0, 'gateway_fee': 0.0},
      ],
      'top_courses': [
        {'currency': 'SAR', 'course_id': 41, 'name': 'الرياضيات ٣ ث', 'count': 420, 'collected': 54600.0},
        {'currency': 'SAR', 'course_id': 42, 'name': 'الفيزياء ٢ ث', 'count': 310, 'collected': 40300.0},
      ],
      'subscriptions': [
        {'plan': 'monthly', 'currency': 'SAR', 'count': 1800, 'amount': 81000.0},
      ],
    };
