// Hubs F3, the games side: the hub templates are registered, a hidden question leaves the stored offline pools (and an
// undo brings it back), and Verse Builder / Growing Tree play "complete" with whole ayat (`unit: "ayah"`).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/games/content/games_v4_api.dart';
import 'package:flutter_education_app/features/games/content/level_cache.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/shell/game_sounds.dart';
import 'package:flutter_education_app/features/games/templates/growing_tree/growing_tree.dart';
import 'package:flutter_education_app/features/games/templates/register_all.dart';
import 'package:flutter_education_app/features/games/templates/verse_builder/verse_builder.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';
import 'v4_stage_test.dart' show spin;

/// Ayat read from the vendored sample, longest first (never typed here).
List<String> _ayat() {
  final lines = [
    for (final l in File('test/fixtures/games/quran_hard_ayat.txt').readAsLinesSync())
      if (!l.startsWith('#') && l.split('|').length == 3) l.split('|')[2],
  ];
  return lines..sort((a, b) => b.length.compareTo(a.length));
}

/// The server's next-ayah question: two ayat, one of them open, three wrong ones.
GameItem _ayahItem(int n, List<String> two, List<String> wrong, int blank) => GameItem.fromJson({
      'type': 'sequence',
      'sacred': true,
      'prompt': {'ar': 'أكمل بالآية الصحيحة', 'en': 'Complete with the right ayah'},
      'source': {'kind': 'quran', 'ref': '2:255-256', 'label': {'ar': 'البقرة', 'en': 'Al-Baqarah'}},
      'body': {
        'mode': 'complete', 'unit': 'ayah', 'tokens': two, 'eq': [0, 1], 'blanks': [blank], 'extra': wrong,
        'show': [3, blank, 2, 4],
      },
    }, n: n)!;

void main() {
  setUp(() {
    AppConfig.lang = 'en';
    GameFeedback.instance.reset();
  });

  GameSession session(List<GameItem> items, String key) =>
      GameSession(items: items, sacred: true, settings: GameSettings.fromJson(null, sacred: true), templateKey: key)..start();

  test('the hub templates are registered and the app says v=5', () {
    expect(kReadyTemplates.map((t) => t.key), containsAll(['catch_basket', 'jump_runner', 'tf_swipe', 'quiz_rush', 'memory_match']));
    expect(kGamesAppVersion, 5);
  });

  group('a hidden question and the offline pools', () {
    LevelCache cache() =>
        LevelCache(store: MemoryLevelStore(), enabled: true, now: () => DateTime.utc(2026, 12, 8), onWifi: () async => false);
    V4Draw pool() => V4Draw(jsonDecode(jsonEncode({
          'draw_id': 'p', 'kind': 'pool', 'expires_at': '2027-01-01T00:00:00', 'settings': {'count': 5},
          'items': [
            for (var i = 0; i < 4; i++)
              {
                'id': 10 + i, 'type': 'mcq', 'max': 1,
                'body': {'options': [{'text': 'a'}, {'text': 'b'}], 'answer': 0, 'show': [0, 1]},
              },
          ],
        })) as Map<String, dynamic>);

    test('leaves every level, keeps the places the server knows, comes back with an undo', () async {
      final c = cache();
      await c.storePool(7, 1, pool());
      await c.storePool(7, 2, pool());
      await c.storePool(8, 1, pool());
      await c.hideItems(7, [11, 99]);
      for (final game in [1, 2]) {
        final r = (await c.pickRound(7, game))!;
        // `picked` = the place in the pool as it was drawn
        expect({for (var i = 0; i < r.itemIds.length; i++) r.itemIds[i]: r.picked[i]}, {10: 0, 12: 2, 13: 3});
      }
      expect((await c.pickRound(8, 1))!.itemIds.length, 4, reason: 'another account on this phone');
      await c.hideItems(7, [11], hidden: false);
      expect((await c.pickRound(7, 1))!.itemIds.length, 4);
    });

    test('all of them hidden = nothing to play; the web does nothing', () async {
      final c = cache();
      await c.storePool(7, 1, pool());
      await c.hideItems(7, [10, 11, 12, 13]);
      expect(await c.pickRound(7, 1), isNull);
      await LevelCache(enabled: false).hideItems(7, [1]);
    });
  });

  group('complete with whole ayat', () {
    final long = _ayat();

    for (final blank in [0, 1]) {
      testWidgets('lays out with the longest ayat, blank $blank', (tester) async {
        GameItem item() => _ayahItem(0, long.sublist(0, 2), long.sublist(2, 5), blank);
        await expectNoLayoutErrors(tester, () => VerseBuilderGame(session: session([item()], 'verse_builder'), silent: true), scaffold: false);
        await expectNoLayoutErrors(tester, () => GrowingTreeGame(session: session([item()], 'growing_tree'), silent: true), scaffold: false);
      });
    }

    for (final (name, build) in <(String, Widget Function(GameSession))>[
      ('verse_builder', (s) => VerseBuilderGame(session: s, silent: true, advanceMs: 100)),
      ('growing_tree', (s) => GrowingTreeGame(session: s, silent: true)),
    ]) {
      testWidgets('$name: the right ayah on a small phone finishes the round', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 640);
        addTearDown(tester.view.reset);
        final fit = [for (final a in long) if (a.length < 260) a]; // a choice a small phone shows whole
        final two = fit.sublist(0, 2);
        final s = session([_ayahItem(0, two, fit.sublist(2, 5), 1)], name);
        await tester.pumpWidget(layoutHost(build(s), scaffold: false));
        await spin(tester, 800);
        final right =
            name == 'verse_builder' ? find.byKey(const ValueKey('tray-1')) : find.textContaining(two[1], findRichText: true).first;
        await Scrollable.ensureVisible(tester.element(right), alignment: 0.5);
        await spin(tester, 300);
        await tester.tap(right);
        await spin(tester, 4000);
        expect(tester.takeException(), isNull);
        expect((s.score, s.finished), (1, true));
        await spin(tester, 1500);
      });
    }
  });
}
