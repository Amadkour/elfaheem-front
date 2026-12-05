// VISUAL review renders (tag visual, not a CI suite) of the last admin content pages (reference rows 041 Quran
// teachers, 042 educational games, 044 help management), 390x844 and 1100x900, Arabic (English for the main ones).
//
//   flutter test test/visual/redesign/a2x/l/content_golden_test.dart --update-goldens [--plain-name games]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/admin/help/admin_help_page.dart';
import 'package:flutter_education_app/features/games/admin/games_admin_page.dart';
import 'package:flutter_education_app/features/quran/admin/quran_admin_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart';
import '../../../../support/redesign/a2x_l_content_fakes.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

void main() {
  Future<void> render(WidgetTester tester, String name, Widget Function() build,
      {Map<String, FakeHandler>? routes, List<String> langs = const ['ar'], Future<void> Function(WidgetTester)? act}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    mockRequestPlugins();
    final fake = FakeApi(routes ?? a1Routes(), latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(tester, name, build,
        storage: storage, sizes: _sizes, modes: const [false], langs: langs, grow: false, scaffold: false, act: act);
  }

  testWidgets('quran pending', (t) => render(t, 'quran_pending', () => const QuranAdminPage(), routes: a2lQuranRoutes(), langs: ['ar', 'en']));
  testWidgets('quran published', (t) => render(t, 'quran_published', () => const QuranAdminPage(initialStatus: 'published'), routes: a2lQuranRoutes()));
  testWidgets('quran empty', (t) => render(t, 'quran_empty', () => const QuranAdminPage(initialStatus: 'draft'), routes: {
        ...a1Routes(),
        'GET /api/v1/admin/quran/teachers': (_) => {'items': const [], 'total': 0},
      }));
  testWidgets('games', (t) => render(t, 'games', () => const GamesAdminPage(), routes: a2lGamesRoutes(), langs: ['ar', 'en']));
  testWidgets('games empty', (t) => render(t, 'games_empty', () => const GamesAdminPage(), routes: {
        ...a1Routes(),
        'GET /api/v1/admin/games': (_) => {'items': const [], 'total': 0, 'has_more': false},
      }));
  testWidgets('help pages', (t) => render(t, 'help_pages', () => const AdminHelpPage(api: A2lHelpApi()), langs: ['ar', 'en']));
  testWidgets('help flows', (t) => render(t, 'help_flows', () => const AdminHelpPage(api: A2lHelpApi()), act: (t) async {
        await t.tap(find.text('المسارات').first);
        await t.pumpAndSettle();
      }));
}
