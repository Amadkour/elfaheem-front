// Review renders of the P6 guest / discover states that had no golden: the locked tab (gate, Stu1Public 028) and the
// signed-out share link (029), beside D:/platform/redesign-ref/ref/student/028_*, 029_*. Not a CI suite.
//
//   flutter test test/visual/redesign/p6/p6_guest_golden_test.dart --update-goldens [--plain-name gate]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppArea;
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/guest/sa_hero_page.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/share/share_link_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_api.dart';
import '../kit_golden_harness.dart';

late StorageService _storage;

const _light = [false];

void main() {
  late FakeApi fake;

  setUpAll(() async => _storage = await kitGoldenSetUp());

  setUp(() {
    mockRequestPlugins();
    fake = FakeApi({}, latency: Duration.zero);
    fake.install();
  });

  tearDown(() => fake.uninstall());

  testWidgets('gate', (t) async {
    GuestState.instance.start();
    addTearDown(GuestState.instance.stop);
    await kitRender(
      t,
      'p6_gate',
      () => const GuestGate(icon: Icons.menu_book_rounded, messageKey: 'guest_locked_my_courses', child: SizedBox()),
      storage: _storage,
      modes: _light,
      scaffold: false,
      act: (t) async {},
    );
  });

  testWidgets('share', (t) async {
    await kitRender(
      t,
      'p6_share',
      () => SaHeroPage(
        area: AppArea.learn,
        kicker: 'sa_share_kicker'.tr,
        title: 'الرياضيات ٢ ثانوي',
        subtitle: 'أ. ماجد الشهري',
        child: ShareLinkPreviewView(
        kind: 'course',
        showHeading: false,
        shareUrl: 'https://alfheemacademy.com/c/math-2',
        icon: Icons.menu_book_rounded,
        isPublic: true,
        title: 'الرياضيات ٢ ثانوي',
        subtitle: 'أ. ماجد الشهري',
        price: '199 SAR',
        outcomes: const ['تفهم الدوال وتمثّلها بيانيًا', 'تحل المعادلات الأسية', 'تتدرّب على أسئلة التحصيلي'],
        onSignIn: () {},
        onRegister: () {},
      )),
      storage: _storage,
      modes: _light,
      scaffold: false,
    );
  });
}
