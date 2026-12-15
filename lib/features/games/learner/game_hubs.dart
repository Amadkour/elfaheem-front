// lib/features/games/learner/game_hubs.dart — the hubs of the Games home (culture · nahw · quran, Hubs U2): each opens a mix,
// several short games in a row (hub_mix_page.dart). Server: ../back docs/hubs/api_games.md §1, §2.
//
//   GameHubsCard      plain values: every hub with the learner's level and how much of it they played; a compact error with
//                     Retry, nothing while there is no hub
//   openGameHub       the hub's tap: the Quran switch when it is off, the level sheet, then the mix. True = something changed
//   showHubLevelSheet the level (`easy` …) or null (look of the age ask): the suggested one is chosen, an empty one is off
//   HubLevelBody      the sheet's body with plain values
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/games/game_play_page.dart' show gameLevelName;
import 'package:flutter_education_app/features/games/games_api.dart' show gamesErrorText;
import 'package:flutter_education_app/features/games/learner/games_kit.dart';
import 'package:flutter_education_app/features/games/learner/games_owl.dart';
import 'package:flutter_education_app/features/games/learner/games_settings_sheet.dart' show GameChoiceGrid;
import 'package:flutter_education_app/features/games/learner/hub_mix_page.dart';
import 'package:flutter_education_app/features/hubs/games_hub.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart';

/// A hub's line glyph and colour.
({String glyph, AppAccent accent}) gameHubLook(String key) => switch (key) {
      'nahw' => (glyph: 'nahw', accent: AppAccent.grape),
      'quran' => (glyph: 'quran', accent: AppAccent.mint),
      _ => (glyph: 'globe', accent: AppAccent.sky),
    };

extension GameHubPlay on GameHub {
  int get total => counts.values.fold(0, (a, l) => a + l.total);
  int get seen => counts.values.fold(0, (a, l) => a + l.total - l.unseen);

  /// The level to start from: the skill's when it has questions, else the nearest one that has.
  String? startLevel(List<String> order) {
    final open = [for (final k in order) if ((counts[k]?.total ?? 0) > 0) k];
    if (open.isEmpty) return null;
    final want = order.indexOf(skill?.level ?? 'medium');
    open.sort((a, b) => (order.indexOf(a) - want).abs().compareTo((order.indexOf(b) - want).abs()));
    return open.first;
  }
}

/// The level keys of [h], easiest first (the four of the contract when the server named none).
List<String> hubLevelKeys(GameHubs h) => h.levels.isEmpty ? const ['easy', 'medium', 'hard', 'expert'] : [for (final l in h.levels) l.key];

class GameHubsCard extends StatelessWidget {
  const GameHubsCard({super.key, this.hubs, this.error = false, this.onOpen, this.onRetry, this.busy});

  /// Null = not loaded (nothing is drawn, the rest of the home does not wait for it).
  final GameHubs? hubs;
  final bool error;
  final ValueChanged<GameHub>? onOpen;
  final VoidCallback? onRetry;

  /// The hub being opened (the Quran switch is on its way).
  final String? busy;

  @override
  Widget build(BuildContext context) {
    final h = hubs;
    if (h == null || h.hubs.isEmpty) {
      if (!error) return const SizedBox.shrink();
      return AppCard(
        key: const ValueKey('games.hubs.error'),
        child: AppErrorState(compact: true, title: 'hub_mix_home_error'.tr, message: 'hub_mix_home_error_sub'.tr, onRetry: onRetry),
      );
    }
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= Breakpoints.mobile;
      final tiles = [
        for (final hub in h.hubs) _HubTile(hub: hub, adaptive: h.adaptive, busy: busy == hub.key, onTap: onOpen == null || busy != null ? null : () => onOpen!(hub)),
      ];
      return AppCard(
        key: const ValueKey('games.hubs'),
        padding: EdgeInsets.all(wide ? AppSpace.ml : AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          GmCardHead(title: 'hub_mix_home_title'.tr, subtitle: 'hub_mix_home_sub'.tr),
          if (wide)
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (i, w) in tiles.indexed) ...[if (i > 0) const SizedBox(width: AppSpace.sm), Expanded(child: w)],
              ]),
            )
          else
            for (final (i, w) in tiles.indexed) ...[if (i > 0) const SizedBox(height: AppSpace.xs), w],
        ]),
      );
    });
  }
}

class _HubTile extends StatelessWidget {
  const _HubTile({required this.hub, required this.adaptive, required this.busy, this.onTap});

  final GameHub hub;
  final bool adaptive, busy;
  final VoidCallback? onTap;

