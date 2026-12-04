// v7 review renders of the sign-in / sign-up and public pages (Stu1Auth 002..025, Stu1Public 026..032) at 390x844
// and 1360x900, next to D:/platform/redesign-ref/ref/student/0xx_*.png. Not a CI suite.
//
//   flutter test test/visual/redesign/sa/s7a_auth_golden_test.dart --update-goldens [--plain-name onboard]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/providers.dart';
import 'package:flutter_education_app/features/auth/account_approval_page.dart';
import 'package:flutter_education_app/features/auth/account_fee_page.dart';
import 'package:flutter_education_app/features/auth/mfa_verify_screen.dart';
import 'package:flutter_education_app/features/auth/verified_screen.dart';
import 'package:flutter_education_app/features/onboarding/guest_search_screen.dart';
import 'package:flutter_education_app/features/onboarding/join/join_flow_screen.dart';
import 'package:flutter_education_app/features/onboarding/landing_api.dart';
import 'package:flutter_education_app/features/onboarding/onboarding_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../support/fake_api.dart';
import '../kit_golden_harness.dart';

late StorageService _storage;

Widget _providers(Widget child) =>
    MultiProvider(providers: appProviders(storage: _storage, api: ApiClient()), child: child);

const _subjects = [
  LandingSubject(id: 1, nameAr: 'الرياضيات', nameEn: 'Maths', courses: 24, levels: [
    LandingLevel(id: 11, nameAr: 'الثاني ثانوي', nameEn: 'Grade 11', courses: 9),
    LandingLevel(id: 12, nameAr: 'الثالث ثانوي', nameEn: 'Grade 12', courses: 7),
  ]),
  LandingSubject(id: 2, nameAr: 'الفيزياء', nameEn: 'Physics', courses: 12),
  LandingSubject(id: 3, nameAr: 'الكيمياء', nameEn: 'Chemistry', courses: 10),
  LandingSubject(id: 4, nameAr: 'اللغة الإنجليزية', nameEn: 'English', courses: 18),
  LandingSubject(id: 5, nameAr: 'اللغة العربية', nameEn: 'Arabic', courses: 15),
  LandingSubject(id: 6, nameAr: 'الأحياء', nameEn: 'Biology', courses: 8),
];

void main() {
  late FakeApi api;
  setUpAll(() async {
    _storage = await kitGoldenSetUp();
    mockRequestPlugins();
    api = FakeApi({
      'GET /api/v1/auth/policy': (_) => {'login_identifier': 'either', 'verification_method': 'phone', 'verify_ways': ['sms']},
      'GET /api/v1/auth/me': (_) => {
            'account_approval': {'state': 'pending', 'mode': 'approval'},
          },
      'GET /api/v1/account-fee': (_) => {
            'due': true,
            'amount': 150,
            'currency': 'EGP',
            'methods': [
              {'id': 'card', 'kind': 'card', 'label_ar': 'بطاقة', 'label_en': 'Card'},
              {'id': 'wallet', 'kind': 'transfer', 'label_ar': 'محفظة', 'label_en': 'Wallet'},
              {'id': 'bank', 'kind': 'transfer', 'label_ar': 'تحويل بنكي', 'label_en': 'Bank transfer'},
            ],
          },
    }, fallback: (_) => const <String, dynamic>{})
      ..install();
  });
  tearDownAll(() => api.uninstall());

  testWidgets('onboard', (tester) async {
    await kitRender(tester, 's7a_onboard', () => OnboardingScreen(onFinish: () {}, onLanguage: (_) {}),
        storage: _storage, modes: const [false], grow: false);
  });

  testWidgets('guestsearch', (tester) async {
    await kitRender(
        tester,
        's7a_guestsearch',
        () => _providers(GuestSearchScreen(
              loadOptions: () async => _subjects,
              loadMatch: ({int? subject, int? level, required String mode}) async =>
                  const LandingCount(courses: 9, teachers: 4),
            )),
        storage: _storage,
        modes: const [false],
        langs: const ['ar'],
        grow: false);
  });

  testWidgets('join', (tester) async {
    await kitRender(tester, 's7a_join', () => _providers(const JoinFlowScreen(role: 'student')),
        storage: _storage, modes: const [false], langs: const ['ar'], grow: false);
  });

  testWidgets('verify', (tester) async {
    await kitRender(
        tester,
        's7a_verify',
        () => _providers(const OtpVerificationScreen(
            email: 'faisal@example.com', phoneNumber: '+966 5•• ••• 567', role: 'student', flow: OtpFlowEnum.registration,
            channels: ['sms'])),
        storage: _storage,
        modes: const [false],
        langs: const ['ar'],
        grow: false);
  });

  testWidgets('mfa', (tester) async {
    await kitRender(tester, 's7a_mfa', () => _providers(const MfaVerifyScreen()),
        storage: _storage, modes: const [false], langs: const ['ar'], grow: false);
  });

  testWidgets('approval', (tester) async {
    await kitRender(tester, 's7a_approval', () => _providers(const AccountApprovalPage()),
        storage: _storage, modes: const [false], langs: const ['ar'], grow: false);
  });

  testWidgets('fee', (tester) async {
    await kitRender(tester, 's7a_fee', () => _providers(const AccountFeePage()),
        storage: _storage, modes: const [false], langs: const ['ar'], grow: false);
  });
}
