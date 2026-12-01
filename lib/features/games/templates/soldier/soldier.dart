// lib/features/games/templates/soldier/soldier.dart — Soldier (v5 G4, PLAN decisions 4 and 5).
//
//   choose       mcq / true_false: the answers stand in a training yard as word boards that come and go; walk the
//                cadet and shoot the right one with the paint blaster
//   select_all   a boss round: the words fly as drones round a boss, several are right, paint them all
//
// A friendly game for children: paint, not bullets; nobody is hurt, a wrong board only costs a heart.
//
// This file is the small, eager half: the template (key, kinds, the sacred lock) and a loader. The game itself
// (soldier_view.dart and the Flame game behind it) is a `deferred` library, so on the web its code is fetched the
// first time a learner opens a Soldier level; on a phone `loadLibrary()` completes at once.
//
// Sacred text is never shown here: `sacredAllowed` is false, so `GameTemplate.play` draws `SacredLocked` for a
// sacred draw or for any item of the Quran or the Hadith (the server refuses such a level too).
//
//   SoldierTemplate   the template
//   SoldierLoader     loads the deferred half, then builds the view
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show translate;
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show loadDeferred;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart';

import 'soldier_view.dart' deferred as view;

/// The registry key of Soldier (`games.engine`).
const String kSoldierKey = 'soldier';

class SoldierTemplate extends GameTemplate {
  const SoldierTemplate({this.silent = false, this.touch});

  /// No sounds or vibration (tests, the editor's preview).
  final bool silent;

  /// The on-screen stick and fire button: null = where a finger plays.
  final bool? touch;

  @override
  String get key => kSoldierKey;
  @override
  Set<MechanicKind> get kinds => const {MechanicKind.choose, MechanicKind.selectAll};
  @override
  Set<ItemType> get accepts => const {ItemType.mcq, ItemType.trueFalse, ItemType.selectAll};

  /// Owner decision 5: Soldier never takes Quran or Hadith.
  @override
  bool get sacredAllowed => false;
  @override
  String get nameAr => 'الجندي';
  @override
  String get nameEn => 'Soldier';
  @override
  IconData get icon => Icons.military_tech_rounded;

  @override
  Widget build(GameSession s) => SoldierLoader(session: s, silent: silent, touch: touch);
}

class SoldierLoader extends StatefulWidget {
  const SoldierLoader({super.key, required this.session, this.silent = false, this.touch});
  final GameSession session;
  final bool silent;
  final bool? touch;

  @override
  State<SoldierLoader> createState() => _SoldierLoaderState();
}

class _SoldierLoaderState extends State<SoldierLoader> {
  bool _ready = false, _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _failed = false;
    loadDeferred('games.$kSoldierKey', view.loadLibrary).then((_) {
      if (mounted) setState(() => _ready = true);
    }, onError: (Object _) {
      if (mounted) setState(() => _failed = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) return view.SoldierView(session: widget.session, silent: widget.silent, touch: widget.touch);
    final p = AgeThemeScope.of(context).palette;
    // the grass the game opens on, so the part's download never flashes the page behind it
    final grass = Color.lerp(p.near, p.mid, 0.3)!;
    return ColoredBox(
      color: grass,
      child: SizedBox.expand(
        child: !_failed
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
