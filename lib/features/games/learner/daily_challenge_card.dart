// lib/features/games/learner/daily_challenge_card.dart — today's challenge on the Games home (V5 G10).
//
//   GamesDailyCard   GET /api/v1/games/daily once when the home is built and again after a play (GamesBus); nothing
//                    while loading, on a failure, with no level today, for a guest or with `games.daily` off.
//   DailyChallengeView   plain values: the level, its coins, done ✓, one Play button.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/engagement/engagement_api.dart';
import 'package:flutter_education_app/features/games/content/games_v4_api.dart';
import 'package:flutter_education_app/features/games/game_play_page.dart';
import 'package:flutter_education_app/features/games/games_models.dart';
import 'package:flutter_education_app/features/guest/guest_state.dart';

class GamesDailyCard extends StatefulWidget {
  const GamesDailyCard({super.key, this.loader, this.onPlay});

  /// Replaces the request (tests, renders).
  final Future<GamesDaily> Function()? loader;

  /// Replaces opening the level (tests).
  final void Function(BuildContext context, Map<String, dynamic> game)? onPlay;

  @override
  State<GamesDailyCard> createState() => _GamesDailyCardState();
}

class _GamesDailyCardState extends State<GamesDailyCard> {
  GamesDaily? _daily;

  bool get _off => GuestState.active || engageOff(kGamesDailyKey);

  @override
  void initState() {
    super.initState();
    if (_off) return;
    GamesBus.revision.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    GamesBus.revision.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await (widget.loader ?? const EngagementApi().daily)();
      if (mounted) setState(() => _daily = d);
    } catch (_) {
      // a hint on the home: a failure draws nothing
    }
  }

  void _play(Map<String, dynamic> game) {
    if (widget.onPlay != null) return widget.onPlay!(context, game);
    final g = GameSummary.fromJson(game);
    Navigator.of(context).push(MaterialPageRoute<void>(
      settings: RouteSettings(name: '/games/${g.id}'),
      builder: (_) => GamePlayPage(game: g, v4: GamesV4Api()),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final d = _daily;
    final game = d?.game;
    if (_off || d == null || game == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: DailyChallengeView(
        title: GameSummary.fromJson(game).title,
        coins: d.coins,
        done: d.done,
        onPlay: () => _play(game),
      ),
    );
  }
}

class DailyChallengeView extends StatelessWidget {
  const DailyChallengeView({super.key, required this.title, this.coins = 0, this.done = false, this.onPlay});

  final String title;
  final int coins;
  final bool done;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = done ? c.success : c.primary;
    final coinsText = countText(coins,
        ar1: 'عملة واحدة', ar2: 'عملتان', arFew: '$coins عملات', arMany: '$coins عملة', en1: '1 coin', en: '$coins coins');
    final line = done ? 'v5_engage_daily_done'.tr.replaceAll('{coins}', coinsText) : 'v5_engage_daily_win'.tr.replaceAll('{coins}', coinsText);
    return AppCard(
      key: const ValueKey('v5.games.daily'),
      onTap: done ? null : onPlay,
      child: Row(children: [
        Container(
          width: AppTouch.min,
          height: AppTouch.min,
          decoration: BoxDecoration(color: tone.withValues(alpha: 0.14), borderRadius: AppRadius.cardAll),
          child: Icon(done ? Icons.check_circle_rounded : Icons.today_rounded, color: tone, size: AppIconSize.lg),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('v5_engage_daily_title'.tr, style: AppType.overline(context).copyWith(color: tone)),
            const SizedBox(height: AppSpace.xxs),
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
            const SizedBox(height: AppSpace.xxs),
            Row(children: [
              Icon(done ? Icons.check_rounded : Icons.monetization_on_rounded, size: AppIconSize.sm, color: done ? c.success : c.textMedium),
              const SizedBox(width: AppSpace.xxs),
              Flexible(child: Text(line, style: AppType.meta(context))),
            ]),
          ]),
        ),
        if (!done) ...[
          const SizedBox(width: AppSpace.sm),
          AppButton.primary(
            key: const ValueKey('v5.games.daily.play'),
            label: 'v5_engage_daily_play'.tr,
            icon: Icons.play_arrow_rounded,
            onPressed: onPlay,
          ),
        ],
      ]),
    );
  }
}
