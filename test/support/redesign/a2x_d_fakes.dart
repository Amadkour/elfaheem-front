// Group A2 split d (super admin · SupPlatform: settings, modules, sign-in, levels): demo payloads near the
// reference's numbers (EGP, generic names) on top of FakeApi, for the goldens and the layout test.
library;

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_time.dart';

import '../fake_api.dart';

/// GET /api/v1/admin/platform-settings: teachers pay 200 EGP then wait for approval, parents and students are free.
Map<String, dynamic> a2dPlatformSettings() => {
      'can_edit': true,
      'orgs_enabled': true,
      'sharing_enabled': true,
      'org_creation_fee': {
        'amount': 500,
        'currency': 'EGP',
        'methods': ['paymob_card', 'bank_transfer'],
      },
      'account_fee': {
        'teacher': {'mode': 'paid_approval', 'required': true, 'amount': 200, 'currency': 'EGP'},
        'parent': {'mode': 'free', 'required': false, 'amount': 0, 'currency': 'EGP'},
        'student': {'mode': 'free', 'required': false, 'amount': 0, 'currency': 'EGP'},
        'methods': ['paymob_card', 'bank_transfer'],
      },
      'timezone': 'Asia/Riyadh',
      'time_format': '12h',
      'currencies': ['EGP', 'SAR', 'USD'],
      'awaiting_fee_review': 1,
      'awaiting_account_fee_review': 4,
      'available_methods': [
        {'id': 'paymob_card', 'label_ar': 'البطاقات', 'label_en': 'Cards', 'kind': 'card', 'ready': true, 'currency': null},
        {'id': 'bank_transfer', 'label_ar': 'تحويل بنكي', 'label_en': 'Bank transfer', 'kind': 'transfer', 'ready': true, 'currency': null},
        {'id': 'wallet', 'label_ar': 'محفظة إلكترونية', 'label_en': 'Mobile wallet', 'kind': 'transfer', 'ready': false, 'reason': 'disabled'},
      ],
    };

Map<String, dynamic> a2dDeviceSettings() => {
      'max_devices': 2,
      'device_switch_days': 30,
      'max_monthly_view': 500,
      'allow_resubscribe': true,
    };

Map<String, dynamic> a2dParentLinkSettings() => {
      'mode': 'easy',
      'code_ttl_minutes': 30,
      'advanced': {
        'fields': [
          {'key': 'national_id', 'label_ar': 'رقم الهوية', 'label_en': 'ID number', 'type': 'text', 'required': true},
        ],
        'documents': [
          {'key': 'family_card', 'label_ar': 'كرت العائلة', 'label_en': 'Family card', 'required': true},
        ],
      },
      'external': {
        'provider_name': 'خدمة التحقق',
        'url': 'https://verify.example.test/link',
        'method': 'POST',
        'auth_type': 'header',
        'auth_header': 'X-API-Key',
        'timeout_seconds': 10,
        'body_template': {'student': '{{student_id}}'},
        'success_path': 'verified',
        'success_value': 'true',
        'fields': [],
        'secret_set': true,
      },
    };

Map<String, dynamic> a2dStudySettings() => {
      'signup_step': true,
      'home_prompt': true,
      'required': ['track', 'governorate'],
    };

/// Every route the four pages read.
Map<String, FakeHandler> a2dRoutes() => {
      'GET /api/v1/admin/platform-settings': (_) => a2dPlatformSettings(),
      'PUT /api/v1/admin/platform-settings': (o) => {...a2dPlatformSettings(), ...(o.data as Map).cast<String, dynamic>()},
      'GET /api/v1/admin/settings': (_) => a2dDeviceSettings(),
      'PUT /api/v1/admin/settings': (o) => {...a2dDeviceSettings(), ...(o.data as Map).cast<String, dynamic>()},
      'GET /api/v1/admin/parent-link/settings': (_) => a2dParentLinkSettings(),
      'GET /api/v1/admin/study-profile/settings': (_) => a2dStudySettings(),
      'GET /api/v1/governance/audit-log': (_) => {'items': <Object>[], 'next_cursor': null},
    };

/// Plugs [routes] into the app's Dio for one test.
FakeApi a2dInstall([Map<String, FakeHandler>? routes]) {
  AppTime.configurePlatform(zone: 'Asia/Riyadh', timeFormat: '12h');
  final fake = FakeApi(routes ?? a2dRoutes(), latency: const Duration(milliseconds: 10))..install();
  ApiClient.instance; // the client exists before the page asks
  return fake;
}
