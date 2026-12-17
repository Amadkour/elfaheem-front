// lib/features/org/showcase/sc_cards.dart — the Projects Showcase's cards (SHOWCASE_PLAN §6.1), every one plain values:
//
//   ScCover          a project's cover at an aspect ratio: the picture, else CourseCoverArt(seed: id) (no stock art)
//   ScAwardRibbon    the gold award pill (blockGold, the accent's ink at AA); `corner:` for a card's cover
//   ScTeamLine       «أحمد علي، منى سعيد و3 أعضاء آخرين» / «فريق من 4 طلاب» — hidden names never drawn
//   ScLikeCount      ♥ + the compact count (99,999 → 100K)
//   ScProjectCard    a shelf / grid card: 16:10 cover, award corner, 2-line title (the room for two lines is always
//                    kept, so a row of cards ends on one line), team line, ≤ 2 tags, ♥ count
//   ScFeaturedCard   the main display's card: 16:9 cover, gold ribbon, title in AppType.display (large) / headline,
//                    team line, chips department · level · year
//   ScShelfView      a shelf: header (title, count, «عرض الكل») over the cards standing on a thin plank with a petrol
//                    shadow (an echo of StoreBookShelf, drawn here); phones show ~1.6 cards, wide windows 4–5
//
// Colours are roles (context.colors / AppBlockColors), sizes tokens. Layout test: test/ui/showcase_layout_test.dart.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/course_list_card.dart' show CourseCoverArt;
import 'package:flutter_education_app/utils/widget/app_network_image.dart';

import '../../../core/plural.dart';
import '../../admin/admin_common.dart' show t;
import 'sc_models.dart';

/// The height [lines] lines of [style] take under the person's text scale (so a box keeps room for two lines of a
/// title even when it holds one, and a row of cards ends on one line).
double scLinesHeight(BuildContext context, TextStyle style, int lines) {
  final tp = TextPainter(
    text: TextSpan(text: List.filled(lines, 'Ág').join('\n'), style: style),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: lines,
  )..layout();
  final h = tp.height;
  tp.dispose();
  return h.ceilToDouble();
}

/// «2026/2027 · الفرقة الرابعة» for a screen reader / one line.
String scChipsLine(ScCard c) => c.chips.join(' · ');

// ── cover ───────────────────────────────────────────────────────────────────

/// The cover of [card] at [aspect] (width / height). No picture → the drawn book cover, toned by the project.
class ScCover extends StatelessWidget {
  const ScCover({super.key, required this.id, required this.title, this.url, this.aspect = 16 / 10, this.radius});

  ScCover.of(ScCard card, {Key? key, double aspect = 16 / 10, BorderRadius? radius})
      : this(key: key, id: card.id, title: card.title, url: card.coverUrl, aspect: aspect, radius: radius);

  final int id;
  final String title;
  final String? url;
  final double aspect;
  final BorderRadius? radius;

  @override
  Widget build(BuildContext context) {
    final art = CourseCoverArt(seed: id, label: title, toneKey: 'showcase-$id');
    final u = url?.trim() ?? '';
    final pic = u.isEmpty ? art : AppNetworkImage(url: u, fallback: art);
    return ClipRRect(
      borderRadius: radius ?? BorderRadius.zero,
      child: AspectRatio(aspectRatio: aspect, child: SizedBox.expand(child: pic)),
    );
  }
}

// ── small parts ─────────────────────────────────────────────────────────────

/// The gold award pill. [corner] = the small one that sits on a card's cover (a hairline lifts it off the picture).
class ScAwardRibbon extends StatelessWidget {
  const ScAwardRibbon({super.key, required this.label, this.corner = false});

  ScAwardRibbon.of(ScAward award, {Key? key, bool corner = false}) : this(key: key, label: award.label, corner: corner);

