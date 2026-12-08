// lib/features/games/templates/rocket_shooter/rocket_shooter.dart — Rocket Shooter (v5 G3, PLAN decisions 4 and 5).
//
//   choose       mcq / true_false: the answers fall as glowing capsules, shoot the right one
//   select_all   a boss wave: every right option is a weak point under the boss ship, shoot them all
//
// This file is the small, eager half: the template (key, kinds, the sacred lock) and a loader. The game itself
// (rocket_shooter_view.dart and the Flame game behind it) is a `deferred` library, so on the web its code is
// fetched the first time a learner opens a Rocket Shooter level; on a phone `loadLibrary()` completes at once.
//
// Sacred text is never shown here: `sacredAllowed` is false, so `GameTemplate.play` draws `SacredLocked` for a
// sacred draw or for any item of the Quran or the Hadith (the server refuses such a level too).
//
//   RocketShooterTemplate   the template
//   RocketShooterLoader     loads the deferred half, then builds the view
//   shooterGunEarned        the result page's line for a gun the server says is now kept (Hubs U1)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show translate;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/deferred_hold.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart';

import 'rocket_shooter_round.dart' show kShooterGunKey;
import 'rocket_shooter_view.dart' deferred as view;

// Hubs U1: who starts a round tells it the gun the learner keeps, before the template builds:
//   shooterKeepGun(session, draw.upgrades);
export 'rocket_shooter_round.dart' show kShooterGunKey, kShooterGunMax, shooterKeepGun, shooterKeptGun;

/// The registry key of Rocket Shooter (`games.engine`).
const String kRocketShooterKey = 'rocket_shooter';

class RocketShooterTemplate extends GameTemplate {
  const RocketShooterTemplate({this.silent = false, this.touch});

  /// No sounds or vibration (tests, the editor's preview).
  final bool silent;

  /// The on-screen fire button: null = where a finger plays.
  final bool? touch;

  @override
  String get key => kRocketShooterKey;
  @override
  Set<MechanicKind> get kinds => const {MechanicKind.choose, MechanicKind.selectAll};
  @override
  Set<ItemType> get accepts => const {ItemType.mcq, ItemType.trueFalse, ItemType.selectAll};

  /// Owner decision 5: the shooter never takes Quran or Hadith.
  @override
  bool get sacredAllowed => false;
  @override
  String get nameAr => 'رامي الصواريخ';
  @override
  String get nameEn => 'Rocket shooter';
  @override
  IconData get icon => Icons.rocket_launch_rounded;

  @override
  Widget build(GameSession s) => RocketShooterLoader(session: s, silent: silent, touch: touch);
}

class RocketShooterLoader extends StatefulWidget {
  const RocketShooterLoader({super.key, required this.session, this.silent = false, this.touch});
  final GameSession session;
  final bool silent;
  final bool? touch;

  @override
  State<RocketShooterLoader> createState() => _RocketShooterLoaderState();
}

class _RocketShooterLoaderState extends State<RocketShooterLoader> with DeferredRoundHold<RocketShooterLoader> {
  @override
  GameSession get holdSession => widget.session;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => loadHeld('games.$kRocketShooterKey', view.loadLibrary);

  @override
  Widget build(BuildContext context) {
    if (ready) return view.RocketShooterView(session: widget.session, silent: widget.silent, touch: widget.touch);
    final p = AgeThemeScope.of(context).palette;
    // the night the game opens on, so the part's download never flashes the page behind it
    return ColoredBox(
      color: p.ink,
      child: SizedBox.expand(
        child: !failed
            ? null
            : Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.lg),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.cloud_off_rounded, size: AppIconSize.xl, color: p.paper),
                    AppSpace.gapSm,
                    Text(translate('v5_game_crash_title'), textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: p.paper)),
                    AppSpace.gapSm,
                    FilledButton(onPressed: () => setState(_load), child: Text(translate('v5_game_try_again'))),
                  ]),
                ),
              ),
      ),
    );
  }
}

/// The result page's line for the gun this play earned for good, out of the play's `upgrades_unlocked` as plain
/// values (`[(template, key, level)]`); null when no gun is among them.
({IconData icon, String label})? shooterGunEarned(Iterable<({String template, String key, int level})> unlocked) {
  var level = 0;
  for (final u in unlocked) {
    if (u.template == kRocketShooterKey && u.key == kShooterGunKey && u.level > level) level = u.level;
  }
  if (level < 2) return null;
  return (icon: Icons.rocket_launch_rounded, label: translate(level >= 3 ? 'hub_shooter_kept_3' : 'hub_shooter_kept_2'));
}
