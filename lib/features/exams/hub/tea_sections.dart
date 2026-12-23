// The second half of the teacher's exam kit (tea_kit.dart): the page frame and the small parts that the exam pages and
// sheets repeat, drawn in the teacher's colour (the nearest AppAreaScope) instead of the product's primary.
//
//   TeaPage      a teacher's page: the bar, the hero (title, figures, steps, tabs) and the cards riding up over it
//   TeaFootBar   the actions pinned under a page
//   TeaSections  a form: every AppSectionTitle starts its own white card
//   TeaBox       a card inside a card: white, the kit's hairline
//   TeaBlock     a card tinted by where something stands (done, waiting, being read)
//   TeaNumber    a question's number in a tinted square
//   TeaPill      a small action (`icon`, `label`, `onTap`)      TeaBadge   a small tag, never tappable
//   TeaBanner    a tinted message                               teaPrompt  one value asked for in a dialog
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_overlays.dart' show showAppDialog;
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'tea_kit.dart';
import 'package:flutter_education_app/core/app_digits.dart';

export 'tea_kit.dart';

/// The kit tone of a status colour ([c] null: the teacher's own tone).
KitTone teaTone(BuildContext context, Color? color) {
  final c = context.colors;
  final set = AppAreaScope.of(context);
  if (color == null || color == set.ink || color == set.a || color == c.primary) return set.tone;
  if (color == c.danger || color == c.dangerBase) return c.kit.error;
  if (color == c.warning) return c.kit.warn;
  if (color == c.success || color == c.successBase) return c.kit.ok;
  if (color == c.textMedium || color == c.textLight) return KitTone(c.textMedium, c.kit.well, c.textMedium);
  return KitTone(color, Color.lerp(c.cardBg, color, .12)!, appInk(context, color));
}

/// A teacher's exam page. [pageKey] is the page's id (its kill switch).
class TeaPage extends StatelessWidget {
  const TeaPage({
    super.key,
    this.pageKey,
    required this.bar,
    this.barActions = const [],
    this.kicker,
    required this.title,
    this.subtitle,
    this.primary,
    this.ghosts = const [],
    this.stats = const [],
    this.steps,
    this.tabs,
    this.children = const [],
    this.fill,
    this.width = AppWidth.wide,
    this.onRefresh,
    this.foot,
    this.phoneHero = true,
  });

  final Key? pageKey;

  /// The bar's name (where the person is); [title] is what the page is about.
  final String bar;
  final List<Widget> barActions;
  final String? kicker, subtitle;
  final String title;
  final Widget? primary;
  final List<Widget> ghosts;
  final List<TeaStat> stats;

  /// On the hero, under its head: a wizard's steps / the page's tabs.
  final Widget? steps, tabs;
  final List<Widget> children;

  /// A body with its own scrolling (panes side by side, a long lazy list) instead of [children]: it takes the rest of the
  /// page under the hero, which a very short window drops.
  final Widget? fill;
  final AppWidth width;
  final Future<void> Function()? onRefresh;
  final Widget? foot;

  /// With [fill]: false keeps a phone to the bar, so a one-decision-at-a-time tool shows its choice on the first screen.
  final bool phoneHero;

  @override
  Widget build(BuildContext context) => T2Scope(
        child: BasePage(
          key: pageKey,
          appBar: AppHeader(title: bar, actions: barActions, onRefresh: onRefresh),
          child: Column(children: [
            if (fill == null)
              Expanded(child: _refresh(T2HeroScroll(width: width, hero: _hero(), children: children)))
            else ...[
              if (MediaQuery.sizeOf(context).height >= _shortest && (phoneHero || MediaQuery.sizeOf(context).width >= Breakpoints.desktop)) _hero(),
              Expanded(child: _refresh(fill!)),
            ],
            ?foot,
          ]),
        ),
      );

  static const double _shortest = 560;

  Widget _hero() => TeaHero(
        kicker: kicker,
        title: title,
        subtitle: subtitle,
        keepSubtitle: true,
        primary: primary,
        ghosts: ghosts,
        phoneGhosts: ghosts.length < 3,
        stats: stats,
        below: steps,
        tail: tabs,
      );

  Widget _refresh(Widget child) => onRefresh == null ? child : AppRefresh(onRefresh: onRefresh!, child: child);
}

