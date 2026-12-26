// The sign-up form's first screen asks what the server requires (UserRegisterStep1: name, e-mail, password; a date of birth when the study step's settings require it) and the mobile number, the main identity in Saudi Arabia (QA29 D18). The rest is under
// "More details (optional)". A sign-up without a date of birth goes through and sends none.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/providers.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/auth/auth_widgets.dart';
import 'package:flutter_education_app/features/auth/register_screen.dart';
import 'package:flutter_education_app/features/auth/signup_photo.dart';
import 'package:flutter_education_app/features/auth/verify_way.dart' show VerifyWayPicker;
import 'package:flutter_education_app/features/auth/world_phone_field.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../ui/layout_harness.dart';

void main() {
  late StorageService storage;
  late FakeApi api;
  Map<String, dynamic> policy = {};
  Object? sent;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    storage = await StorageService.getInstance();
    api = FakeApi({
      'GET /api/v1/auth/policy': (_) => policy,
      'GET /api/v1/app-content/legal/terms': (_) => {
            'sections': [
              {'id': 1, 'title': 'Terms', 'body': 'Be kind.', 'icon_name': 'gavel', 'order': 1},
            ],
          },
      'POST /api/v1/auth/register': (o) {
        sent = o.data;
        return const FakeResponse(400, {'detail': 'stop here'});
      },
    }, latency: const Duration(milliseconds: 5), fallback: (_) => const <String, dynamic>{})
      ..install();
  });
  tearDownAll(() => api.uninstall());
  setUp(() => AppConfig.lang = 'en');

  Widget page(String role) =>
      MultiProvider(providers: appProviders(storage: storage, api: ApiClient()), child: RegisterScreen(initialRole: role));

  Future<void> show(WidgetTester t, String role, {List<String> ways = const ['email'], List<String> required = const [], bool step = true}) async {
    policy = {
      'verify_ways': ways,
      'verification_ways': ways,
      'verification_method': ways.contains('email') ? 'email' : 'phone',
      'study_profile': {'signup_step': step, 'required': required},
    };
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 2600);
    addTearDown(t.view.reset);
    await t.pumpWidget(layoutHost(page(role), scale: 1, scaffold: false));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  for (final role in ['student', 'parent', 'teacher']) {
    testWidgets('$role, verified by e-mail: name, mobile, e-mail and password; the rest is folded, one way to verify is no question', (t) async {
      await show(t, role);
      expect(find.byType(IconPasswordField), findsOneWidget);
      expect(find.byType(WorldPhoneField), findsOneWidget);
      expect(find.text('+966'), findsOneWidget);
      expect(t.getTopLeft(find.byType(WorldPhoneField)).dy, lessThan(t.getTopLeft(find.byType(IconPasswordField)).dy));
      expect(find.byType(AuthDateField), findsNothing);
      expect(find.byType(SignupPhotoField), findsNothing);
      await t.tap(find.byKey(const ValueKey('register.more')));
      await t.pump(const Duration(milliseconds: 600));
      expect(find.byType(WorldPhoneField), findsOneWidget);
      expect(find.byType(VerifyWayPicker), findsNothing);
      expect(find.byType(AuthDateField), findsOneWidget);
      expect(find.byType(SignupPhotoField), role == 'teacher' ? findsNothing : findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 2)); // the opened fields' own calls
    });
  }

  testWidgets('two ways to verify: the choice is asked', (t) async {
    await show(t, 'student', ways: ['email', 'whatsapp']);
    await t.tap(find.byKey(const ValueKey('register.more')));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(VerifyWayPicker), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('a phone way first: the phone is on the first screen', (t) async {
    await show(t, 'student', ways: ['whatsapp']);
    expect(find.byType(WorldPhoneField), findsOneWidget);
    expect(find.byType(AuthDateField), findsNothing);
  });

  testWidgets('a date of birth the study step requires is on the first screen of a student only', (t) async {
    await show(t, 'student', required: ['dob']);
    expect(find.byType(AuthDateField), findsOneWidget);
    await t.pumpWidget(const SizedBox()); // a new page, not the student's one re-used
    await show(t, 'parent', required: ['dob']);
    expect(find.byType(AuthDateField), findsNothing);
    // the parent's gate can switch to a student: the date it then requires must be on screen, not behind the fold
    await t.tap(find.byKey(const ValueKey('register.role.student')));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(AuthDateField), findsOneWidget);
  });

  testWidgets('a sign-up with only the first screen filled is sent, without a date of birth', (t) async {
    sent = null;
    await show(t, 'teacher');
    final fields = find.byType(TextFormField);
    await t.enterText(fields.at(0), 'Fahad Alqahtani');
    await t.enterText(fields.at(1), '512345678');
    await t.enterText(fields.at(2), 'fahad@example.com');
    await t.enterText(fields.at(3), 'Secret1234');
    await t.pump(const Duration(milliseconds: 600));
    await t.enterText(find.byType(TextFormField).at(4), 'Secret1234');
    await t.pump();
    await t.tap(find.byType(Checkbox));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.tap(find.text('su_terms_agree'.tr).last);
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.tap(find.text('auth_create_my_account'.tr));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(sent, isA<Map>());
    expect((sent as Map)['name'], 'Fahad Alqahtani');
    expect((sent as Map)['phone'], '+966512345678');
    expect((sent as Map).containsKey('dob'), isFalse);
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('no overflow: 320 x 640 .. 1400 x 900, ar / en, text 1.3', (t) async {
    policy = {'verify_ways': ['email'], 'verification_method': 'email'};
    await expectNoLayoutErrors(t, () => page('student'));
    await expectNoLayoutErrors(t, () => page('parent'));
  });
}
