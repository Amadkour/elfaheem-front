// v7 review renders of the sign-in / sign-up and public pages (Stu1Auth 002..025, Stu1Public 026..032) at 390x844
// and 1360x900, next to D:/platform/redesign-ref/ref/student/0xx_*.png. Not a CI suite.
//
//   flutter test test/visual/redesign/sa/s7a_auth_golden_test.dart --update-goldens [--plain-name onboard]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/providers.dart';
import 'package:flutter_education_app/features/auth/account_approval_page.dart';
import 'package:flutter_education_app/features/auth/account_fee_page.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart' show UserModel;
import 'package:flutter_education_app/features/auth/biometric.dart';
import 'package:flutter_education_app/features/auth/username_confirm.dart';
import 'package:flutter_education_app/features/auth/verify_way.dart';
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/features/parent/pa_kit.dart' show PaKidAvatar;
import 'package:flutter_education_app/features/parent/signup/pa_child_api.dart';
import 'package:flutter_education_app/features/parent/signup/pa_child_code_page.dart';
import 'package:flutter_education_app/features/profile/change_password_widget.dart';
import 'package:flutter_education_app/features/profile/study_profile/study_profile_model.dart';
import 'package:flutter_education_app/features/profile/study_profile/study_profile_pages.dart';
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

Widget _join(JoinStep step, {String role = 'student', bool linked = false}) {
  final parent = role == 'parent';
  final d = JoinDraft(role: role, country: 'EG', delivery: parent ? 'in_person' : null, stageId: 3, gradeId: 32, gender: role == 'student' ? 'f' : null);
  return JoinFlowView(
    step: step,
    draft: d,
    gate: parent,
    linked: linked ? (avatar: const PaKidAvatar(id: 1, name: 'ريم أحمد', size: AppSpace.xxxl), name: 'ريم أحمد', grade: 'الثاني الثانوي') : null,
    onToday: linked ? () {} : null,
    onSecondary: linked ? null : () {},
    onSkip: () {},
    countries: [
      const EduCountry(code: 'EG', nameAr: 'مصر', nameEn: 'Egypt'),
      if (parent) ...const [
        EduCountry(code: 'KW', nameAr: 'الكويت', nameEn: 'Kuwait'),
        EduCountry(code: 'AE', nameAr: 'الإمارات', nameEn: 'UAE'),
      ],
    ],
    catalog: _catalog,
    onEdit: (f) => f(),
    onBack: () {},
    onNext: () {},
    onLogin: () {},
    onLanguage: () {},
    loadAreas: (_) async => const [],
    address: TextEditingController(),
    name: TextEditingController(text: parent ? 'أحمد سمير' : 'فيصل'),
    phone: TextEditingController(text: '+201012345678'),
    childCode: TextEditingController(text: parent ? 'K7Q29XM' : ''),
  );
}

/// What the next screen reads (a test sets it, the routes below answer with it).
Map<String, dynamic> _policy = _smsOnly;
const _smsOnly = {'login_identifier': 'either', 'verification_method': 'phone', 'verify_ways': ['sms']};
const _threeWays = {
  'login_identifier': 'either',
  'verification_method': 'phone',
  'verification_ways': ['sms', 'whatsapp', 'email'],
  'whatsapp_delivery': 'link',
};
Map<String, dynamic> _fee = _feeBase;
const _feeBase = <String, dynamic>{
  'due': true,
  'amount': 150,
  'currency': 'EGP',
  'role': 'teacher',
  'methods': [
    {'id': 'paymob', 'kind': 'card', 'label_ar': 'بطاقة بنكية', 'label_en': 'Card'},
    {'id': 'instapay', 'kind': 'transfer', 'label_ar': 'إنستاباي', 'label_en': 'InstaPay'},
    {'id': 'bank_transfer', 'kind': 'transfer', 'label_ar': 'تحويل بنكي', 'label_en': 'Bank transfer'},
  ],
};
Map<String, dynamic> _approval = const {'state': 'pending', 'mode': 'approval'};

const _studyStages = [
  {
    'id': 3,
    'key': 'secondary',
    'name_ar': 'ثانوي',
    'name_en': 'Secondary',
    'grades': [
      {
        'id': 32,
        'key': 'g2',
        'name_ar': 'الثاني الثانوي',
        'name_en': 'Year 2',
        'number': 2,
        'tracks': [
          {'key': 'science', 'name_ar': 'علمي علوم', 'name_en': 'Science'},
          {'key': 'math', 'name_ar': 'علمي رياضة', 'name_en': 'Maths'},
          {'key': 'literary', 'name_ar': 'أدبي', 'name_en': 'Literary'},
        ],
      },
    ],
  },
];

