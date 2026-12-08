// lib/features/nahw/nahw_home_parts.dart — the parts of the grammar home that come from the path (hubs B5):
//
//   nahwLevelsOf        the path's levels as the list the home draws (rules' lessons in order, then the others)
//   nahwLockWhy         what opens a locked level, in words
//   NahwDoors           Review (with the count of rules due), Games, Teachers
//   NahwStageButton     "Stage: Middle school", opens the picker
//   showNahwStageSheet  the stage picker (the look of Stu2Games `sheet-age`, 107)
//   NahwLevelTestRow    the level's test at the foot of its card: what it is, the best so far, passed
//   NahwBandStore       the stage the student chose, remembered on the device per account
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/games/learner/games_owl.dart' show GamesOwl;
import 'package:flutter_education_app/features/hubs/nahw_hub.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'nahw_models.dart';
import 'nahw_review_page.dart' show nahwDueText;
import 'nahw_test_page.dart' show nahwQuestionsText;

/// The path's levels as NahwLevel (the home's list): the rules' lessons in their order, then the lessons of no rule.
List<NahwLevel> nahwLevelsOf(NahwPath path) => [
      for (final l in path.levels)
        NahwLevel(
          id: l.id,
          key: l.key,
          titleAr: l.title.ar,
          titleEn: l.title.en,
          total: l.total,
          completed: l.completed,
          lessons: [for (final r in l.rules) ...r.lessons, ...l.lessons],
        ),
    ];

/// Why [level] is locked: the level before it opens it. Null = it is open.
String? nahwLockWhy(NahwPath path, NahwPathLevel level) {
  if (!level.locked) return null;
  final i = path.levels.indexWhere((l) => l.id == level.id);
  if (i < 1) return 'nh_locked'.tr;
  final before = path.levels[i - 1];
  // the test is the short way; without one the lessons are the only way
  return (before.test.available ? 'nh_lock_test' : 'nh_lock_lessons').tr.replaceAll('{l}', before.title.text);
}

/// A stage's name; [country] (EG, SA, …) names the middle years the way its schools do.
String nahwBandName(String band, {String? country}) => band == 'middle' && country != 'EG'
    ? (country == null || country.isEmpty ? 'nh_band_middle' : 'nh_band_middle_gulf').tr
    : (band == 'middle' ? 'nh_band_middle_eg' : 'nh_band_$band').tr;

class NahwBandStore {
  NahwBandStore._();

  /// Test hook.
  static Future<SharedPreferences> Function() prefs = SharedPreferences.getInstance;

  static String _key(String user) => 'nahw_band_$user';

  static Future<String?> read(String user) async {
    try {
      final b = (await prefs()).getString(_key(user));
      return kNahwBands.contains(b) ? b : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(String user, String band) async {
    try {
      await (await prefs()).setString(_key(user), band);
    } catch (_) {}
  }
}

// ── the doors ────────────────────────────────────────────────────────────────

class NahwDoors extends StatelessWidget {
  const NahwDoors({super.key, this.review, this.onReview, this.onGames, this.onTeachers});

  /// The rules due (null: the review is off, no door).
  final NahwReviewCount? review;
  final VoidCallback? onReview, onGames, onTeachers;

  @override
  Widget build(BuildContext context) {
    final due = review?.due ?? 0;
    final tiles = [
      if (review != null && onReview != null)
        _Door(
          key: const ValueKey('nahw.door.review'),
          icon: Icons.replay_rounded,
          accent: AppAccent.sun,
          title: 'nh_door_review'.tr,
          sub: due > 0 ? nahwDueText(due) : 'nh_door_review_none'.tr,
          badge: due,
          onTap: onReview!,
        ),
      if (onGames != null)
        _Door(
          key: const ValueKey('nahw.door.games'),
          icon: Icons.sports_esports_outlined,
          accent: AppAccent.grape,
          title: 'nh_door_games'.tr,
          sub: 'nh_door_games_sub'.tr,
          onTap: onGames!,
        ),
      if (onTeachers != null)
        _Door(
          key: const ValueKey('nahw.door.teachers'),
          icon: Icons.person_search_outlined,
          accent: AppAccent.sky,
          title: 'nh_door_teachers'.tr,
          sub: 'nh_door_teachers_sub'.tr,
          onTap: onTeachers!,
        ),
    ];
    if (tiles.isEmpty) return const SizedBox.shrink();
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, w) in tiles.indexed) ...[if (i > 0) const SizedBox(width: AppSpace.sm), Expanded(child: w)],
      ]),
    );
  }
}

class _Door extends StatelessWidget {
  const _Door({super.key, required this.icon, required this.accent, required this.title, required this.sub, required this.onTap, this.badge = 0});

  final IconData icon;
  final AppAccent accent;
  final String title, sub;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final box = AppIconBox(icon: icon, tone: c.kit.accent(accent));
    final mark = badge > 0 ? AppCountBadge(count: badge, child: box) : box;
    final name = Text(title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: wide ? TextAlign.start : TextAlign.center,
        style: AppType.tileTitle(context).copyWith(color: c.textDark));
    return Semantics(
      button: true,
      label: '$title، $sub',
      excludeSemantics: true,
      onTap: onTap,
      child: AppCard(
        padding: wide ? null : const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.sm),
        onTap: onTap,
        child: wide
            ? Row(children: [
                mark,
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                    name,
                    Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
                  ]),
                ),
              ])
            : Column(mainAxisSize: MainAxisSize.min, children: [mark, const SizedBox(height: AppSpace.xs), name]),
      ),
    );
  }
}

// ── the stage ────────────────────────────────────────────────────────────────

