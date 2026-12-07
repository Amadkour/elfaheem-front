// lib/features/auth/auth_gate.dart — the parent's way in (Pa2Gate): a calmer frame than the student's auth pages.
//
//   AuthGateLayout   the dark bar (round back, the page's name and its line, the brand at the far end), the hero with
//                    the labelled steps, and ONE wide card riding up over it. The same on phone and web, only wider.
//   GateTile         a choice: the glyph above the words, a round mark in the far corner
//   GateTiles        the tiles in equal-height rows
//   GateNav          the card's foot: the step before at the start, the way forward at the end
//   GateTick         the round green "done" mark
//
// Plain values in, callbacks out; every page wears the parent's role colours.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppJelly;
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;

import 'auth_shell.dart' show AuthBodyBuilder;
import 'auth_widgets.dart' show AuthBrandName, AuthEntrance, AuthGhostButton, AuthLogoTile;

/// The card and the hero's words share this width (`.gt-in`).
const double kGateWidth = 1000;

bool gateWide(BuildContext context) => MediaQuery.sizeOf(context).width >= Breakpoints.mobile;

/// The card's section titles (19).
TextStyle gateSection(BuildContext context) => AppType.heading(context, optical: 19, sans: 18).copyWith(height: 1.4);

class AuthGateLayout extends StatelessWidget {
  const AuthGateLayout({
    super.key,
    required this.barTitle,
    required this.title,
    required this.body,
    this.barLine,
    this.kicker,
    this.subtitle,
    this.steps = const [],
    this.at = 0,
    this.onBack,
    this.showBack,
    this.actions,
    this.footer,
  });

  final String barTitle;
  final String? barLine;
  final String? kicker;
  final String title;
  final String? subtitle;

  /// The steps' names under the bars; [at] is the one being answered (`steps.length` = all done).
  final List<String> steps;
  final int at;

  /// null = pop the page, when there is one under it.
  final VoidCallback? onBack;
  final bool? showBack;

  /// Language and help: they sit under the card (the bar's far end carries the brand).
  final Widget? actions;
  final Widget? footer;
  final AuthBodyBuilder body;

  @override
  Widget build(BuildContext context) => AppAreaScope.role(
        role: AppRoleAccent.parent,
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: Builder(builder: _page),
        ),
      );

  Widget _page(BuildContext context) {
    final mq = MediaQuery.of(context);
    final wide = gateWide(context);
    final gutter = wide ? AppSpace.lg : AppSpace.md;
    final back = showBack ?? (onBack != null || (ModalRoute.of(context)?.canPop ?? false));
    Widget inner(Widget child, double side) => Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: kGateWidth + 2 * side),
            child: Padding(padding: EdgeInsets.symmetric(horizontal: side), child: child),
          ),
        );
    const overlap = AppDashSize.avatar; // 72
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _GateBar(title: barTitle, line: barLine, back: back, onBack: onBack, gutter: gutter),
      Expanded(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.only(bottom: mq.padding.bottom + AppSpace.xxl),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AppHeroOverlap(
              overlap: overlap,
              hero: AppHeroSurface(
                shapes: false,
                child: Padding(
                  padding: EdgeInsets.only(
                      top: wide ? AppSpace.xl - AppSpace.hair : AppSpace.ml, bottom: overlap + (wide ? AppSpace.xl - AppSpace.xxs : AppSpace.md)),
                  child: inner(_words(context, wide), gutter),
                ),
              ),
              body: inner(
                AuthEntrance(
                  rise: 8,
                  child: Container(
                    padding: wide
                        ? const EdgeInsets.all(AppSpace.lg + AppSpace.xxs)
                        : const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.ml + AppSpace.hair, AppSpace.md, AppSpace.md + AppSpace.hair),
                    decoration: BoxDecoration(
                      color: context.colors.cardBg,
                      borderRadius: BorderRadius.circular(AppRadius.cardWide),
                      boxShadow: AppShadow.card(context),
                    ),
                    child: Builder(builder: (context) => body(context, wide)),
                  ),
                ),
                wide ? AppSpace.lg : AppSpace.sm,
              ),
            ),
            if (actions != null) ...[const SizedBox(height: AppSpace.md), Center(child: actions!)],
            if (footer != null) ...[const SizedBox(height: AppSpace.xs), footer!],
          ]),
        ),
      ),
    ]);
  }

  Widget _words(BuildContext context, bool wide) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (kicker?.isNotEmpty ?? false)
        Text(kicker!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.kicker(context).copyWith(color: c.kit.warmOnDark)),
      if (kicker?.isNotEmpty ?? false) const SizedBox(height: AppSpace.xxs + AppSpace.hair),
      Semantics(
        header: true,
        child: Text(title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: AppType.heading(context, optical: wide ? 32 : 25, sans: wide ? 30 : 23).copyWith(color: c.onHero, height: 1.35)),
      ),
      if (subtitle?.isNotEmpty ?? false) ...[
        const SizedBox(height: AppSpace.xs),
        Text(subtitle!,
            maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.onHeroMuted, height: 1.6)),
      ],
      if (steps.isNotEmpty) ...[
        SizedBox(height: wide ? AppSpace.ml : AppSpace.lg),
        GateSteps(labels: steps, at: at),
      ],
    ]);
  }
}

