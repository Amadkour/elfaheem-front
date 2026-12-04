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

Map<String, FakeHandler> a2iRoutes() => {
      'GET /api/v1/admin/fees': (_) => a2iFees(),
    };

/// Plugs [routes] into the app's Dio for one test.
FakeApi a2iInstall([Map<String, FakeHandler>? routes]) {
  AppTime.configurePlatform(zone: 'Africa/Cairo', timeFormat: '12h');
  final fake = FakeApi(routes ?? a2iRoutes(), latency: const Duration(milliseconds: 10))..install();
  ApiClient.instance; // the client exists before the page asks
  return fake;
}
