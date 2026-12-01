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
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/games/core/game_input.dart' show gameTouchLikely;
import 'package:flutter_education_app/features/games/shell/game_sounds.dart';

enum GamePauseChoice { resume, restart, quit }

/// Opens the pause sheet. [canRestart] adds "Start again".
Future<GamePauseChoice> showGamePauseSheet(BuildContext context, {bool canRestart = false}) async {
  final r = await showAppSheet<GamePauseChoice>(context, (ctx) => GamePauseSheet(canRestart: canRestart));
  return r ?? GamePauseChoice.resume;
}

/// "Leave the round?" True = leave.
Future<bool> confirmLeaveRound(BuildContext context) =>
    appConfirm(context, message: translate('v5_game_leave_q'), confirmLabel: translate('v5_game_leave'), danger: true);

class GamePauseSheet extends StatelessWidget {
  const GamePauseSheet({super.key, this.canRestart = false, this.showHaptics});

  final bool canRestart;

  /// The Vibration switch; null = only where a device can vibrate ([gameTouchLikely]).
  final bool? showHaptics;

  @override
  Widget build(BuildContext context) {
    final fb = GameFeedback.instance;
    void close(GamePauseChoice c) => Navigator.of(context).pop(c);
    return AppSheetContent(
      title: translate('v5_game_paused'),
      icon: Icons.pause_rounded,
      children: [
        if (!gameSoundsOff())
          ValueListenableBuilder<bool>(
            valueListenable: fb.muted,
            builder: (context, muted, _) => AppSwitchTile(
              key: const ValueKey('games.pause.sound'),
              title: translate('v5_game_sound'),
              icon: muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              value: !muted,
              onChanged: (on) => fb.setMuted(!on),
            ),
          ),
        if (showHaptics ?? gameTouchLikely())
          ValueListenableBuilder<bool>(
            valueListenable: fb.hapticsOn,
            builder: (context, on, _) => AppSwitchTile(
              key: const ValueKey('games.pause.haptics'),
              title: translate('v5_game_haptics'),
              icon: Icons.vibration_rounded,
              value: on,
              onChanged: fb.setHaptics,
            ),
          ),
        const SizedBox(height: AppSpace.md),
        AppButton.primary(
          key: const ValueKey('games.pause.resume'),
          label: translate('v5_game_resume'),
          icon: Icons.play_arrow_rounded,
          expand: true,
          onPressed: () => close(GamePauseChoice.resume),
        ),
        if (canRestart) ...[
          const SizedBox(height: AppSpace.sm),
          AppButton.secondary(
            key: const ValueKey('games.pause.restart'),
            label: translate('v5_game_restart'),
            icon: Icons.replay_rounded,
            expand: true,
            onPressed: () => close(GamePauseChoice.restart),
          ),
        ],
        const SizedBox(height: AppSpace.sm),
        AppButton.ghost(
          key: const ValueKey('games.pause.quit'),
          label: translate('v5_game_quit'),
          expand: true,
          onPressed: () => close(GamePauseChoice.quit),
        ),
        const SizedBox(height: AppSpace.md),
      ],
    );
  }
}
