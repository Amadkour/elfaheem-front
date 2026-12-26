// lib/design/app_chips.dart
//
// The kit's chip (KIT_SPEC §5.5, the reference's `.k-chip`): 34 high inside a 48 hit area, a full pill on the card
// colour with the kit line. Selected: the teacher's accent, a student area's ink or
// the kit ink (parent, admin, super) with the on-hero label (dark mode: the area's light ink as
// the fill under a dark label, so the picked chip is the strongest of its row).
// `onHero` is the glass chip of a top bar (a parent's child switcher). A row of filter chips is a plain `Wrap` or a
// horizontal `ListView`; the selection does not slide.
//
//   AppChip(label: 'Math', selected: i == 0, onTap: () => pick(0))
//   AppChip(label: 'Sara', leading: avatar, onHero: true, selected: true)
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';

import 'app_area.dart';
import 'app_async.dart';
import 'app_badges.dart' show appInkOnFill;
import 'app_contrast.dart' show ensureContrast;
import 'app_motion_kit.dart';
import 'app_tokens.dart';

/// `.k-chip`: 13 px at each end.
const double _padX = 13;

/// The fill and the label of a selected chip: [light] under the on-hero label; in dark mode, where a deep fill sinks
/// into the page, the area's light ink under a dark label.
({Color fill, Color ink}) appChipSelected(BuildContext context, Color light) {
  final c = context.colors;
  if (!c.isDark) return (fill: light, ink: c.onHero);
  final fill = AppAreaScope.of(context).ink;
  return (fill: fill, ink: ensureContrast(appInkOnFill(context, fill), [fill]));
}

class AppChip extends StatefulWidget {
  const AppChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.icon,
    this.onHero = false,
    this.leading,
    this.count,
  });

  final String label;
  final bool selected;
  /// A returned Future makes the chip busy (a ring in place of the icon / avatar) until it completes (D-1937).
  final AppAsyncCallback? onTap;
  final IconData? icon;

  /// The glass chip of a top bar or a hero.
  final bool onHero;

  /// A 26 px avatar before the label (wins over [icon]).
  final Widget? leading;

  /// A trailing number.
  final int? count;

  static const double height = 34;
  static const double avatar = 26;

  @override
  State<AppChip> createState() => _AppChipState();
}

class _AppChipState extends State<AppChip> with AppAsyncGuardMixin {
  @override
  Widget build(BuildContext context) {
    final w = widget;
    final label = appCountLabel(w.label), selected = w.selected, onHero = w.onHero, leading = w.leading, icon = w.icon, count = w.count;
    final busy = guardBusy;
    const height = AppChip.height, avatar = AppChip.avatar;
    final c = context.colors;
    final kit = c.kit;
    final set = AppAreaScope.of(context);
    final Color fill, edge, ink;
    if (onHero) {
      fill = selected ? c.cardBg : c.heroGlass;
      edge = selected ? c.cardBg : c.heroGlassBorder;
      ink = selected ? c.textDark : c.onHero;
    } else if (selected) {
      // the design's selected chip is the accent on the teacher pages (`.t1/.t2 .k-chip.on`), the area ink in a student
      // area (`.c1-chips`, `.qr-chips`, `.gm-hscroll`), the base ink elsewhere (`.k-chip.on`: parent, admin, super)
      final accent = AppAreaScope.roleOf(context) == AppRoleAccent.teacher
          ? ensureContrast(set.a, [c.onHero])
          : AppAreaScope.areaOf(context) != null
              ? set.ink
              : kit.ink;
      final on = appChipSelected(context, accent);
      fill = on.fill;
      edge = fill;
      ink = on.ink;
    } else {
      fill = c.cardBg;
      edge = kit.line;
      ink = c.textDark;
    }
    final style = AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w700, fontSize: 13, height: 1.2);
    final radius = BorderRadius.circular(AppRadius.pill);
    final chipBody = AnimatedContainer(
      duration: AppMotion.of(context).fast,
      constraints: const BoxConstraints(minHeight: height),
      padding: EdgeInsetsDirectional.only(
        start: leading != null ? AppSpace.xxs : _padX,
        end: _padX,
      ),
      decoration: BoxDecoration(color: fill, borderRadius: radius, border: Border.all(color: edge, width: AppBorder.strong)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (leading != null) ...[
          SizedBox.square(
              dimension: avatar,
              child: busy ? Center(child: AppBusySpinner(size: AppIconSize.sm, color: ink)) : ClipOval(child: leading)),
          AppSpace.gapXs,
        ] else if (icon != null) ...[
          busy ? AppBusySpinner(size: AppIconSize.sm, color: ink) : Icon(icon, size: AppIconSize.sm, color: ink),
          const SizedBox(width: AppSpace.xxs + AppSpace.xxs / 2),
        ],
        Flexible(
            child: Opacity(
                opacity: busy && leading == null && icon == null ? 0 : 1,
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: style))),
        if (count != null) ...[
          const SizedBox(width: AppSpace.xxs + AppSpace.xxs / 2),
          Text(appDigits('$count'), maxLines: 1, style: style.copyWith(color: selected && c.isDark && !onHero ? ink : ink.withValues(alpha: .75))),
        ],
      ]),
    );
    // no icon / avatar to swap: the ring sits over the hidden label so the chip keeps its width
    final chip = busy && leading == null && icon == null
        ? Stack(alignment: Alignment.center, children: [
            chipBody,
            Positioned.fill(child: Center(child: AppBusySpinner(size: AppIconSize.sm, color: ink))),
          ])
        : chipBody;
    final tappable = w.onTap != null;
    final VoidCallback? run = tappable && !busy ? () { final f = runGuarded(w.onTap); if (f != null) unawaited(f); } : null;
    return Semantics(
      button: tappable,
      selected: selected,
      label: count == null ? label : '$label, ${appDigits('$count')}',
      hint: busy ? appBusyText() : null,
      excludeSemantics: true,
      onTap: run,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.min, minWidth: AppTouch.min),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: run,
            borderRadius: radius,
            splashFactory: NoSplash.splashFactory,
            highlightColor: Colors.transparent,
            mouseCursor: tappable ? SystemMouseCursors.click : SystemMouseCursors.basic,
            child: Center(widthFactor: 1, child: AppJelly(enabled: tappable, child: chip)),
          ),
        ),
      ),
    );
  }
}