Future<void> _settle(WidgetTester tester, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  late FakeApi api;
  setUpAll(() async {
    _storage = await kitGoldenSetUp();
    mockRequestPlugins();
    api = FakeApi({
      'POST /api/v1/auth/login': (_) => throw const ApiException(statusCode: 401, message: 'الهاتف أو كلمة المرور غير صحيحة، حاول مرة أخرى.'),
      'GET /api/v1/auth/policy': (_) => _policy,
      'GET /api/v1/auth/me': (_) => {
            'created_at': '2026-11-22T09:00:00',
            'account_approval': _approval,
          },
      'GET /api/v1/edu/catalog': (_) => {'country': 'EG', 'stages': _studyStages},
      'GET /api/v1/categories': (_) => {
            'items': [
              for (final (i, n) in const ['الرياضيات', 'الفيزياء', 'الكيمياء', 'اللغة الإنجليزية', 'الأحياء', 'البرمجة'].indexed)
                {'id': i + 1, 'name_ar': n, 'name_en': n},
            ],
          },
      'POST /api/v1/auth/phone-link/start': (_) => {
            'token': 't',
            'methods': ['whatsapp'],
            'whatsapp': {'url': 'https://wa.me/201000000000?text=nb-482917'},
          },
      'GET /api/v1/app-content/legal/terms': (_) => {
            'title': 'الشروط',
            'sections': [
              {'icon_name': 'person', 'title': 'حسابك لك وحدك', 'body': 'لا تشاركه مع أحد، ونحميه من أي دخول غريب.'},
              {'icon_name': 'school', 'title': 'الدروس للاستخدام الشخصي', 'body': 'يُمنع تصويرها أو نشرها.'},
              {'icon_name': 'payment', 'title': 'الدفع والاسترجاع', 'body': 'تسترجع مبلغك خلال سبعة أيام إن لم تبدأ الدورة.'},
              {'icon_name': 'shield', 'title': 'بياناتك محفوظة', 'body': 'لا نشاركها مع أي جهة دون إذنك.'},
            ],
          },
      'GET /api/v1/account-fee': (_) => _fee,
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

  testWidgets('parent done, linked', (tester) async {
    await kitRender(tester, 'pa_join_linked', () => _join(JoinStep.confirm, role: 'parent', linked: true),
        storage: _storage, modes: const [false], langs: const ['ar'], grow: false);
  });

  testWidgets('parent gate: register, fee, code', (tester) async {
    await kitRender(tester, 'pa_register', () => _providers(const RegisterScreen(initialRole: 'parent')),
        storage: _storage, modes: const [false], langs: const ['ar']);
    _fee = {..._feeBase, 'role': 'parent'};
    await kitRender(tester, 'pa_fee', () => _providers(const AccountFeePage()), storage: _storage, modes: const [false], langs: const ['ar']);
    _fee = {
      ..._feeBase,
      'role': 'parent',
      'payment': {'status': 'review', 'method': 'bank_transfer', 'created_at': '2026-11-24T09:00:00'},
      'transfer_details': {'account_name': 'NextBrain', 'bank_name': 'البنك الأهلي المصري', 'iban': 'EG00 0000 0000 0000 0000 0000'},
    };
    await kitRender(tester, 'pa_fee_pending', () => _providers(const AccountFeePage()),
        storage: _storage, modes: const [false], langs: const ['ar']);
    _fee = _feeBase;
    await kitRender(
        tester,
        'pa_code_new',
        () => _providers(const ParentChildCodePage(
            parentName: 'أحمد',
            code: PaLoginCode(code: '482917', display: '482 917', ttlSeconds: 172800),
            child: PaCreatedChild(id: 2, name: 'فيصل أحمد', firstName: 'فيصل', gradeAr: 'الثاني الثانوي', gradeEn: 'Year 2'))),
        storage: _storage,
        modes: const [false],
        langs: const ['ar']);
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
        storage: _storage, modes: const [false], langs: const ['ar'], grow: false, act: (tester) async {
      await tester.enterText(find.byType(TextField).first, '528');
    });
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

  testWidgets('login bio', (tester) async {
    BiometricAuth.instance.debugSet(
        supported: true,
        record: const BiometricRecord(
            userId: 7, credentialId: 'c', seed: 's', name: 'فيصل أحمد', identifier: '@faisal.ahmed'));
    await kitRender(tester, 's7a_login_bio', () => _providers(const LoginScreen()),
        storage: _storage, modes: const [false], langs: const ['ar'], grow: false);
    BiometricAuth.instance.debugReset();
  });

  testWidgets('register filled', (tester) async {
    await kitRender(tester, 's7a_register_filled', () => _providers(const RegisterScreen(initialRole: 'student')),
        storage: _storage, modes: const [false], langs: const ['ar'], act: (tester) async {
      await tester.enterText(find.byType(TextField).at(0), 'فيصل أحمد');
      final pass = find.byWidgetPredicate((w) => w is TextField && w.obscureText);
      await tester.ensureVisible(pass.first);
      await tester.enterText(pass.first, 'Faisal2026');
      await _settle(tester, 5);
    });
  });

  testWidgets('terms sheet', (tester) async {
    await kitRender(tester, 's7a_terms', () => _providers(const RegisterScreen(initialRole: 'student')),
        storage: _storage, modes: const [false], langs: const ['ar'], grow: false, root: true, act: (tester) async {
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await _settle(tester);
    });
  });

  testWidgets('study', (tester) async {
    await kitRender(
        tester,
        's7a_study',
        () => _providers(StudyProfileStepPage(
              initial: const StudyProfile(
                  stage: 'secondary', grade: 2, track: 'math', countryCode: 'EG', stageId: 3, gradeId: 32, interestIds: [1, 4]),
              settings: const StudySettings(),
              busy: ValueNotifier(false),
              onSubmit: (_) async {},
            )),
        storage: _storage,
        modes: const [false],
        langs: const ['ar'],
        grow: false);
  });

  testWidgets('verify ways', (tester) async {
    _policy = _threeWays;
    Widget page(VerifyWay way) => _providers(OtpVerificationScreen(
        email: 'faisal@example.com',
        phoneNumber: '+20 10•• ••• 567',
        role: 'student',
        flow: OtpFlowEnum.registration,
        initialWay: way,
        channels: const ['phone', 'email']));
    await kitRender(tester, 's7a_verify_code', () => page(VerifyWay.sms),
        storage: _storage, modes: const [false], langs: const ['ar'], grow: false, act: (tester) async {
      for (final (i, d) in const ['5', '2', '8'].indexed) {
        await tester.enterText(find.byType(TextField).at(i), d);
        await tester.pump(const Duration(milliseconds: 50));
      }
    });
    debugVerifyQr = true;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/url_launcher'), (_) async => false);
    await kitRender(tester, 's7a_verify_link', () => page(VerifyWay.whatsapp),
        storage: _storage, modes: const [false], langs: const ['ar'], grow: false, act: _settle);
    debugVerifyQr = null;
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    _policy = _smsOnly;
  });

  testWidgets('username', (tester) async {
    await kitRender(
        tester,
        's7a_username',
        () => _providers(Builder(
            builder: (context) => Center(
                child: TextButton(
                    onPressed: () => showUsernameConfirmSheet(context,
                        user: UserModel.fromJson(const {'id': 7, 'name': 'فيصل', 'gmail': 'f@example.com', 'role': 'student', 'username': 'faisal.ahmed'})),
                    child: const Text('open'))))),
        storage: _storage,
        modes: const [false],
        langs: const ['ar'],
        grow: false,
        root: true, act: (tester) async {
      await tester.tap(find.text('open'));
      await _settle(tester);
    });
  });

  testWidgets('new password', (tester) async {
    await kitRender(tester, 's7a_newpw',
        () => _providers(const ChangePasswordScreen(fromProfile: false, email: 'f@example.com', code: '1')),
        storage: _storage, modes: const [false], langs: const ['ar'], grow: false, act: (tester) async {
      await tester.enterText(find.byType(TextField).first, 'Faisal2026');
    });
  });

  testWidgets('rejected', (tester) async {
    _approval = const {
      'state': 'rejected',
      'mode': 'approval',
      'reason': 'اكتب اسمك الثلاثي كاملًا.',
      'decided_at': '2026-11-23T09:00:00',
      'can_resubmit': true,
    };
    await kitRender(tester, 's7a_rejected', () => _providers(const AccountApprovalPage()),
        storage: _storage, modes: const [false], langs: const ['ar'], grow: false);
    _approval = const {'state': 'pending', 'mode': 'approval'};
  });

  testWidgets('guest picked and its subject sheet', (tester) async {
    Widget page() => _providers(GuestSearchScreen(
        loadOptions: () async => _subjects,
        loadMatch: ({int? subject, int? level, required String mode}) async => const LandingCount(courses: 24, teachers: 4)));
    Future<void> open(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('guest_search.subject')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('guest_search.subject.1')));
      await _settle(tester, 4);
    }

    await kitRender(tester, 's7a_subject_sheet', page,
        storage: _storage, modes: const [false], langs: const ['ar'], grow: false, root: true, act: open);
    await kitRender(tester, 's7a_guest_picked', page,
        storage: _storage, modes: const [false], langs: const ['ar'], grow: false, act: (tester) async {
      await open(tester);
      await tester.tap(find.byKey(const ValueKey('guest_search.subject_done')));
      await _settle(tester);
    });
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