class NahwStageButton extends StatelessWidget {
  const NahwStageButton({super.key, required this.name, required this.onTap});

  /// The stage's name; null = not chosen yet.
  final String? name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppButton.ghost(
        key: const ValueKey('nahw.stage'),
        label: name == null ? 'nh_stage_pick'.tr : 'nh_stage'.tr.replaceAll('{s}', name!),
        icon: Icons.school_outlined,
        trailingIcon: Icons.expand_more_rounded,
        size: AppButtonSize.sm,
        onPressed: onTap,
      );
}

/// Asks for the stage; null = closed without a choice.
Future<String?> showNahwStageSheet(BuildContext context, {required List<({String key, int rules})> bands, String? value, String? mine, String? country}) {
  String? pick = value;
  return showAppSheet<String>(
    context,
    (ctx) => StatefulBuilder(
      builder: (ctx, set) => AppSheetContent(
        title: 'nh_stage_title'.tr,
        footer: AppButton.primary(
          key: const ValueKey('nahw.stage.go'),
          label: 'nh_stage_go'.tr,
          size: AppButtonSize.lg,
          expand: true,
          onPressed: pick == null ? null : () => Navigator.of(ctx).pop(pick),
        ),
        children: [NahwStageChoices(bands: bands, value: pick, mine: mine, country: country, onChanged: (b) => set(() => pick = b))],
      ),
    ),
  );
}

/// The sheet's body with plain values: the owl, one line, a tile per stage (two by two; a last odd one is full width).
class NahwStageChoices extends StatelessWidget {
  const NahwStageChoices({super.key, required this.bands, required this.value, required this.onChanged, this.mine, this.country});

  final List<({String key, int rules})> bands;
  final String? value, mine, country;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget tile(({String key, int rules}) b) {
      final on = value == b.key;
      final r = BorderRadius.circular(AppRadius.tile);
      final rules = countText(b.rules, ar1: 'قاعدة واحدة', ar2: 'قاعدتان', arFew: '{n} قواعد', arMany: '{n} قاعدة', en1: '1 rule', en: '{n} rules');
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: Material(
            color: on ? c.primaryWash : c.cardBg,
            shape: RoundedRectangleBorder(borderRadius: r, side: BorderSide(color: on ? c.primary : c.kit.line, width: AppBorder.focus)),
            child: InkWell(
              key: ValueKey('nahw.stage.${b.key}'),
              borderRadius: r,
              onTap: () => onChanged?.call(b.key),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.md),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(nahwBandName(b.key, country: country), textAlign: TextAlign.center, style: AppType.section(context)),
                  const SizedBox(height: AppSpace.xxs),
                  Text(b.key == mine ? '$rules${AppConfig.lang == 'ar' ? '، ' : ', '}${'nh_stage_mine'.tr}' : rules,
                      textAlign: TextAlign.center, style: AppType.label(context).copyWith(color: c.textMedium)),
                ]),
              ),
            ),
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      const Center(child: GamesOwl(accent: AppAccent.sky)),
      const SizedBox(height: AppSpace.md),
      Text('nh_stage_sub'.tr, textAlign: TextAlign.center, style: AppType.body(context).copyWith(height: 1.8, color: c.textDark)),
      const SizedBox(height: AppSpace.md),
      for (var i = 0; i < bands.length; i += 2) ...[
        if (i > 0) const SizedBox(height: AppSpace.sm),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            tile(bands[i]),
            if (i + 1 < bands.length) ...[const SizedBox(width: AppSpace.sm), tile(bands[i + 1])],
          ]),
        ),
      ],
    ]);
  }
}

// ── the level's test ─────────────────────────────────────────────────────────

class NahwLevelTestRow extends StatelessWidget {
  const NahwLevelTestRow({super.key, required this.level, required this.onTap});

  final NahwPathLevel level;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final x = level.test;
    final sep = AppConfig.lang == 'ar' ? '، ' : ', ';
    final best = x.bestPercent == null ? null : 'sd_nahw_best'.tr.replaceAll('{n}', appDigits('${x.bestPercent}'));
    final sub = x.passed
        ? (best ?? '')
        : [nahwQuestionsText(x.questions), best ?? appDigits('nh_test_pass'.tr.replaceAll('{p}', '${x.passPercent}'))].join(sep);
    final tone = x.passed ? kit.ok : AppAreaScope.of(context).tone;
    final r = BorderRadius.circular(AppRadius.tile);
    return Semantics(
      button: true,
      label: ['nh_test_title'.tr, if (sub.isNotEmpty) sub, if (x.passed) 'nh_passed'.tr].join(sep),
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: tone.tint,
        borderRadius: r,
        child: InkWell(
          key: ValueKey('nahw.level.${level.id}.test'),
          borderRadius: r,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.primary),
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.sm),
              child: Row(children: [
                Icon(x.passed ? Icons.emoji_events_rounded : Icons.flag_rounded, size: AppIconSize.lg, color: appInkOn(context, tone.ink, tone.tint)),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text('nh_test_title'.tr, style: AppType.tileTitle(context).copyWith(color: appInkOn(context, c.textDark, tone.tint))),
                    if (sub.isNotEmpty) Text(sub, style: AppType.meta(context).copyWith(color: appInkOn(context, c.textMedium, tone.tint))),
                  ]),
                ),
                const SizedBox(width: AppSpace.xs),
                if (x.passed)
                  AppStatusBadge(label: 'nh_passed'.tr, accent: AppAccent.mint)
                else
                  Icon(Icons.chevron_right_rounded, color: appInkOn(context, c.textMedium, tone.tint)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
