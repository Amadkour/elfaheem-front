// lib/features/games/learner/games_kit.dart — the small pieces the games sub-pages share (Stu2Games: progress,
// champions, challenges, wardrobe). Plain values, kit tokens and tones only.
//
//   GmCard        `.k-card` of the games pages: card colour, the kit line, radius 18 / 24, padding 16 / 20, an
//                 optional wash (a tint fading to the card colour) and an accent border
//   GmCardHead    the card's title row (`.k-ch`) with an optional end widget (a tag, a link, a "?" button)
//   GmTag         `.k-tag`: a small tinted pill (a count, "open" / "closed")
//   GmHeroSeg     `.gm-dseg`: the glass segmented control on a hero
//   GmHeroPill    `.gm-cnt`: a tinted pill on a hero (coins, open challenges)
//   GmAvatar      `.k-av`: an initial (or an icon) in a tone circle, an optional ring
//   GmMedal       `.gm-bdg i`: a 56 px badge medal, gold with a tint ring, grey while locked
//   GmLeaderRow   `.gm-lr`: rank, avatar, name and a meta line, the points; mine tinted grape
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

bool gmPhone(BuildContext context) => MediaQuery.sizeOf(context).width < Breakpoints.mobile;

class GmCard extends StatelessWidget {
  const GmCard({super.key, required this.child, this.wash, this.edge, this.padding});

  final Widget child;

  /// The tint at the top start, fading to the card colour (the design's `linear-gradient(160deg, tint, #fff)`).
  final Color? wash;

  /// A 1.5 px accent border; without one the card stands on its shadow.
  final Color? edge;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final w = MediaQuery.sizeOf(context).width;
    return Container(
      padding: padding ?? EdgeInsets.all(gmPhone(context) ? AppSpace.md : AppSpace.ml),
      decoration: BoxDecoration(
        color: c.cardBg,
        gradient: wash == null
            ? null
            : LinearGradient(begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd, colors: [wash!, c.cardBg]),
        borderRadius: BorderRadius.circular(AppRadius.cardFor(w)),
        border: edge == null ? (c.isDark ? Border.all(color: c.divider, width: AppBorder.hairline) : null) : Border.all(color: edge!, width: AppBorder.strong),
        boxShadow: AppElevation.of(context, 1),
      ),
      child: child,
    );
  }
}

class GmCardHead extends StatelessWidget {
  const GmCardHead({super.key, required this.title, this.trailing, this.subtitle});

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.sm),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Semantics(
                header: true,
                child: Text(title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.tileTitle(context).copyWith(color: context.colors.textDark, fontWeight: FontWeight.w700)),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
          if (trailing != null) ...[const SizedBox(width: AppSpace.xs), trailing!],
        ]),
      );
}

class GmTag extends StatelessWidget {
  const GmTag({super.key, required this.text, required this.tone, this.icon});

  final String text;
  final KitTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm - AppSpace.hair, vertical: AppSpace.xxs),
        decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: AppIconSize.sm, color: tone.ink), const SizedBox(width: AppSpace.xxs)],
          Flexible(
            child: Text(text,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: tone.ink, fontWeight: FontWeight.w700)),
          ),
        ]),
      );
}

class GmHeroSeg extends StatelessWidget {
  const GmHeroSeg({super.key, required this.labels, required this.index, this.onChanged, this.keys, this.expand = false});

  /// The track over the whole row, its options sharing it (a phone).
  final bool expand;
  final List<String> labels;
  final int index;
  final ValueChanged<int>? onChanged;

