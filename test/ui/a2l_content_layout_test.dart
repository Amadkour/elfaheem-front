// Redesign A2x/l (admin content 041 / 042 / 044): the new pieces on a phone and a wide window, ar / en, text 1.3, and
// the games page's wide layout (list + the tapped game beside it) over the fake server.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/help/admin_help_page.dart';
import 'package:flutter_education_app/features/games/admin/games_admin_page.dart';
import 'package:flutter_education_app/features/games/games_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../support/redesign/a2x_l_content_fakes.dart';
import 'layout_harness.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final games = [for (final j in a2lGames()) GameSummary.fromJson(j)];

  testWidgets('game detail panel', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(child: GameAdminDetail(game: games.first, onEdit: () {}, onDelete: () {})),
    );
  });

  testWidgets('game rows and the subject filter', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => GamesAdminListBody(
        games: games,
        selectedId: games.first.id,
        header: GamesCategoryFilter(value: 'nahw', categories: const ['nahw', 'quran'], onChanged: (_) {}),
        onToggle: (_, _) {},
        onEdit: (_) {},
        onDelete: (_) {},
      ),
    );
  });

  testWidgets('help rows', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => ListView(children: [
        HelpAdminRow(
          icon: Icons.school_outlined,
          title: 'صفحة طويلة الاسم جداً حتى تلتف على سطرين في شاشة الهاتف',
          id: 'teacher.certificates.long_page_id',
          role: 'Organization member',
          status: ('a2l_h_no_en', AppTone.warning),
          selected: true,
          onTap: () {},
        ),
      ]),
    );
  });

  testWidgets('games page over the fake server', (tester) async {
    final api = FakeApi(a2lGamesRoutes(), latency: const Duration(milliseconds: 5))..install();
    addTearDown(api.uninstall);
    await expectNoLayoutErrors(tester, () => const GamesAdminPage(), scaffold: false, frames: 10);
  });

  testWidgets('help page over the fake api', (tester) async {
    await expectNoLayoutErrors(tester, () => const AdminHelpPage(api: A2lHelpApi()), scaffold: false, frames: 10);
  });
}