/// The names of a wizard's steps as [TeaSteps] wants them, [index] being the current one.
List<TeaStep> teaSteps(List<String> labels, int index, {ValueChanged<int>? onTap}) => [
      for (var i = 0; i < labels.length; i++)
        (
          label: labels[i],
          state: i < index ? TeaStepState.done : (i == index ? TeaStepState.current : TeaStepState.todo),
          onTap: onTap == null || i >= index ? null : () => onTap(i),
        ),
    ];

/// The pinned actions of a page: a hairline, then [child] on the page's width.
class TeaFootBar extends StatelessWidget {
  const TeaFootBar({super.key, required this.child, this.width = AppWidth.form});
  final Widget child;
  final AppWidth width;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(color: c.cardBg, border: Border(top: BorderSide(color: c.kit.line, width: AppBorder.hairline))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(constraints: BoxConstraints(maxWidth: width.max), child: child),
          ),
        ),
      ),
    );
  }
}

/// A form in white cards: every [AppSectionTitle] among [children] becomes a card's head and what follows it the card's
/// body. What stands before the first title stays outside, and so does [tail] (messages, the save button).
class TeaSections extends StatelessWidget {
  const TeaSections({super.key, required this.children, this.tail = const []});
  final List<Widget> children, tail;

  @override
  Widget build(BuildContext context) {
    final out = <Widget>[];
    AppSectionTitle? head;
    var body = <Widget>[];
    void flush() {
      final h = head;
      if (h == null) {
        out.addAll(body);
      } else {
        out.add(AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            TeaHead(h.title, subtitle: h.subtitle, trailing: h.trailing),
            AppSpace.gapSm,
            ...body,
          ]),
        ));
      }
      body = [];
    }

    for (final w in children) {
      if (w is AppSectionTitle) {
        flush();
        head = w;
      } else {
        body.add(w);
      }
    }
    flush();
    out.addAll(tail);
    final gap = teaGap(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < out.length; i++) ...[if (i > 0) SizedBox(height: gap), out[i]],
    ]);
  }
}

/// A card's head: the name, a line under it, an action at the end.
class TeaHead extends StatelessWidget {
  const TeaHead(this.title, {super.key, this.subtitle, this.trailing});
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(teaDigits(title), style: AppType.section(context)),
            if ((subtitle ?? '').isNotEmpty) Text(teaDigits(subtitle!), style: AppType.meta(context)),
          ]),
        ),
        ?trailing,
      ]);
}

/// A card inside a card: white with the kit's hairline, the teacher's edge and wash when [selected].
class TeaBox extends StatelessWidget {
  const TeaBox({super.key, required this.child, this.onTap, this.selected = false, this.padding, this.margin, this.tone});
  final Widget child;
  final VoidCallback? onTap;
  final bool selected;
  final EdgeInsetsGeometry? padding, margin;

  /// A tinted box (a warning row).
  final KitTone? tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final radius = BorderRadius.circular(AppRadius.tile);
    final t = tone;
    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            color: t != null ? Color.lerp(c.cardBg, t.tint, .5) : (selected ? Color.lerp(c.cardBg, set.tint, .45) : c.cardBg),
            borderRadius: radius,
            border: Border.all(
                color: selected ? set.a : (t != null ? Color.lerp(t.tint, t.color, .25)! : c.kit.line), width: AppBorder.strong),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Padding(padding: padding ?? const EdgeInsets.all(AppSpace.sm + AppSpace.hair), child: child),
          ),
        ),
      ),
    );
  }
}

/// The kit tone of a block tone: done = ok, waiting for a person = warn, under way = information, nothing = neutral.
KitTone teaBlockTone(BuildContext context, AppBlockTone tone) {
  final c = context.colors;
  return switch (tone) {
    AppBlockTone.emerald => c.kit.ok,
    AppBlockTone.peach || AppBlockTone.gold => c.kit.warn,
    AppBlockTone.sky => c.kit.primaryTone,
    AppBlockTone.paper => KitTone(c.textMedium, c.kit.well, c.textMedium),
    _ => AppAreaScope.of(context).tone,
  };
}

/// A card in the tint of where something stands.
class TeaBlock extends StatelessWidget {
  const TeaBlock({super.key, required this.tone, required this.child, this.padding});
  final AppBlockTone tone;
  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => TeaBox(tone: teaBlockTone(context, tone), padding: padding ?? const EdgeInsets.all(AppSpace.md), child: child);
}

/// A question's number in a tinted square.
class TeaNumber extends StatelessWidget {
  const TeaNumber(this.n, {super.key, this.tone});
  final int n;
  final KitTone? tone;

  static const double size = 28;

