// lib/features/games/templates/catch_basket/catch_basket.dart — Catch Basket (learning hubs E1, HUBS_PLAN §4).
//
//   choose       mcq / true_false: the answers rain down as fruit, catch the right one in the basket
//   select_all   catch every right one and let the others go by
//   classify     "catch the words that are مرفوع": one group at a time is asked for, from the words still in the sky
//
// This file is the small, eager half: the template (key, kinds, the sacred lock) and a loader. The game itself
// (catch_basket_view.dart and the Flame game behind it) is a `deferred` library, as Rocket Shooter's is.
//
// Sacred text never falls (plan Q6): `sacredAllowed` is false, so `GameTemplate.play` draws `SacredLocked` for a sacred
// draw or any item of the Quran or the Hadith, and the wave planner skips such an item by itself.
//
//   CatchBasketTemplate   the template
//   CatchBasketLoader     loads the deferred half, then builds the view
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show translate;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/deferred_hold.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart';

import 'catch_basket_view.dart' deferred as view;

/// The registry key of Catch Basket (`games.engine`).
const String kCatchBasketKey = 'catch_basket';

class CatchBasketTemplate extends GameTemplate {
  const CatchBasketTemplate({this.silent = false, this.touch});

  /// No sounds or vibration (tests, the editor's preview).
  final bool silent;

  /// Which hint of the controls is shown: null = the finger's where a finger plays.
  final bool? touch;

  @override
  String get key => kCatchBasketKey;
  @override
  Set<MechanicKind> get kinds => const {MechanicKind.choose, MechanicKind.selectAll, MechanicKind.classify};
  @override
  Set<ItemType> get accepts => const {ItemType.mcq, ItemType.trueFalse, ItemType.selectAll, ItemType.classify};

  /// Plan Q6: Quran and Hadith text is never a thing that falls.
  @override
  bool get sacredAllowed => false;
  @override
  String get nameAr => 'سلة الإجابات';
  @override
  String get nameEn => 'Catch basket';
  @override
  IconData get icon => Icons.shopping_basket_rounded;

  @override
  Widget build(GameSession s) => CatchBasketLoader(session: s, silent: silent, touch: touch);
}

class CatchBasketLoader extends StatefulWidget {
  const CatchBasketLoader({super.key, required this.session, this.silent = false, this.touch});
  final GameSession session;
  final bool silent;
  final bool? touch;

  @override
  State<CatchBasketLoader> createState() => _CatchBasketLoaderState();
}

class _CatchBasketLoaderState extends State<CatchBasketLoader> with DeferredRoundHold<CatchBasketLoader> {
  @override
  GameSession get holdSession => widget.session;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => loadHeld('games.$kCatchBasketKey', view.loadLibrary);

  @override
  Widget build(BuildContext context) {
    if (ready) return view.CatchBasketView(session: widget.session, silent: widget.silent, touch: widget.touch);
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
