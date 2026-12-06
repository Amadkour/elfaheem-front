// VISUAL review renders of the redesigned T2 teacher pages (Tea2Analysis, Tea2Money, Tea2Account devices,
// Tea2Certs, Tea2Teach): 390x844 and 1360x900, Arabic and English, light, CAST demo data
// (test/support/redesign/t2_fakes.dart). Compared by eye with D:/platform/redesign-ref/ref/teacher/*.png. Not a CI
// suite.
//
//   flutter test test/visual/redesign/t2/t2_screens_golden_test.dart --update-goldens [--plain-name payouts]
@Tags(['visual'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_education_app/config/app_config.dart' show translation;
import 'package:flutter_education_app/design/app_kit.dart' show AppButton;
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/ads/ads_pages.dart';
import 'package:flutter_education_app/features/analytics/teacher/flags/teacher_read_flags_screen.dart';
import 'package:flutter_education_app/features/certificates/certificate_requests_screen.dart';
import 'package:flutter_education_app/features/certificates/designer/certificate_designs_screen.dart';
import 'package:flutter_education_app/features/profile/teacher/payout/teacher_payouts_screen.dart';
import 'package:flutter_education_app/features/profile/teacher/switch_device_requests/teacher_device_requests_provider.dart';
import 'package:flutter_education_app/features/profile/teacher/switch_device_requests/teacher_device_requests_screen.dart';
import 'package:flutter_education_app/features/quran/quran_teacher_hub.dart';
import 'package:flutter_education_app/features/store/manage/store_manage_pages.dart';
import 'package:flutter_education_app/features/teachers/teacher_onboarding.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../support/fake_api.dart';
import '../../../support/redesign/t2_fakes.dart';
import '../../../ui/teachers_models_test.dart' show packageJson, profileJson;
import '../kit_golden_harness.dart';

Map<String, FakeHandler> _extra() => {
      'GET /api/v1/me/teacher-profile': (_) => {...profileJson(), 'name': 'أ. ماجد الشهري', 'subjects': ['tahsili', 'qudurat']},
      'GET /api/v1/me/packages': (_) => [packageJson(), packageJson(seatsTaken: 10, overbook: 'none')],
      'GET /api/v1/me/quran/teacher-profile': (_) => {
            'user_id': 7,
            'name': 'أ. ماجد الشهري',
            'gender': 'm',
            'status': 'published',
            'courses': [
              {'id': 24, 'name_ar': 'حلقة الفجر', 'name_en': 'Dawn circle', 'fees': 100, 'currency': 'SAR', 'delivery_mode': 'online'},
              {'id': 25, 'name_ar': 'تثبيت جزء عم', 'name_en': 'Juz Amma revision', 'fees': 80, 'currency': 'SAR', 'delivery_mode': 'online'},
            ],
          },
      'GET /api/v1/quran/meta': (_) => {'surahs': <dynamic>[], 'juz': <dynamic>[], 'total_ayahs': 6236},
      'GET /api/v1/edu/countries': (_) => <dynamic>[],
      // the certificates hero's issued figures
      'GET /api/v1/certificate-issuing/batches': (_) => {
            'items': [
              {'id': 21, 'status': 'done', 'total': 30, 'done': 30, 'created_at': DateTime.now().toUtc().toIso8601String()},
              {'id': 22, 'status': 'done', 'total': 18, 'done': 18, 'created_at': '2026-01-05T08:00:00Z'},
            ],
            'total': 2,
            'page': 1,
          },
    };

void main() {
  late StorageService storage;
  setUp(() async {
    storage = await kitGoldenSetUp();
    // the strings of T7 (certificates), until the lead folds the sidecar into translation.json
    translation.addAll(jsonDecode(File('docs/v11-home/strings/new_t7.json').readAsStringSync()) as Map<String, dynamic>);
  });

  Future<void> render(WidgetTester tester, String name, Widget Function() build,
      {bool grow = true, Future<void> Function(WidgetTester tester)? act, Map<String, FakeHandler>? routes}) async {
    await t2SetUp(t2Api(extra: {..._extra(), ...?routes}));
    await kitRender(
      tester,
      't2/$name',
      () => ChangeNotifierProvider<TeacherDeviceRequestsProvider>(create: (_) => TeacherDeviceRequestsProvider(), child: build()),
      storage: storage,
      modes: const [false],
      scaffold: false,
      grow: grow,
      act: act,
      root: routes != null,
    );
  }

  testWidgets('t2 flags', (t) => render(t, 'flags', () => const TeacherReadFlagsScreen(courseId: 41, courseTitle: 'الرياضيات ٣ ث، أ')));
  testWidgets('t2 payouts', (t) => render(t, 'payouts', () => const TeacherPayoutsScreen()));
  // the two sheets of the earnings page (Tea2Money withdraw / addacc), at the screen's size
  Future<void> tap(WidgetTester t, String key) async {
    // pressed in code: the button may sit below the fold of the fixed-size window
    unawaited(Future.sync(t.widget<AppButton>(find.byKey(ValueKey(key))).onPressed!));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.pump();
  }

  testWidgets('t2 withdraw sheet',
      (t) => render(t, 'withdraw', () => const TeacherPayoutsScreen(), grow: false, routes: _sheetRoutes(), act: (t) => tap(t, 'teacher_payouts.request')));
  testWidgets('t2 add account sheet',
      (t) => render(t, 'addacc', () => const TeacherPayoutsScreen(), grow: false, routes: _sheetRoutes(), act: (t) => tap(t, 'teacher_payouts.add_account')));
  testWidgets('t2 devices', (t) => render(t, 'devices', () => const TeacherDeviceRequestsScreen()));
  testWidgets('t2 cert requests', (t) => render(t, 'cert_requests', () => const CertificateRequestsScreen()));
  testWidgets('t2 cert designs', (t) => render(t, 'cert_designs', () => const CertificateDesignsScreen()));
  testWidgets('t2 ads', (t) => render(t, 'ads', () => const TeacherAdsPage()));
  // the new-ad side sheet (Tea2Money adnew), over the ads page at the screen's size
  testWidgets('t2 ad new',
      (t) => render(t, 'adnew', () => const TeacherAdsPage(), grow: false, routes: {'GET /api/v1/teacher/ads/quote': (_) => {'cost': 210, 'days': 14}, 'GET /api/v1/ads/course-options': (_) => {'items': [{'id': 41, 'title': 'تحصيلي رياضيات'}]}}, act: (t) => tap(t, 'teacher_ads.new')));
  testWidgets('t2 store', (t) => render(t, 'store', () => const StoreManagePage()));
  testWidgets('t2 teach hub', (t) => render(t, 'teach_hub', () => const TeacherHubPage()));
  testWidgets('t2 quran', (t) => render(t, 'quran', () => const QuranTeacherHubPage()));
}

/// The sheets' page: no request in flight (Request opens) and accounts in the teacher's own currency.
Map<String, FakeHandler> _sheetRoutes() {
  final st = t2PayoutStatus();
  return {
    'GET /api/v1/teacher/payout/status': (_) => {
          ...st,
          'accounts': [
            for (final a in st['accounts'] as List) {...a as Map<String, dynamic>, 'currency': 'EGP'},
          ],
        },
    'GET /api/v1/teacher/withdrawals': (_) => {
          'items': [
            for (final w in t2Withdrawals()['items'] as List)
              if ((w as Map)['status'] == 'paid') w,
          ],
        },
  };
}