  final String label;
  final bool corner;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final gold = AppBlockColors.of(context, AppBlockTone.gold);
    final ink = gold.accentInk(c.accent2);
    final style = (corner ? AppType.overline(context) : AppType.label(context)).copyWith(color: ink);
    return Semantics(
      label: t('تكريم: $label', 'Award: $label'),
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: corner ? AppWidth.chip + AppSpace.xxl : AppWidth.control),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: gold.surface,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: corner ? c.cardBg : (gold.border ?? gold.surface), width: AppBorder.hairline),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: corner ? AppSpace.xs : AppSpace.sm, vertical: AppSpace.xxs),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.workspace_premium_rounded, size: corner ? AppIconSize.xs : AppIconSize.sm, color: ink),
              const SizedBox(width: AppSpace.xxs),
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The team in one line (the model already masks hidden names). Empty → nothing.
class ScTeamLine extends StatelessWidget {
  const ScTeamLine({super.key, required this.line, this.color});

  final String line;

  /// The ink (default: the muted text role).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (line.trim().isEmpty) return const SizedBox.shrink();
    final ink = color ?? context.colors.textMedium;
    return Row(children: [
      Icon(Icons.groups_rounded, size: AppIconSize.sm, color: ink),
      const SizedBox(width: AppSpace.xxs),
      Expanded(
        child: Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: ink)),
      ),
    ]);
  }
}

/// ♥ and the compact count.
class ScLikeCount extends StatelessWidget {
  const ScLikeCount({super.key, required this.count, this.liked = false});

  final int count;
  final bool liked;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = liked ? c.danger : c.textMedium;
    return Semantics(
      label: countText(count,
          ar1: 'إعجاب واحد', ar2: 'إعجابان', arFew: '{n} إعجابات', arMany: '{n} إعجابًا', en1: '1 like', en: '{n} likes'),
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: AppIconSize.sm, color: ink),
        const SizedBox(width: AppSpace.xxs),
        Text(appCompactNumber(count), style: AppType.meta(context).copyWith(color: ink)),
      ]),
    );
  }
}

/// A small quiet tag pill (one line).
class ScTag extends StatelessWidget {
  const ScTag({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppWidth.chip),
      child: DecoratedBox(
        decoration: BoxDecoration(color: c.inputBg, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppBorder.focus),
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
        ),
      ),
    );
  }
}

/// A chip of the project page / featured card: department, level, year, course.
class ScInfoChip extends StatelessWidget {
  const ScInfoChip({super.key, required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppWidth.control),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.cardBg,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: c.divider, width: AppBorder.hairline),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[
              Icon(icon, size: AppIconSize.sm, color: c.primary),
              const SizedBox(width: AppSpace.xxs),
            ],
            Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark)),
            ),
          ]),
        ),
      ),
    );
  }
}

// ── the project card ────────────────────────────────────────────────────────

/// One project on a shelf or in the grid. Its height does not depend on the title's length (two lines are kept).
class ScProjectCard extends StatelessWidget {
  const ScProjectCard({super.key, required this.card, this.onTap, this.selected = false});

  final ScCard card;
  final VoidCallback? onTap;

  /// The open project of a split view.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final titleStyle = AppType.bodyStrong(context).copyWith(color: c.textDark);
    final award = card.topAward;
    final tags = card.tags.take(2).toList();
    final radius = BorderRadius.circular(AppRadius.card);
    final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Stack(children: [
        ScCover.of(card, radius: BorderRadius.vertical(top: Radius.circular(AppRadius.card))),
        if (award != null)
          PositionedDirectional(top: AppSpace.xs, start: AppSpace.xs, end: AppSpace.xs, child: Align(
            alignment: AlignmentDirectional.topStart,
            child: ScAwardRibbon.of(award, corner: true),
          )),
      ]),
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.sm, AppSpace.sm, AppSpace.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            height: scLinesHeight(context, titleStyle, 2),
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: Text(card.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: titleStyle),
            ),
          ),
          const SizedBox(height: AppSpace.xxs),
          SizedBox(height: scLinesHeight(context, AppType.meta(context), 1), child: ScTeamLine(line: card.teamLine)),
          const SizedBox(height: AppSpace.xs),
          Row(children: [
            Expanded(
              child: Row(children: [
                for (var i = 0; i < tags.length; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpace.xxs),
                  Flexible(child: ScTag(label: tags[i])),
                ],
              ]),
            ),
            const SizedBox(width: AppSpace.xs),
            ScLikeCount(count: card.likesCount, liked: card.liked),
          ]),
        ]),
      ),
    ]);
    return Semantics(
      button: onTap != null,
      selected: selected,
      label: [card.title, card.teamLine, if (award != null) award.label].where((s) => s.isNotEmpty).join('، '),
      child: Material(
        color: c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: selected ? c.primary : c.divider, width: selected ? AppBorder.strong : AppBorder.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: body),
      ),
    );
  }
}