/// The dark bar: it stays while the page scrolls.
class _GateBar extends StatelessWidget {
  const _GateBar({required this.title, required this.line, required this.back, required this.onBack, required this.gutter});

  final String title;
  final String? line;
  final bool back;
  final VoidCallback? onBack;
  final double gutter;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final wide = gateWide(context);
    return Container(
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
      decoration: BoxDecoration(
        color: Color.alphaBlend(c.heroGlass, set.heroEnd),
        border: Border(bottom: BorderSide(color: c.heroGlassBorder, width: AppBorder.hairline)),
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: kGateWidth + 2 * gutter, minHeight: wide ? AppSpace.xxxl : AppDashSize.topBarPhone),
          child: Padding(
            padding: EdgeInsetsDirectional.only(start: back ? gutter - AppSpace.hair : gutter, end: gutter),
            child: Row(children: [
              if (back) ...[
                AppIconButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: AppConfig.lang == 'ar' ? 'رجوع' : 'Back',
                  onHero: true,
                  onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                ),
                const SizedBox(width: AppSpace.sm),
              ],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.tileTitle(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
                  if (line?.isNotEmpty ?? false)
                    Text(line!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
                ]),
              ),
              const SizedBox(width: AppSpace.sm),
              const AuthLogoTile(size: AppIconSize.xl),
              const SizedBox(width: AppSpace.xs),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: wide ? 220 : 110),
                child: AuthBrandName(ink: c.onHero, tagline: false),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// "1. Who you are · 2. Country and grade · …": a 6 px bar over each name; the ones behind are full, the one being
/// answered a little over half, the ones ahead quiet.
class GateSteps extends StatelessWidget {
  const GateSteps({super.key, required this.labels, required this.at});

  final List<String> labels;
  final int at;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wide = gateWide(context);
    final n = (at + 1).clamp(1, labels.length);
    return Semantics(
      label: AppConfig.lang == 'ar'
          ? 'الخطوة ${appDigits('$n')} من ${appDigits('${labels.length}')}: ${labels[n - 1]}'
          : 'Step $n of ${labels.length}: ${labels[n - 1]}',
      child: ExcludeSemantics(
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (i, label) in labels.indexed) ...[
            if (i > 0) SizedBox(width: wide ? AppSpace.xs + AppSpace.hair : AppSpace.xxs + AppBorder.hairline),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  height: AppSpace.xxs + AppSpace.hair,
                  alignment: AlignmentDirectional.centerStart,
                  decoration: BoxDecoration(color: c.heroGlassBorder, borderRadius: BorderRadius.circular(AppRadius.pill)),
                  child: FractionallySizedBox(
                    widthFactor: i < at ? 1 : (i == at ? .55 : 0),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        gradient: LinearGradient(
                          begin: AlignmentDirectional.centerStart,
                          end: AlignmentDirectional.centerEnd,
                          colors: [c.kit.warmOnDark, c.onHero, c.kit.decoB],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.xs),
                Text('${appDigits('${i + 1}')}. $label',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.meta(context).copyWith(
                        fontSize: wide ? 13 : 10.5,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                        color: i <= at ? c.onHero : c.onHero.withValues(alpha: .62))),
              ]),
            ),
          ],
        ]),
      ),
    );
  }
}

