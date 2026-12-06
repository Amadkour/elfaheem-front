// v11 S9: the play chrome (the result card, the pause sheet, the HUD pills, the toast, the board rows) draws without
// overflow at 320 x 640 and 1400 x 900, Arabic and English, text scale 1.3.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/game_leaderboard.dart';
import 'package:flutter_education_app/features/games/games_models.dart';
import 'package:flutter_education_app/features/games/shell/game_shell.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

void main() {
  testWidgets('the result card: three tiles, a badge row, the links', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => const SingleChildScrollView(
        padding: EdgeInsets.only(top: 80),
        child: GameFinishView(
          score: 10,
          max: 10,
          stars: 3,
          points: 30,
          coins: 2,
          unlocked: 1,
          rankToday: 4,
          gameTitle: 'لعبة طويلة الاسم جداً حتى تلتف على سطرين في شاشة الهاتف الضيقة',
          badges: [(icon: Icons.bolt_rounded, label: 'البرق')],
          onReplay: _noop,
          onDone: _noop,
          onBoard: _noop,
          onChallenge: _noop,
        ),
      ),
    );
  });

  testWidgets('the result card: a guest with nothing earned', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => const SingleChildScrollView(padding: EdgeInsets.only(top: 80), child: GameFinishView(score: 3, max: 10, stars: 1, guest: true, onReplay: _noop, onDone: _noop)),
    );
  });

  testWidgets('the pause sheet content', (tester) async {
    await expectNoLayoutErrors(tester, () => const GamePauseSheet(canRestart: true, showHaptics: true, score: 340, progress: '4 of 10'));
  });

  testWidgets('the HUD pills, the progress bar and the toasts', (tester) async {
    final theme = AgeTheme.build(GameAge.teen);
    await expectNoLayoutErrors(
      tester,
      () => GameSceneBackdrop(
        theme: theme,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              GameHudPill(theme: theme, icon: true, onTap: () {}, child: const Icon(Icons.pause_rounded)),
              GameHudPill(theme: theme, child: const Text('٤ من ١٠')),
              GameHudPill(theme: theme, child: const Text('٣٤٠')),
              GameHudPill(theme: theme, onTap: () {}, child: const Text('تلميح ٢')),
            ]),
            const SizedBox(height: 8),
            GameHudProgress(theme: theme, value: 0.4),
            const SizedBox(height: 16),
            const GameToast(ok: true, text: 'صحيح! +١٠ نقاط'),
            const SizedBox(height: 8),
            const GameToast(ok: false, text: 'ليس تماماً، جرّب مرة أخرى'),
          ]),
        ),
      ),
    );
  });

  testWidgets('the board rows and the whole board', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: GameLeaderboardView(
          period: 0,
          onPeriod: (_) {},
          showTitle: false,
          visible: true,
          onVisible: (_) {},
          board: const GameLeaderboard(
            items: [
              GameLeaderRow(rank: 1, name: 'اسم طويل جداً لا يتسع في الصف ويجب أن يُقطع', bestScore: 980, stars: 3, durationS: 65),
              GameLeaderRow(rank: 2, name: 'صقر أ.', bestScore: 940, stars: 3),
            ],
            me: GameLeaderRow(rank: 12, name: 'فهد م.', bestScore: 400, stars: 1),
          ),
        ),
      ),
    );
  });
}

void _noop() {}
