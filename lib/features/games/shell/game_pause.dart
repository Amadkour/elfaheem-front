// lib/features/games/shell/game_pause.dart — the pause sheet and the "leave the round?" question (v5 G1, review
// findings 5 and 10). Kit parts only: `showAppSheet` + `AppSheetContent`, `AppSwitchTile`, `AppButton`, `appConfirm`.
//
//   showGamePauseSheet   Resume / Hide this question (a student, Hubs U2) / Start again / End the round, with the Effects,
//                        Music and Vibration switches of this device (`GameFeedback.muted`, `musicOn`, `hapticsOn`).
//                        Closing the sheet any other way is Resume.
//   GamePauseSheet       the sheet's content with plain values (the layout harness pumps it)
//   confirmLeaveRound    the back guard's question; true = leave
//
// The caller pauses the session before it opens the sheet and acts on the answer: only `resume` lifts the pause.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans, translate;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/kit_line_icons.dart' show KitLineIcon;
import 'package:flutter_education_app/features/games/core/game_input.dart' show gameTouchLikely;
import 'package:flutter_education_app/features/games/shell/game_scene.dart' show gt;
import 'package:flutter_education_app/features/games/shell/game_sounds.dart';

enum GamePauseChoice { resume, hide, restart, quit }

/// Opens the pause sheet. [canRestart] adds "Start again", [canHide] "Hide this question".
Future<GamePauseChoice> showGamePauseSheet(BuildContext context, {bool canRestart = false, bool canHide = false, int? score, String? progress}) async {
  final r = await showAppSheet<GamePauseChoice>(context, (ctx) => GamePauseSheet(canRestart: canRestart, canHide: canHide, score: score, progress: progress));
  return r ?? GamePauseChoice.resume;
}

/// "Leave the round?" True = leave.
Future<bool> confirmLeaveRound(BuildContext context) =>
    appConfirm(context, message: translate('v5_game_leave_q'), confirmLabel: translate('v5_game_leave'), danger: true);

class GamePauseSheet extends StatelessWidget {
  const GamePauseSheet({super.key, this.canRestart = false, this.canHide = false, this.showHaptics, this.score, this.progress});

  final bool canRestart, canHide;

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
            ? gt('s9_pause_kept', {'score': appNumber(score!)})
            : gt('s9_pause_kept_at', {'score': appNumber(score!), 'progress': progress!}));
    Widget row(Widget child) => DecoratedBox(
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline))),
          child: child,
        );
    return AppSheetContent(
      title: translate('v5_game_paused'),
      // the design's footer: Resume wide, Leave beside it in the danger ink
      footer: Row(children: [
        Expanded(
          flex: 3,
          child: AppButton.primary(
            key: const ValueKey('games.pause.resume'),
            label: translate('v5_game_resume'),
            glyph: 'playtri',
            expand: true,
            onPressed: () => close(GamePauseChoice.resume),
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          flex: 2,
          child: AppButton.danger(
            key: const ValueKey('games.pause.quit'),
            label: translate('v5_game_quit'),
            expand: true,
            onPressed: () => close(GamePauseChoice.quit),
          ),
        ),
      ]),
      children: [
        // the design's pause head: a 70 round mark on the primary tint, the title, the kept-score line
        Column(children: [
          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(shape: BoxShape.circle, color: tone.tint),
            alignment: Alignment.center,
            child: KitLineIcon('pause', size: AppIconSize.xl - 2, color: tone.color),
          ),
          const SizedBox(height: AppSpace.xs - AppSpace.hair),
          Text(translate('v5_game_paused'), style: AppType.bodyStrong(context).copyWith(fontSize: 18, color: c.textDark)),
          if (meta != null) ...[
            const SizedBox(height: AppSpace.hair),
            Text(meta, textAlign: TextAlign.center, style: AppType.meta(context)),
          ],
          const SizedBox(height: AppSpace.sm),
        ]),
        if (!gameSoundsOff()) ...[
          row(ValueListenableBuilder<bool>(
            valueListenable: fb.muted,
            builder: (context, muted, _) => AppSwitchTile(
              key: const ValueKey('games.pause.sound'),
              title: 'hub_games_effects'.tr,
              glyph: 'sound',
              value: !muted,
              onChanged: (on) => fb.setMuted(!on),
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            ),
          )),
          row(ValueListenableBuilder<bool>(
            valueListenable: fb.musicOn,
            builder: (context, on, _) => AppSwitchTile(
              key: const ValueKey('games.pause.music'),
              title: 'hub_games_music'.tr,
              icon: Icons.music_note_rounded,
              value: on,
              onChanged: fb.setMusic,
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            ),
          )),
        ],
        if (showHaptics ?? gameTouchLikely())
          row(ValueListenableBuilder<bool>(
            valueListenable: fb.hapticsOn,
            builder: (context, on, _) => AppSwitchTile(
              key: const ValueKey('games.pause.haptics'),
              title: translate('v5_game_haptics'),
              glyph: 'phone',
              value: on,
              onChanged: fb.setHaptics,
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            ),
          )),
        const SizedBox(height: AppSpace.md),
        if (canHide) ...[
          AppButton.secondary(
            key: const ValueKey('games.pause.hide'),
            label: 'hub_hide_title'.tr,
            icon: Icons.visibility_off_outlined,
            expand: true,
            onPressed: () => close(GamePauseChoice.hide),
          ),
          const SizedBox(height: AppSpace.sm),
        ],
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
      ],
    );
  }
}