  static const double _bar = 6;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final look = gameHubLook(hub.key);
    final tone = c.kit.accent(look.accent);
    final off = hub.needsSwitch, empty = hub.total == 0;
    final seen = hub.seen.clamp(0, hub.total);
    final level = adaptive && hub.skill != null && !off && !empty ? 'hub_mix_my_level'.tr.replaceAll('{l}', gameLevelName(hub.skill!.level)) : null;
    final line = off
        ? 'hub_mix_quran_off'.tr
        : empty
            ? 'hub_mix_none'.tr
            : seen == 0
                ? _questions(hub.total)
                : 'hub_mix_seen'.tr.replaceAll('{n}', appNumber(seen)).replaceAll('{t}', appNumber(hub.total));
    final radius = BorderRadius.circular(AppRadius.tile);
    final tap = empty && !off ? null : onTap;
    return Semantics(
      button: true,
      enabled: tap != null,
      label: [hub.name.text, ?level, line].join(', '),
      excludeSemantics: true,
      onTap: tap,
      child: Material(
        color: Color.alphaBlend(tone.tint.withValues(alpha: .5), c.cardBg),
        shape: RoundedRectangleBorder(borderRadius: radius),
        child: InkWell(
          key: ValueKey('games.hub.${hub.key}'),
          borderRadius: radius,
          onTap: tap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.sm),
            child: Row(children: [
              GmGlyphBox(glyph: look.glyph, tone: tone, off: empty && !off),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(hub.name.text, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
                  if (level != null)
                    Text(level, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: tone.ink, fontWeight: FontWeight.w700)),
                  Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
                  if (!off && !empty) ...[
                    const SizedBox(height: AppSpace.xs - AppSpace.hair),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: LinearProgressIndicator(value: seen / hub.total, minHeight: _bar, color: tone.color, backgroundColor: c.cardBg),
                    ),
                  ],
                ]),
              ),
              const SizedBox(width: AppSpace.xs),
              if (busy)
                SizedBox.square(dimension: AppIconSize.md, child: CircularProgressIndicator(strokeWidth: AppBorder.focus, color: tone.ink))
              else if (off || !empty)
                Icon(off ? Icons.toggle_off_outlined : Icons.play_circle_fill_rounded, size: AppIconSize.xl, color: tone.ink),
            ]),
          ),
        ),
      ),
    );
  }
}

String _questions(int n) => countText(n,
    ar1: 'سؤال واحد', ar2: 'سؤالان', arFew: '{n} أسئلة', arMany: '{n} سؤالاً', en1: '1 question', en: '{n} questions');

/// Opens [hub]: its switch first when it needs one ([onSwitching] around the call), then the level, then the mix. True = the
/// home should read the hubs again.
Future<bool> openGameHub(
  BuildContext context,
  GameHubs hubs,
  GameHub hub, {
  GamesHubApi? api,
  QuranHubApi? quran,
  ValueChanged<bool>? onSwitching,
  Map<String, String?> equipped = const {},
}) async {
  var switched = false;
  if (hub.needsSwitch) {
    final yes = await appConfirm(context, message: '${'hub_q_off_sub'.tr}\n${'hub_q_off_private'.tr}', confirmLabel: 'hub_q_off_switch'.tr);
    if (!yes || !context.mounted) return false;
    onSwitching?.call(true);
    try {
      await (quran ?? QuranHubApi()).saveHub(enabled: true);
      switched = true;
      showAppNotice('hub_q_on_ok'.tr);
    } catch (e) {
      showAppNotice(gamesErrorText(e), error: true);
    } finally {
      onSwitching?.call(false);
    }
    if (!switched || !context.mounted) return switched;
  }
  if (hub.total == 0) {
    showAppNotice('hub_mix_none'.tr);
    return switched;
  }
  final level = await showHubLevelSheet(context, hubs, hub, equipped: equipped);
  if (level == null || !context.mounted) return switched;
  await Navigator.of(context).push(MaterialPageRoute<void>(
    settings: RouteSettings(name: '/games/hubs/${hub.key}'),
    builder: (_) => HubMixPage(hub: hub.key, title: hub.name.text, level: level, api: api),
  ));
  return switched;
}

Future<String?> showHubLevelSheet(BuildContext context, GameHubs hubs, GameHub hub, {Map<String, String?> equipped = const {}}) {
  var level = hub.startLevel(hubLevelKeys(hubs));
  return showAppSheet<String>(
    context,
    (ctx) => StatefulBuilder(
      builder: (ctx, set) => AppSheetContent(
        title: hub.name.text,
        footer: AppButton.hot(
          key: const ValueKey('games.hub.start'),
          label: 'hub_mix_start'.tr,
          expand: true,
          onPressed: level == null ? null : () => Navigator.of(ctx).pop(level),
        ),
        children: [HubLevelBody(hubs: hubs, hub: hub, value: level, equipped: equipped, onChanged: (v) => set(() => level = v))],
      ),
    ),
  );
}

class HubLevelBody extends StatelessWidget {
  const HubLevelBody({super.key, required this.hubs, required this.hub, this.value, this.onChanged, this.equipped = const {}});

  final GameHubs hubs;
  final GameHub hub;
  final String? value;
  final ValueChanged<String>? onChanged;

  /// What the learner's owl wears.
  final Map<String, String?> equipped;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final keys = hubLevelKeys(hubs);
    final best = hubs.adaptive && hub.skill != null ? hub.startLevel(keys) : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Center(child: GamesOwl(width: 120, equipped: equipped)),
      const SizedBox(height: AppSpace.md),
      Text('hub_mix_pick'.tr, textAlign: TextAlign.center, style: AppType.body(context).copyWith(height: 1.8, color: c.textDark)),
      const SizedBox(height: AppSpace.md),
      GameChoiceGrid(
        keyPrefix: 'games.hub.level',
        value: value,
        onChanged: onChanged,
        items: [
          for (final k in keys)
            (
              key: k,
              title: gameLevelName(k),
              sub: (hub.counts[k]?.total ?? 0) == 0 ? 'hub_mix_none'.tr : hubLevelMeaning(k),
              tag: k == best ? 'hub_mix_suggested'.tr : null,
              enabled: (hub.counts[k]?.total ?? 0) > 0,
            ),
        ],
      ),
      if (hubs.adaptive) ...[
        const SizedBox(height: AppSpace.md),
        Text('hub_mix_adapts'.tr,
            textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: c.textMedium, height: 1.7)),
      ],
    ]);
  }
}

String hubLevelMeaning(String key) => switch (key) {
      'easy' => 'hub_level_easy_sub'.tr,
      'hard' => 'hub_level_hard_sub'.tr,
      'expert' => 'hub_level_expert_sub'.tr,
      _ => 'hub_level_medium_sub'.tr,
    };
