// exam_ui.dart: the small pieces the teacher's older exam pages still name (ExamCard, ExamChip, HeroStat …), drawn by
// the design kit. The student's exam pages do not use them: they are built from the kit and the sitting's own parts
// (stu_exam_sit.dart, stu_exam_parts.dart). New code takes the kit's widgets directly.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppEase;

/// A text style at [size] in the person's font.
TextStyle examT(double size, {FontWeight w = FontWeight.w500, Color? c, double? h}) => appText(size, w: w, c: c, h: h);

// ── cards ──

/// A kit card; [borderColor] edges it (the state of what it holds).
class ExamCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? borderColor;
  final double radius;

  const ExamCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.onTap,
    this.borderColor,
    this.radius = AppRadius.card,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shape = BorderRadius.circular(radius);
    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: Material(
        color: c.cardBg,
        shape: RoundedRectangleBorder(borderRadius: shape, side: BorderSide(color: borderColor ?? c.kit.line, width: AppBorder.strong)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding ?? EdgeInsets.zero, child: child)),
      ),
    );
  }
}

/// A figure on a hero: the glyph, the number, its label (inside a Row).
class HeroStat extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String value, label;

  const HeroStat({
    super.key,
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm, horizontal: AppSpace.xs),
        decoration: BoxDecoration(
          color: c.heroGlass,
          borderRadius: BorderRadius.circular(AppRadius.tile),
          border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
        ),
        child: Column(children: [
          Icon(icon, color: color, size: AppIconSize.md),
          const SizedBox(height: AppSpace.xxs),
          FittedBox(fit: BoxFit.scaleDown, child: Text(appDigits(value), style: AppType.figure(context).copyWith(color: c.onHero))),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
        ]),
      ),
    );
  }
}

// ── ring, bar ──

/// A ring that draws in; [value] is 0..100. [color] null: the on-hero ink (a ring on a hero).
class ExamRing extends StatelessWidget {
  final double value;
  final double size;
  final double stroke;
  final Color? color;
  final Color? track;
  final Widget? center;
  final bool showPercent;

  const ExamRing({
    super.key,
    required this.value,
    required this.size,
    this.stroke = 10,
    this.color,
    this.track,
    this.center,
    this.showPercent = true,
  });

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.colors.onHero;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: (value / 100).clamp(0.0, 1.0)),
      duration: AppMotion.of(context).slow,
      curve: AppEase.out,
      builder: (_, v, _) => SizedBox.square(
        dimension: size,
        child: Stack(alignment: Alignment.center, children: [
          Positioned.fill(
            child: CircularProgressIndicator(
                value: v, strokeWidth: stroke, strokeCap: StrokeCap.round, color: color, backgroundColor: track ?? color.withValues(alpha: .16)),
          ),
          center ?? (showPercent ? Text(appPercent(v * 100), style: examT(size * .24, w: FontWeight.w700, c: color)) : const SizedBox.shrink()),
        ]),
      ),
    );
  }
}

/// A thin bar; [pct] is 0..100.
class ExamBar extends StatelessWidget {
  final double pct;
  final Color color;
  final double height;

  const ExamBar({super.key, required this.pct, required this.color, this.height = 7});

  @override
  Widget build(BuildContext context) => AppProgressBar(value: pct, color: color, height: height);
}

// ── chips, tiles ──

/// A fact as a tinted pill with its glyph.
class ExamChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const ExamChip(this.icon, this.label, this.color, {super.key});

  @override
  Widget build(BuildContext context) => _TintPill(label, color, icon: icon);
}

/// A state as a tinted pill ([filled]: on the tone itself).
class ExamBadge extends StatelessWidget {
  final String text;
  final Color color;
  final bool filled;

  const ExamBadge(this.text, this.color, {super.key, this.filled = false});

  @override
  Widget build(BuildContext context) => _TintPill(text, color, filled: filled);
}

class _TintPill extends StatelessWidget {
  const _TintPill(this.text, this.color, {this.icon, this.filled = false});

  final String text;
  final Color color;
  final IconData? icon;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final fill = filled ? color : appTintOn(context, color);
    final ink = filled ? appInkOnFill(context, color) : appInkOn(context, color, fill);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: AppIconSize.xs, color: ink), const SizedBox(width: AppSpace.xxs)],
        Flexible(
          child: Text(appDigits(text), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: ink, fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}

/// A glyph in a tinted rounded box.
class IconTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;

  const IconTile(this.icon, this.color, {super.key, this.size = AppTouch.min});

  @override
  Widget build(BuildContext context) {
    final tint = appTintOn(context, color);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(AppRadius.glyph)),
      child: Icon(icon, color: appInkOn(context, color, tint), size: size * .5),
    );
  }
}

// ── tabs ──

Widget examTab(IconData icon, String text) => Tab(
      height: 42,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: AppIconSize.sm),
        const SizedBox(width: AppSpace.xs),
        // at 320 px with large text "Student Results" overflowed its half of the bar (layout harness)
        Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis)),
      ]),
    );

/// The segmented tabs over a TabController: the open one is a white pill on the track.
class ExamTabBar extends StatelessWidget {
  final TabController controller;
  final List<Widget> tabs;
  final bool scrollable;

  const ExamTabBar({
    super.key,
    required this.controller,
    required this.tabs,
    this.scrollable = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.kit.track,
      shape: const StadiumBorder(),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.xxs),
        child: TabBar(
          controller: controller,
          isScrollable: scrollable,
          tabAlignment: scrollable ? TabAlignment.start : null,
          dividerColor: Colors.transparent,
          indicatorSize: TabBarIndicatorSize.tab,
          splashBorderRadius: BorderRadius.circular(AppRadius.pill),
          indicator: ShapeDecoration(color: c.cardBg, shape: const StadiumBorder()),
          labelColor: c.primary,
          unselectedLabelColor: c.textMedium,
          labelStyle: AppType.label(context).copyWith(fontWeight: FontWeight.w700),
          unselectedLabelStyle: AppType.label(context),
          tabs: tabs,
        ),
      ),
    );
  }
}

class ExamTabsDelegate extends SliverPersistentHeaderDelegate {
  final TabController controller;
  final List<Widget> tabs;
  final bool scrollable;

  ExamTabsDelegate({
    required this.controller,
    required this.tabs,
    this.scrollable = false,
  });

  @override
  double get minExtent => 70;
  @override
  double get maxExtent => 70;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) => Container(
        color: context.colors.pinnedBackground,
        padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xs),
        child: ExamTabBar(controller: controller, tabs: tabs, scrollable: scrollable),
      );

  @override
  bool shouldRebuild(covariant ExamTabsDelegate old) => true;
}

// ── empty, error ──

class ExamEmpty extends StatelessWidget {
  final IconData icon;
  final String text;
  const ExamEmpty({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => AppEmpty(icon: icon, title: text, tone: AppBlockTone.emerald);
}

/// The kit's failed state: the message and a retry.
class ExamError extends StatelessWidget {
  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  const ExamError({
    super.key,
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) => AppEmpty(
        icon: Icons.wifi_off_rounded,
        title: message,
        actionLabel: retryLabel,
        actionIcon: Icons.refresh_rounded,
        onAction: onRetry,
      );
}
