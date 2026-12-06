// lib/features/games/shell/game_pause.dart — the pause sheet and the "leave the round?" question (v5 G1, review
// findings 5 and 10). Kit parts only: `showAppSheet` + `AppSheetContent`, `AppSwitchTile`, `AppButton`, `appConfirm`.
//
//   showGamePauseSheet   Resume / Start again / End the round, with the Sound and Vibration switches of this device
//                        (`GameFeedback.muted`, `GameFeedback.hapticsOn`). Closing the sheet any other way is Resume.
//   GamePauseSheet       the sheet's content with plain values (the layout harness pumps it)
//   confirmLeaveRound    the back guard's question; true = leave
//
// The caller pauses the session before it opens the sheet and acts on the answer: only `resume` lifts the pause.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show translate;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/games/core/game_input.dart' show gameTouchLikely;
import 'package:flutter_education_app/features/games/shell/game_sounds.dart';

enum GamePauseChoice { resume, restart, quit }

/// Opens the pause sheet. [canRestart] adds "Start again".
Future<GamePauseChoice> showGamePauseSheet(BuildContext context, {bool canRestart = false, int? score, String? progress}) async {
  final r = await showAppSheet<GamePauseChoice>(context, (ctx) => GamePauseSheet(canRestart: canRestart, score: score, progress: progress));
  return r ?? GamePauseChoice.resume;
}

/// "Leave the round?" True = leave.
Future<bool> confirmLeaveRound(BuildContext context) =>
    appConfirm(context, message: translate('v5_game_leave_q'), confirmLabel: translate('v5_game_leave'), danger: true);

class GamePauseSheet extends StatelessWidget {
  const GamePauseSheet({super.key, this.canRestart = false, this.showHaptics, this.score, this.progress});

  final bool canRestart;

  /// The round's score and its place ("4 of 10"): the line under the title says it is kept. Null = no line.
  final int? score;
  final String? progress;

  /// The Vibration switch; null = only where a device can vibrate ([gameTouchLikely]).
  final bool? showHaptics;

  @override
  Widget build(BuildContext context) {
    final fb = GameFeedback.instance;
    void close(GamePauseChoice c) => Navigator.of(context).pop(c);
    final c = context.colors;
    final tone = c.kit.primaryTone;
    final meta = score == null
        ? null
        : appDigits(progress == null
            ? t('نتيجتك محفوظة: ${appNumber(score!)}', 'Your score is kept: ${appNumber(score!)}')
            : t('نتيجتك محفوظة: ${appNumber(score!)}، $progress', 'Your score is kept: ${appNumber(score!)}, $progress'));
    Widget row(Widget child) => DecoratedBox(
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline))),
          child: child,
        );
    return AppSheetContent(
      title: translate('v5_game_paused'),
      children: [
        // the design's pause head: a 70 round mark on the primary tint, the title, the kept-score line
        Column(children: [
          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(shape: BoxShape.circle, color: tone.tint),
            child: Icon(Icons.pause_rounded, size: AppIconSize.xl - 2, color: tone.color),
          ),
          const SizedBox(height: AppSpace.xs - AppSpace.hair),
          Text(translate('v5_game_paused'), style: AppType.bodyStrong(context).copyWith(fontSize: 18, color: c.textDark)),
          if (meta != null) ...[
            const SizedBox(height: AppSpace.hair),
            Text(meta, textAlign: TextAlign.center, style: AppType.meta(context)),
          ],
          const SizedBox(height: AppSpace.sm),
        ]),
        if (!gameSoundsOff())
          row(ValueListenableBuilder<bool>(
            valueListenable: fb.muted,
            builder: (context, muted, _) => AppSwitchTile(
              key: const ValueKey('games.pause.sound'),
              title: translate('v5_game_sound'),
              icon: muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              value: !muted,
              onChanged: (on) => fb.setMuted(!on),
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            ),
          )),
        if (showHaptics ?? gameTouchLikely())
          row(ValueListenableBuilder<bool>(
            valueListenable: fb.hapticsOn,
            builder: (context, on, _) => AppSwitchTile(
              key: const ValueKey('games.pause.haptics'),
              title: translate('v5_game_haptics'),
              icon: Icons.vibration_rounded,
              value: on,
              onChanged: fb.setHaptics,
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            ),
          )),
        const SizedBox(height: AppSpace.md),
        if (canRestart) ...[
          AppButton.secondary(
            key: const ValueKey('games.pause.restart'),
            label: translate('v5_game_restart'),
            icon: Icons.replay_rounded,
            expand: true,
            onPressed: () => close(GamePauseChoice.restart),
          ),
          const SizedBox(height: AppSpace.sm),
        ],
        // the design's footer: Resume wide and forward, Leave beside it
        Row(children: [
          Expanded(
            flex: 3,
            child: AppButton.hot(
              key: const ValueKey('games.pause.resume'),
              label: translate('v5_game_resume'),
              icon: Icons.play_arrow_rounded,
              expand: true,
              onPressed: () => close(GamePauseChoice.resume),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            flex: 2,
            child: AppButton.secondary(
              key: const ValueKey('games.pause.quit'),
              label: translate('v5_game_quit'),
              expand: true,
              onPressed: () => close(GamePauseChoice.quit),
            ),
          ),
        ]),
        const SizedBox(height: AppSpace.xs),
      ],
    );
  }
}