  @override
  Widget build(BuildContext context) {
    final t = tone ?? AppAreaScope.of(context).tone;
    return Container(
      constraints: const BoxConstraints(minWidth: size, minHeight: size),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
      decoration: BoxDecoration(color: t.tint, borderRadius: BorderRadius.circular(AppRadius.chip)),
      child: Center(widthFactor: 1, heightFactor: 1, child: Text(appNumber(n), style: AppType.meta(context).copyWith(color: t.ink, fontWeight: FontWeight.w800))),
    );
  }
}

/// A small action among others: a light pill with its glyph.
class TeaPill extends StatelessWidget {
  const TeaPill({super.key, required this.icon, required this.label, required this.onTap, this.color});
  final IconData icon;
  final String label;
  final AppAsyncCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final danger = color != null && (color == c.danger || color == c.dangerBase);
    return AppButton(
      label: teaDigits(label),
      icon: icon,
      size: AppButtonSize.sm,
      variant: danger ? AppButtonVariant.danger : AppButtonVariant.secondary,
      onPressed: onTap,
    );
  }
}

/// A small tag in its tone's tint (default: the teacher's).
class TeaBadge extends StatelessWidget {
  const TeaBadge(this.label, {super.key, this.color, this.icon});
  final String label;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = teaTone(context, color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs + AppSpace.hair, vertical: AppSpace.hair),
      decoration: BoxDecoration(color: t.tint, borderRadius: BorderRadius.circular(AppRadius.chip)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: AppIconSize.xs, color: t.ink), const SizedBox(width: AppSpace.xxs)],
        Flexible(
          child: Text(teaDigits(label),
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: t.ink, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

/// A message in its tone's tint (default: the kit's information tint), with its glyph.
class TeaBanner extends StatelessWidget {
  const TeaBanner({super.key, required this.icon, required this.text, this.color, this.action});
  final IconData icon;
  final String text;
  final Color? color;
  final Widget? action;

  @override
  Widget build(BuildContext context) =>
      TeaNote(icon: icon, text: teaDigits(text), tone: color == null ? context.colors.kit.primaryTone : teaTone(context, color), action: action);
}

/// Asks for one value in the kit's dialog; null when it was closed.
Future<String?> teaPrompt(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  required String cancelLabel,
  String initial = '',
  String? label,
  String? message,
  TextInputType? keyboard,
  int maxLines = 1,
  bool number = false,
}) async {
  final ctl = TextEditingController(text: initial);
  final ok = await showAppDialog<bool>(
    context,
    title: title,
    body: Builder(
      builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (message != null) ...[Text(message, style: AppType.body(ctx)), AppSpace.gapSm],
        if (label != null) AppFieldLabel(label),
        TextField(
          inputFormatters: number ? const [AppLatinDigits()] : null,
          controller: number ? AppDigitsController(ctl) : ctl,
          autofocus: true,
          keyboardType: keyboard ?? (number ? const TextInputType.numberWithOptions(decimal: true) : null),
          maxLines: maxLines,
          onSubmitted: maxLines > 1 ? null : (_) => Navigator.pop(ctx, true),
        ),
      ]),
    ),
    actions: [
      Builder(builder: (ctx) => AppButton.ghost(label: cancelLabel, onPressed: () => Navigator.pop(ctx, false))),
      Builder(builder: (ctx) => AppButton.primary(label: confirmLabel, onPressed: () => Navigator.pop(ctx, true))),
    ],
  );
  // not disposed here: the dialog still draws the field while it leaves
  return ok == true ? ctl.text : null;
}

/// A number between two round buttons (copies, versions, how many questions).
class TeaStepper extends StatelessWidget {
  const TeaStepper({super.key, required this.value, required this.onMinus, required this.onPlus, required this.less, required this.more, this.label, this.valueKey, this.width = AppTouch.min});
  final String value;
  final VoidCallback? onMinus, onPlus;

  /// The two buttons' tooltips.
  final String less, more;

  /// What the number is, for screen readers.
  final String? label;
  final Key? valueKey;
  final double width;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        TeaRound(icon: Icons.remove_rounded, tooltip: less, onTap: onMinus),
        Semantics(
          label: label,
          value: label == null ? null : value,
          child: SizedBox(width: width, child: Text(teaDigits(value), key: valueKey, textAlign: TextAlign.center, maxLines: 1, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w800))),
        ),
        TeaRound(icon: Icons.add_rounded, tooltip: more, onTap: onPlus),
      ]);
}