// ── the featured card ───────────────────────────────────────────────────────

/// A card of the main display. [large] = the big one of a wide row (display title); else a headline title.
class ScFeaturedCard extends StatelessWidget {
  const ScFeaturedCard({super.key, required this.card, this.onTap, this.large = false, this.compact = false, this.aspect = 16 / 9});

  final ScCard card;
  final VoidCallback? onTap;
  final bool large;

  /// The cover beside the text (the two stacked cards next to the large one on a wide row).
  final bool compact;
  final double aspect;

  /// The height of the text part under the cover (title 2 lines, team line, chips) at the person's text scale.
  static double textHeight(BuildContext context, {bool large = false}) {
    final title = large ? AppType.display(context) : AppType.section(context);
    return AppSpace.md * 2 +
        scLinesHeight(context, title, 2) +
        AppSpace.xs +
        scLinesHeight(context, AppType.meta(context), 1) +
        AppSpace.sm +
        scLinesHeight(context, AppType.label(context), 1) +
        AppSpace.xxs * 2 +
        AppBorder.hairline * 2;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final titleStyle = (large ? AppType.display(context) : AppType.section(context)).copyWith(color: c.textDark);
    final award = card.topAward;
    final chips = card.chips;
    final radius = BorderRadius.circular(AppRadius.block);
    return Semantics(
      button: onTap != null,
      label: [card.title, card.teamLine, if (award != null) award.label, scChipsLine(card)].where((s) => s.isNotEmpty).join('، '),
      child: Material(
        color: c.cardBg,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.divider, width: AppBorder.hairline)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Flex(
              direction: compact ? Axis.horizontal : Axis.vertical,
              crossAxisAlignment: compact ? CrossAxisAlignment.start : CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
            Flexible(flex: compact ? 2 : 0, fit: FlexFit.loose, child: Stack(children: [
              ScCover.of(card, aspect: compact ? 1 : aspect),
              if (award != null)
                PositionedDirectional(
                  top: AppSpace.sm,
                  start: AppSpace.sm,
                  end: AppSpace.sm,
                  child: Align(alignment: AlignmentDirectional.topStart, child: ScAwardRibbon.of(award, corner: compact)),
                ),
            ])),
            Flexible(flex: compact ? 3 : 0, fit: FlexFit.loose, child: Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                SizedBox(
                  height: scLinesHeight(context, titleStyle, 2),
                  child: Align(
                    alignment: AlignmentDirectional.topStart,
                    child: Text(card.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: titleStyle),
                  ),
                ),
                const SizedBox(height: AppSpace.xs),
                SizedBox(height: scLinesHeight(context, AppType.meta(context), 1), child: ScTeamLine(line: card.teamLine)),
                const SizedBox(height: AppSpace.sm),
                SizedBox(
                  height: scLinesHeight(context, AppType.label(context), 1) + AppSpace.xxs * 2 + AppBorder.hairline * 2,
                  child: ClipRect(
                    child: Row(children: [
                      for (var i = 0; i < chips.length; i++) ...[
                        if (i > 0) const SizedBox(width: AppSpace.xxs),
                        Flexible(child: ScInfoChip(label: chips[i])),
                      ],
                    ]),
                  ),
                ),
              ]),
            )),
          ]),
        ),
      ),
    );
  }
}

