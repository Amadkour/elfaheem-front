// Review renders of the pages that wore only a plain top bar and now carry an area hero (sweep/pa), over FakeApi,
// 390x844 and 1360x900, Arabic, light. Not a CI suite.
//
//   flutter test test/visual/redesign/plainbar_golden_test.dart --update-goldens [--dart-define=PAGE=about,sources]
@Tags(['visual'])
library;


import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/core/providers.dart';
import 'package:flutter_education_app/features/admin/help/admin_help_api.dart';
import 'package:flutter_education_app/features/admin/help/admin_help_page.dart';
import 'package:flutter_education_app/features/games/paths/quran_path_page.dart';
import 'package:flutter_education_app/features/hubs/sources_page.dart';
import 'package:flutter_education_app/features/live/meeting_recording_sheets.dart';
import 'package:flutter_education_app/features/profile/about/about_and_terms_screen.dart';
import 'package:flutter_education_app/features/profile/compalints/complaint_provider.dart';
import 'package:flutter_education_app/features/profile/compalints/complaints_screen.dart';
import 'package:flutter_education_app/features/profile/private/quran_settings_page.dart';
import 'package:flutter_education_app/features/rag/admin/rag_feedback_review.dart';
import 'package:flutter_education_app/features/rag/rag_learning_page.dart';
import 'package:flutter_education_app/features/rag/rag_library_screen.dart';
import 'package:flutter_education_app/main.dart' show navigatorKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../support/fake_api.dart';
import 'kit_golden_harness.dart';

late StorageService _storage;

const _admin = {'admin_help', 'help_flow', 'rag_learning', 'rag_feedback', 'rag_library'};

Widget? _page(String id) => switch (id) {
      'about' => const AboutScreen(),
      'sources' => const SourcesPage(),
      'quran_settings' => const QuranSettingsPage(),
      'paths' => const LearningPathsPage(showNahw: true),
      'drives' => const CloudDrivesPage(),
      'complaints' => ChangeNotifierProvider<ComplaintProvider>(create: (_) => ComplaintProvider(), child: const ComplaintsScreen()),
      'admin_help' => const AdminHelpEditPage(api: AdminHelpApi(), pageId: 'home.student/home', role: 'student'),
      'rag_learning' => const RagLearningPage(),
      'rag_feedback' => const RagFeedbackReviewPage(),
      'rag_library' => const RagLibraryScreen(app: true),
      _ => null,
    };

Future<void> _shoot(WidgetTester tester, String page, Size size) async {
  AppConfig.lang = 'ar';
  final admin = _admin.contains(page);
  await _storage.saveUser({
    'id': 7,
    'name': 'فيصل سعد العنزي',
    'gmail': 'faisal.a@gmail.com',
    'role': admin ? 'super-admin' : 'student',
  });
  final api = FakeApi({
    'GET /api/v1/app-content/about': (_) => {
          'info': {'id': 1, 'name': 'نكست برين', 'tagline': 'تعلّم أذكى، خطوة بعد خطوة', 'mission': 'نجعل التعلّم متاحًا وممتعًا لكل طالب.'},
          'stats': [
            {'id': 1, 'value': '12k', 'label': 'طالب', 'order': 1},
            {'id': 2, 'value': '340', 'label': 'دورة', 'order': 2},
            {'id': 3, 'value': '95', 'label': 'معلّم', 'order': 3},
          ],
        },
    'GET /api/v1/me/quran/hub': (_) => {'enabled': true, 'reminder_per_week': 3, 'reminder_kinds': ['ayah'], 'notify': true},
  }, fallback: (_) => const <String, dynamic>{}, latency: const Duration(milliseconds: 5));
  api.install();
  AppModeController.applyContext = (_) {};
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  final theme = ThemeConfigProvider(api: ApiClient());
  final key = GlobalKey();
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(MultiProvider(
    providers: appProviders(storage: _storage, api: ApiClient()),
    child: ThemeConfigScope(
      provider: theme,
      child: MaterialApp(
        navigatorKey: navigatorKey,
        debugShowCheckedModeBanner: false,
        theme: theme.materialTheme(dark: false),
        builder: (context, w) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling, disableAnimations: true),
          child: Directionality(textDirection: TextDirection.rtl, child: RepaintBoundary(key: key, child: w!)),
        ),
        home: const Scaffold(body: SizedBox()),
      ),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 100));
  navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => _page(page)!));
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await expectLater(find.byKey(key), matchesGoldenFile('goldens/plainbar_${page}_${size.width.toInt()}_ar.png'));
  await tester.pumpWidget(const SizedBox());
  for (var i = 0; i < 70; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
  api.uninstall();
}

void main() {
  const only = String.fromEnvironment('PAGE');
  setUpAll(() async {
    _storage = await kitGoldenSetUp();
    mockRequestPlugins();
  });

  const pages = ['about', 'sources', 'quran_settings', 'paths', 'drives', 'complaints', 'admin_help', 'rag_learning', 'rag_feedback', 'rag_library'];
  for (final page in pages) {
    if (only.isNotEmpty && !only.split(',').contains(page)) continue;
    for (final (w, h) in [(390.0, 844.0), (1360.0, 900.0)]) {
      testWidgets('plain bar $page ${w.toInt()}', (tester) async {
        debugDisableShadows = false;
        try {
          await _shoot(tester, page, Size(w, h));
        } finally {
          debugDisableShadows = true;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }
      });
    }
  }
}
