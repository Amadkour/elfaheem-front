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