// ── the shelf ───────────────────────────────────────────────────────────────

/// One shelf of the main page (plain values): a header and the cards on a plank, scrolling sideways.
class ScShelfView extends StatelessWidget {
  const ScShelfView({
    super.key,
    required this.title,
    required this.items,
    this.total = 0,
    this.onOpen,
    this.onSeeAll,
  });

  final String title;
  final List<ScCard> items;

  /// Every published project of the shelf (the server sends at most 10 cards).
  final int total;
  final ValueChanged<ScCard>? onOpen;
  final VoidCallback? onSeeAll;

  /// The card width for a shelf [width] wide: ~1.6 cards on a phone, 4–5 on a wide window.
  static double cardWidth(double width) {
    if (width < AppWidth.phoneMax) return math.max(AppDashSize.courseTile - AppSpace.xl, (width - AppSpace.md) / 1.6);
    final n = width >= AppWidth.content.max ? 4.6 : (width >= AppWidth.reading.max ? 3.6 : 2.6);
    return math.max(AppDashSize.courseTile, (width - AppSpace.md) / n);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final count = countText(total,
        ar1: 'مشروع واحد', ar2: 'مشروعان', arFew: '{n} مشاريع', arMany: '{n} مشروعًا', en1: '1 project', en: '{n} projects');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (title.isNotEmpty) ...[
      Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.textDark)),
            if (total > 0) Text(count, style: AppType.meta(context)),
          ]),
        ),
        if (onSeeAll != null && total > 0) ...[
          const SizedBox(width: AppSpace.xs),
          AppButton.ghost(label: t('عرض الكل', 'See all'), trailingIcon: Icons.arrow_forward_rounded, onPressed: onSeeAll),
        ],
      ]),
      const SizedBox(height: AppSpace.sm),
      ],
      LayoutBuilder(builder: (context, box) {
        final w = cardWidth(box.maxWidth);
        final row = Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.xxs, AppSpace.xxs, AppSpace.xxs, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpace.md),
              SizedBox(
                width: w,
                child: ScProjectCard(
                  key: ValueKey('sc.card.${items[i].id}'),
                  card: items[i],
                  onTap: onOpen == null ? null : () => onOpen!(items[i]),
                ),
              ),
            ],
          ]),
        );
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          AppHScroll(padding: EdgeInsets.zero, thumbVisibility: false, child: row),
          const ScPlank(),
        ]);
      }),
    ]);
  }
}

/// The thin plank under a shelf: a lit top edge over the primary's deep tone, with a soft petrol shadow.
class ScPlank extends StatelessWidget {
  const ScPlank({super.key});

  static const double depth = AppSpace.xs;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = Color.lerp(c.cardBg, c.primary, c.isDark ? 0.45 : 0.18)!;
    final edge = Color.lerp(c.cardBg, c.primaryDark, c.isDark ? 0.6 : 0.34)!;
    return ExcludeSemantics(
      child: Container(
        height: depth,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppSpace.xxs),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, edge]),
          boxShadow: [
            BoxShadow(
              color: c.primaryDark.withValues(alpha: c.isDark ? 0.5 : 0.22),
              blurRadius: AppSpace.sm,
              offset: const Offset(0, AppSpace.xxs),
            ),
          ],
        ),
      ),
    );
  }
}

/// The loading shape of a shelf (warm bones).
class ScShelfSkeleton extends StatelessWidget {
  const ScShelfSkeleton({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final w = ScShelfView.cardWidth(box.maxWidth);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          const AppSkeletonBox(width: AppWidth.chip, height: AppSpace.md),
          const SizedBox(height: AppSpace.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            child: Row(children: [
              for (var i = 0; i < 5; i++) ...[
                if (i > 0) const SizedBox(width: AppSpace.md),
                AppSkeletonBox(width: w, height: w * 10 / 16 + AppSpace.xxxl, radius: AppRadius.card),
              ],
            ]),
          ),
        ]);
      });
}