/// A choice of the gate: the glyph above, the title and its line, the round mark in the far top corner.
class GateTile extends StatelessWidget {
  const GateTile({
    super.key,
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.tone,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final KitTone? tone;
  final bool selected;
  final VoidCallback onTap;

  /// Three across (`.g3`): smaller, and on a phone centred without its line.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final centre = compact && !gateWide(context);
    final mark = compact ? AppIconSize.md : AppIconSize.lg;
    return Semantics(
      button: true,
      selected: selected,
      label: [title, ?subtitle].join('. '),
      excludeSemantics: true,
      child: AppJelly(
        wide: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.card),
            boxShadow: selected ? [BoxShadow(color: set.a.withValues(alpha: .18), blurRadius: AppSpace.ml, offset: const Offset(0, AppSpace.xs))] : null,
          ),
          child: Material(
            color: c.cardBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.card),
              side: BorderSide(color: selected ? set.a : c.kit.line, width: AppBorder.focus),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Ink(
                decoration: selected
                    ? BoxDecoration(
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [set.tint, c.cardBg]))
                    : null,
                child: Stack(fit: StackFit.passthrough, children: [
                  Padding(
                    padding: centre
                        ? const EdgeInsets.symmetric(horizontal: AppSpace.xxs, vertical: AppSpace.sm)
                        : EdgeInsets.all(compact ? AppSpace.md - AppSpace.hair : AppSpace.ml + AppSpace.hair),
                    child: Column(
                      crossAxisAlignment: centre ? CrossAxisAlignment.center : CrossAxisAlignment.start,
                      children: [
                        AppIconBox(icon: icon, tone: tone ?? set.tone, size: compact ? AppDashSize.glyph : AppTouch.min + AppSpace.xxs),
                        SizedBox(height: compact ? AppSpace.xs : AppSpace.sm),
                        Text(title,
                            textAlign: centre ? TextAlign.center : TextAlign.start,
                            style: compact
                                ? AppType.tileTitle(context).copyWith(fontSize: centre ? 14.5 : 16, fontWeight: FontWeight.w700, height: 1.35)
                                : gateSection(context)),
                        if (subtitle != null && !centre) ...[
                          const SizedBox(height: AppSpace.hair),
                          Text(subtitle!, style: AppType.meta(context).copyWith(fontSize: compact ? 13 : 14, height: 1.6)),
                        ],
                      ],
                    ),
                  ),
                  PositionedDirectional(
                    top: AppSpace.xs,
                    end: AppSpace.xs,
                    child: Container(
                      width: mark,
                      height: mark,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected ? set.a : null,
                        border: selected ? null : Border.all(color: c.kit.fieldEdge, width: AppBorder.strong),
                      ),
                      child: selected ? Icon(Icons.check_rounded, size: AppIconSize.xs, color: set.btnFg) : null,
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// [children] in rows of [columns] with equal heights.
class GateTiles extends StatelessWidget {
  const GateTiles({super.key, required this.columns, required this.children});

  final int columns;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final gap = columns > 2 && !gateWide(context) ? AppSpace.xs : AppSpace.md - AppSpace.hair;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var r = 0; r < children.length; r += columns) ...[
        if (r > 0) SizedBox(height: gap),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = r; i < r + columns; i++) ...[
              if (i > r) SizedBox(width: gap),
              Expanded(child: i < children.length ? children[i] : const SizedBox.shrink()),
            ],
          ]),
        ),
      ],
    ]);
  }
}

/// Two fields side by side on a wide card, one under the other on a phone.
class GatePair extends StatelessWidget {
  const GatePair({super.key, required this.first, required this.second});

  final Widget first, second;

  @override
  Widget build(BuildContext context) => gateWide(context)
      ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: first),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: second),
        ])
      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          first,
          const SizedBox(height: AppSpace.md),
          second,
        ]);
}