  /// One key per option (tests).
  final List<Key>? keys;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget fit(Widget child) => expand ? child : FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: child);
    Widget share(Widget child) => expand ? Expanded(child: child) : child;
    return fit(Container(
      padding: const EdgeInsets.all(AppSpace.xxs),
      decoration: BoxDecoration(
        color: c.heroGlass,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
      ),
      child: Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, children: [
        for (final (i, l) in labels.indexed)
          share(
            Semantics(
              button: true,
              selected: i == index,
              child: InkWell(
                key: keys == null || i >= keys!.length ? null : keys![i],
                borderRadius: BorderRadius.circular(AppRadius.pill),
                onTap: onChanged == null ? null : () => onChanged!(i),
                child: Container(
                  constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.xs),
                  alignment: Alignment.center,
                  padding: EdgeInsets.symmetric(horizontal: expand ? AppSpace.xxs : AppSpace.md),
                  decoration: BoxDecoration(
                    color: i == index ? c.cardBg : null,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(l,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.label(context).copyWith(color: i == index ? c.kit.deep : c.onHero, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
          ),
      ]),
    ));
  }
}

class GmHeroPill extends StatelessWidget {
  const GmHeroPill({super.key, required this.icon, required this.text, required this.tone, this.tall = false});

  final IconData icon;
  final String text;
  final KitTone tone;

  /// 44 high (the wardrobe's coins) instead of 38.
  final bool tall;

  @override
  Widget build(BuildContext context) {
    final h = gmPhone(context) ? 34.0 : (tall ? 44.0 : 38.0);
    return Container(
      constraints: BoxConstraints(minHeight: h),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm + AppSpace.hair),
      decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: tone.ink, size: AppIconSize.md),
        const SizedBox(width: AppSpace.xs - AppSpace.hair),
        Flexible(
          child: Text(text,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: tone.ink, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

class GmAvatar extends StatelessWidget {
  const GmAvatar({super.key, required this.text, required this.tone, this.size = 34, this.ring});

  final String text;
  final KitTone tone;
  final double size;
  final Color? ring;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: tone.color,
          border: ring == null ? null : Border.all(color: ring!, width: AppBorder.focus),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.hair),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(text, style: AppType.label(context).copyWith(color: context.colors.onHero, fontWeight: FontWeight.w800, fontSize: size * 0.4)),
          ),
        ),
      );
}

/// The tones avatars take in turn (the design's coloured `.k-av` circles).
List<KitTone> gmAvatarTones(BuildContext context) {
  final kit = context.colors.kit;
  return [kit.accent(AppAccent.grape), kit.accent(AppAccent.sky), kit.accent(AppAccent.pink), kit.accent(AppAccent.mint), kit.accent(AppAccent.sun)];
}

class GmMedal extends StatelessWidget {
  const GmMedal({super.key, required this.icon, required this.earned, this.size = 56});

  final IconData icon;
  final bool earned;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sun = c.kit.accent(AppAccent.sun);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: earned ? null : c.kit.track,
        gradient: earned
            ? LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(sun.color, c.cardBg, 0.3)!, sun.color])
            : null,
        border: Border.all(color: earned ? sun.tint : c.kit.well, width: AppSpace.xxs),
      ),
      child: Icon(earned ? icon : Icons.lock_rounded, size: size * 0.42, color: earned ? sun.ink : c.textMedium),
    );
  }
}

class GmLeaderRow extends StatelessWidget {
  const GmLeaderRow({
    super.key,
    required this.rank,
    required this.name,
    required this.points,
    required this.tone,
    this.meta,
    this.me = false,
    this.initial,
  });

  final int? rank;
  final String name;
  final String? meta;
  final int points;
  final KitTone tone;
  final bool me;
  final String? initial;

  static const double _rank = 30, _av = 34;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final grape = c.kit.accent(AppAccent.grape);
    final shown = me ? t('أنت', 'You') : (name.isEmpty ? t('لاعب', 'Player') : name);
    return Semantics(
      label: [if (rank != null) t('المركز ${appNumber(rank!)}', 'Rank $rank'), shown, ?meta, appNumber(points)].join(', '),
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.only(top: AppSpace.xxs),
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
        decoration: me
            ? BoxDecoration(
                color: grape.tint,
                borderRadius: BorderRadius.circular(AppRadius.nav),
                border: Border.all(color: grape.color.withValues(alpha: .3), width: AppBorder.line),
              )
            : null,
        child: Row(children: [
          SizedBox(
            width: _rank,
            child: Text(rank == null ? '-' : appNumber(rank!),
                textAlign: TextAlign.center, style: AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: AppSpace.sm),
          GmAvatar(text: initial ?? (shown.isEmpty ? '?' : shown.characters.first), tone: me ? grape : tone, size: _av),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(shown,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
              if (meta != null && meta!.isNotEmpty) Text(meta!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
          const SizedBox(width: AppSpace.xs),
          Text(appNumber(points), style: AppType.label(context).copyWith(color: me ? grape.ink : c.textMedium, fontWeight: FontWeight.w800)),
        ]),
      ),
    );
  }
}
