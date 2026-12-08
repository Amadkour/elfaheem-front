// lib/features/games/templates/quick_kit/quick_loader.dart — the eager half of a quick game (hubs E3): the game itself is
// a `deferred` library, as the arcade games' are, and the round waits for it (DeferredRoundHold). It imports nothing of
// the quick kit, so the first load of the games page stays small.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show translate;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/deferred_hold.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';

class QuickLoader extends StatefulWidget {
  const QuickLoader({super.key, required this.session, required this.name, required this.load, required this.builder});
  final GameSession session;

  /// The template's key.
  final String name;
  final Future<void> Function() load;

  /// Builds the game once its part is there.
  final WidgetBuilder builder;

  @override
  State<QuickLoader> createState() => _QuickLoaderState();
}

class _QuickLoaderState extends State<QuickLoader> with DeferredRoundHold<QuickLoader> {
  @override
  GameSession get holdSession => widget.session;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => loadHeld('games.${widget.name}', widget.load);

  @override
  Widget build(BuildContext context) {
    if (ready) return widget.builder(context);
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