/// The way forward and the quieter way beside it: a row on a wide card, a column on a phone.
class GateActions extends StatelessWidget {
  const GateActions({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final wide = gateWide(context);
    if (wide) {
      return Row(children: [
        for (final (i, w) in children.indexed) ...[if (i > 0) const SizedBox(width: AppSpace.sm), Expanded(child: w)],
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (final (i, w) in children.indexed) ...[if (i > 0) const SizedBox(height: AppSpace.sm), w],
    ]);
  }
}

/// The card's foot.
class GateNav extends StatelessWidget {
  const GateNav({super.key, required this.nextLabel, required this.onNext, this.onBack, this.backKey, this.nextKey, this.middle});

  final String nextLabel;
  final VoidCallback? onNext, onBack;
  final Key? backKey, nextKey;

  /// A quiet link before the forward button ("Skip").
  final Widget? middle;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.only(top: AppSpace.md - AppSpace.hair),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: context.colors.kit.line, width: AppBorder.hairline))),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpace.xs,
          runSpacing: AppSpace.xs,
          children: [
            if (onBack != null)
              AuthGhostButton(
                  key: backKey, expand: false, accent: true, label: AppConfig.lang == 'ar' ? 'الخطوة السابقة' : 'Previous step', onPressed: onBack)
            else
              const SizedBox.shrink(),
            Wrap(spacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
              ?middle,
              AppButton.primary(key: nextKey, label: nextLabel, trailingIcon: Icons.chevron_right_rounded, onPressed: onNext),
            ]),
          ],
        ),
      );
}

/// The round green tick of a finished sign-up (84).
class GateTick extends StatelessWidget {
  const GateTick({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ok = c.kit.ok;
    const size = AppDashSize.avatar + AppSpace.sm;
    return Center(
      child: ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [ok.color, Color.lerp(ok.color, ok.ink, .6)!]),
            boxShadow: [BoxShadow(color: ok.color.withValues(alpha: .3), blurRadius: AppSpace.lg, offset: const Offset(0, AppSpace.xs))],
          ),
          child: Icon(Icons.check_rounded, size: AppIconSize.hero, color: c.onHero),
        ),
      ),
    );
  }
}

/// The head of a finished page: the tick, the line and its sentence, all centred.
class GateDoneHead extends StatelessWidget {
  const GateDoneHead({super.key, required this.title, required this.subtitle});

  final String title, subtitle;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: AppSpace.xs),
        const GateTick(),
        const SizedBox(height: AppSpace.sm),
        Semantics(
            header: true,
            child: Text(title, textAlign: TextAlign.center, style: AppType.heading(context, optical: 23, sans: 22).copyWith(height: 1.4))),
        const SizedBox(height: AppSpace.xxs),
        Text(subtitle,
            textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: context.colors.textMedium, height: 1.6)),
        const SizedBox(height: AppSpace.ml),
      ]);
}

/// A linked child: the avatar, the name over the grade, a green tag; on the grey well (`.gt-kid`).
class GateChildRow extends StatelessWidget {
  const GateChildRow({super.key, required this.avatar, required this.name, required this.tag, this.grade = ''});

  /// [AppDashSize.avatarSm] round.
  final Widget avatar;
  final String name, grade, tag;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md - AppSpace.hair, vertical: AppSpace.sm),
        decoration: BoxDecoration(color: context.colors.kit.well, borderRadius: BorderRadius.circular(AppRadius.tile)),
        child: Row(children: [
          avatar,
          const SizedBox(width: AppSpace.sm),
          // the tag sits at the end, and under the name when the two don't fit on one line
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpace.xs,
              runSpacing: AppSpace.xxs,
              children: [
                Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(name,
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
                  if (grade.isNotEmpty) Text(grade, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                ]),
                AppStatusBadge(label: tag, tone: AppTone.success),
              ],
            ),
          ),
        ]),
      );
}

/// A quiet grey note with a small icon (`.gt-hint`).
class GateHint extends StatelessWidget {
  const GateHint({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md - AppSpace.hair, vertical: AppSpace.xs + AppSpace.hair),
        decoration: BoxDecoration(color: context.colors.kit.well, borderRadius: BorderRadius.circular(AppRadius.control)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.hair),
            child: Icon(icon, size: AppIconSize.sm + AppSpace.hair, color: AppAreaScope.of(context).a),
          ),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text(text, style: AppType.meta(context).copyWith(height: 1.7))),
        ]),
      );
}
