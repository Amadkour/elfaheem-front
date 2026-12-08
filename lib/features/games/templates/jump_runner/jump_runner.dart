// lib/features/games/templates/jump_runner/jump_runner.dart — Jump Runner (learning hubs E2, HUBS_PLAN §4).
//
//   choose     mcq / true_false: the owl runs by itself; the answers fly in on three heights (the road, a floating
//              island, a higher one) and it runs through the right one
//   classify   one word at a time is asked for, the groups are the gates
//   sequence   the sentence is collected word by word, in order
//
// This file is the small, eager half: the template (key, kinds, the sacred lock) and a loader. The game itself
// (jump_runner_view.dart and the Flame game behind it) is a `deferred` library, as Rocket Shooter's is.
//
// Sacred text is never run through (plan Q6): `sacredAllowed` is false, so `GameTemplate.play` draws `SacredLocked` for
// a sacred draw or any item of the Quran or the Hadith, and the planner skips such an item by itself.
//
//   JumpRunnerTemplate   the template
//   JumpRunnerLoader     loads the deferred half, then builds the view
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show translate;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/deferred_hold.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart';

import 'jump_runner_view.dart' deferred as view;

/// The registry key of Jump Runner (`games.engine`).
const String kJumpRunnerKey = 'jump_runner';

class JumpRunnerTemplate extends GameTemplate {
  const JumpRunnerTemplate({this.silent = false, this.touch});

  /// No sounds or vibration (tests, the editor's preview).
  final bool silent;

  /// Which hint of the controls is shown: null = the finger's where a finger plays.
  final bool? touch;

  @override
  String get key => kJumpRunnerKey;
  @override
  Set<MechanicKind> get kinds => const {MechanicKind.choose, MechanicKind.classify, MechanicKind.sequence};
  @override
  Set<ItemType> get accepts => const {ItemType.mcq, ItemType.trueFalse, ItemType.classify, ItemType.sequence};

  /// Plan Q6: Quran and Hadith text is never a thing to run through.
  @override
  bool get sacredAllowed => false;
  @override
  String get nameAr => 'العدّاء القافز';
  @override
  String get nameEn => 'Jump runner';
  @override
  IconData get icon => Icons.directions_run_rounded;

  @override
  Widget build(GameSession s) => JumpRunnerLoader(session: s, silent: silent, touch: touch);
}

class JumpRunnerLoader extends StatefulWidget {
  const JumpRunnerLoader({super.key, required this.session, this.silent = false, this.touch});
  final GameSession session;
  final bool silent;
  final bool? touch;

  @override
  State<JumpRunnerLoader> createState() => _JumpRunnerLoaderState();
}

class _JumpRunnerLoaderState extends State<JumpRunnerLoader> with DeferredRoundHold<JumpRunnerLoader> {
  @override
  GameSession get holdSession => widget.session;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => loadHeld('games.$kJumpRunnerKey', view.loadLibrary);

  @override
  Widget build(BuildContext context) {
    if (ready) return view.JumpRunnerView(session: widget.session, silent: widget.silent, touch: widget.touch);
    final theme = AgeThemeScope.of(context);
    // the sky the game opens on, so the part's download never flashes the page behind it
    return ColoredBox(
      color: theme.palette.skyMid,
      child: SizedBox.expand(
        child: !failed
            ? null
            : Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.lg),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.cloud_off_rounded, size: AppIconSize.xl, color: theme.onSky),
                    AppSpace.gapSm,
                    Text(translate('v5_game_crash_title'), textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: theme.onSky)),
                    AppSpace.gapSm,
                    FilledButton(onPressed: () => setState(_load), child: Text(translate('v5_game_try_again'))),
                  ]),
                ),
              ),
      ),
    );
  }
}
