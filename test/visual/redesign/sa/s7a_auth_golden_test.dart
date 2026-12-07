// v7 review renders of the sign-in / sign-up and public pages (Stu1Auth 002..025, Stu1Public 026..032) at 390x844
// and 1360x900, next to D:/platform/redesign-ref/ref/student/0xx_*.png. Not a CI suite.
//
//   flutter test test/visual/redesign/sa/s7a_auth_golden_test.dart --update-goldens [--plain-name onboard]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/providers.dart';
import 'package:flutter_education_app/features/auth/account_approval_page.dart';
import 'package:flutter_education_app/features/auth/account_fee_page.dart';
import 'package:flutter_education_app/features/auth/forget_screen.dart';
import 'package:flutter_education_app/features/auth/login_screen.dart';
import 'package:flutter_education_app/features/auth/register_screen.dart';
import 'package:flutter_education_app/features/auth/mfa_verify_screen.dart';
import 'package:flutter_education_app/features/auth/verified_screen.dart';
import 'package:flutter_education_app/features/onboarding/guest_search_screen.dart';
import 'package:flutter_education_app/core/edu/edu_catalog.dart';
import 'package:flutter_education_app/core/edu/edu_countries.dart';
import 'package:flutter_education_app/features/onboarding/join/join_draft.dart';
import 'package:flutter_education_app/features/onboarding/join/join_steps.dart';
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

final _catalog = EduCountryCatalog.fromJson({
  'country': 'SA',
  'stages': [
    for (final (i, ar, en) in const [(1, 'ابتدائي', 'Primary'), (2, 'متوسط', 'Middle'), (3, 'ثانوي', 'Secondary')])
      {
        'id': i,
        'key': 's$i',
        'name_ar': ar,
        'name_en': en,
        'grades': [
          for (final (g, gar, gen) in const [(1, 'الأول', 'Year 1'), (2, 'الثاني', 'Year 2'), (3, 'الثالث', 'Year 3')])
            {'id': i * 10 + g, 'key': 'g$g', 'name_ar': '$gar $ar', 'name_en': gen, 'number': g},
        ],
      },
  ],
});

Widget _join(JoinStep step, {String role = 'student'}) {
  final d = JoinDraft(role: role, country: 'SA', stageId: 3, gradeId: 32, gender: role == 'student' ? 'f' : null);
  return JoinFlowView(
    step: step,
    draft: d,
    countries: const [EduCountry(code: 'SA', nameAr: 'السعودية', nameEn: 'Saudi Arabia')],
    catalog: _catalog,
    onEdit: (f) => f(),
    onBack: () {},
    onNext: () {},
    onLogin: () {},
    onLanguage: () {},
    loadAreas: (_) async => const [],
    address: TextEditingController(),
    name: TextEditingController(text: 'فيصل'),
    phone: TextEditingController(text: '+966551234567'),
    childCode: TextEditingController(),
  );
}

void main() {
  late FakeApi api;
  setUpAll(() async {
    _storage = await kitGoldenSetUp();
    mockRequestPlugins();
    api = FakeApi({
      'POST /api/v1/auth/login': (_) => throw const ApiException(statusCode: 401, message: 'الجوال أو كلمة المرور غلط، جرّب مرة ثانية.'),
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
    for (final st in const [JoinStep.role, JoinStep.levels, JoinStep.contact, JoinStep.confirm]) {
      await kitRender(tester, 's7a_join_${st.name}', () => _join(st),
          storage: _storage, modes: const [false], langs: st == JoinStep.role ? const ['ar', 'en'] : const ['ar'], grow: false);
    }
    // the parent's design (Pa2Gate) has its own "how you study" page
    for (final st in const [JoinStep.role, JoinStep.levels, JoinStep.delivery, JoinStep.contact, JoinStep.confirm]) {
      await kitRender(tester, 'pa_join_${st.name}', () => _join(st, role: 'parent'),
          storage: _storage, modes: const [false], langs: const ['ar'], grow: false);
    }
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

  testWidgets('login', (tester) async {
    await kitRender(tester, 's7a_login', () => _providers(const LoginScreen()),
        storage: _storage, modes: const [false], grow: false);
  });

  testWidgets('forgot', (tester) async {
    await kitRender(tester, 's7a_forgot', () => _providers(const ForgetScreen()),
        storage: _storage, modes: const [false], langs: const ['ar'], grow: false);
  });

  testWidgets('register', (tester) async {
    await kitRender(tester, 's7a_register', () => _providers(const RegisterScreen()),
        storage: _storage, modes: const [false], langs: const ['ar'], grow: false);
  });

  testWidgets('login error', (tester) async {
    await kitRender(tester, 's7a_login_error', () => _providers(const LoginScreen()),
        storage: _storage, modes: const [false], langs: const ['ar'], grow: false, act: (tester) async {
      await tester.enterText(find.byType(TextField).at(0), '0551234567');
      await tester.enterText(find.byType(TextField).at(1), 'password123');
      await tester.tap(find.text('sa_login_enter'.tr));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    });
  });
}
