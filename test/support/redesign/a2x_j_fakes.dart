// Group A2x split j (account / More, the admin courses group, people and approvals): demo payloads near the
// reference's numbers (generic names, Alfaheem e-mails) on top of FakeApi, for the goldens.
library;

import 'dart:convert';
import 'dart:io';

import '../fake_api.dart';
import 'a1_fakes.dart' show a1Routes;

/// GET /api/v1/admin/me of the signed-in admin ([role]).
Map<String, dynamic> a2jMe({String role = 'admin'}) => {
      'id': 1,
      'name': 'سلمان فؤاد',
      'gmail': 'salman@alfheemacademy.com',
      'phone': '+201001234567',
      'country': 'EG',
      'dob': '1991-03-14',
      'role': role,
      'image_url': null,
      'created_at': '2024-02-01T09:00:00Z',
      'last_login': '2026-12-04T06:12:00Z',
      'login_times': 412,
    };

/// GET /api/v1/auth/me/sessions: this browser, a phone with the app, a laptop.
Map<String, dynamic> a2jSessions() => {
      'can_end_others': true,
      'items': [
        {
          'family_id': 'f1',
          'created_at': '2026-12-01T08:00:00Z',
          'last_used_at': '2026-12-04T06:12:00Z',
          'ip': '41.33.10.2',
          'user_agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/131.0 Safari/537.36',
          'device_id': 'golden-device',
          'current': true,
        },
        {
          'family_id': 'f2',
          'created_at': '2026-11-20T08:00:00Z',
          'last_used_at': '2026-12-04T04:00:00Z',
          'ip': '41.33.10.9',
          'user_agent': 'Dart/3.9 (dart:io) iPhone',
          'device_id': 'phone-1',
        },
        {
          'family_id': 'f3',
          'created_at': '2026-11-10T08:00:00Z',
          'last_used_at': '2026-11-28T18:30:00Z',
          'ip': '156.200.4.7',
          'user_agent': 'Mozilla/5.0 (Macintosh; Intel Mac OS X 14_1) AppleWebKit/605.1.15 Version/17.1 Safari/605.1.15',
          'device_id': 'mac-1',
        },
      ],
    };

/// The A1 routes plus the account's.
Map<String, FakeHandler> a2jRoutes({String role = 'admin'}) => {
      ...a1Routes(),
      'GET /api/v1/admin/me': (_) => a2jMe(role: role),
      'GET /api/v1/auth/me/sessions': (_) => a2jSessions(),
      'GET /api/v1/auth/mfa/status': (_) => {
            'enabled': true,
            'allowed': true,
            'required': true,
            'recovery_codes_left': 8,
            'confirmed_at': '2025-12-22T10:00:00',
          },
    };

/// A recorded payload of test/fixtures/payloads (its `payload`).
Object? a2jFixture(String name) =>
    (jsonDecode(File('test/fixtures/payloads/$name.json').readAsStringSync()) as Map)['payload'];

/// The approvals queues on top of the A1 routes: six accounts waiting (teachers and parents, one fee unpaid).
Map<String, FakeHandler> a2jApprovalRoutes() => {
      ...a1Routes(),
      'GET /api/v1/admin/accounts/pending': (_) => {
            'items': [
              {'id': 31, 'name': 'أ. ريم السبيعي', 'role': 'teacher', 'gmail': 'reem.s@mail.com', 'created_at': '2026-11-29T09:00:00Z', 'account_fee_paid_at': '2026-11-29T09:10:00Z'},
              {'id': 32, 'name': 'أ. ماجد الشهري', 'role': 'teacher', 'gmail': 'majed@mail.com', 'created_at': '2026-11-30T10:00:00Z', 'fee_due': true, 'fee_amount': 200, 'fee_currency': 'EGP'},
              {'id': 33, 'name': 'عبدالله الحربي', 'role': 'parent', 'phone': '+201001112233', 'created_at': '2026-12-01T18:20:00Z'},
              {'id': 34, 'name': 'أ. منيرة الحربي', 'role': 'teacher', 'gmail': 'munira@mail.com', 'created_at': '2026-12-01T08:00:00Z', 'account_fee_paid_at': '2026-12-01T08:30:00Z'},
              {'id': 35, 'name': 'نورة الدوسري', 'role': 'parent', 'phone': '+201005556677', 'created_at': '2026-12-03T12:00:00Z'},
              {'id': 36, 'name': 'أ. سلطان القرني', 'role': 'teacher', 'gmail': 'sultan.q@mail.com', 'created_at': '2026-12-03T15:00:00Z'},
            ],
            'total': 6,
            'ready': true,
          },
    };
