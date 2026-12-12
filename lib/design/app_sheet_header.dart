// lib/design/app_sheet_header.dart — the header and the content frame of every sheet (D-711).
//
//   AppSheetContent(title: …, tone: AppTone.info, icon: Icons.download_rounded, children: […])
//   AppSheetHeader(title, tone: AppTone.danger, icon: Icons.delete_outline_rounded)
//
// The header is a tinted band inset in the sheet: the tone's opaque tint fading towards the paper, a solid tone
// well with the icon, the title in the editorial page-title role and the close button. Every colour comes from the
// theme roles (`appToneColor`), the title is the text ink on an opaque tint (AA in both modes) and the icon takes
// whichever ink reads best on its solid well (`appInkOnFill`). The tone says what the sheet is about:
//
//   brand    (default) a normal sheet: a form, a picker, settings
//   info     imports, exports, details to read, help
//   success  a result, a share link ready, a finished job
//   warning  something to check before going on
//   danger   delete, remove, revoke, anything that cannot be undone
//   neutral  a quiet utility sheet (filters, sort)
//
// The admin `SheetHeader` draws this same header.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/config/theme/kit_palette.dart' show KitTone;

import 'app_badges.dart';
import 'app_area.dart' show AppAreaScope;
import 'app_contrast.dart' show ensureContrast;
import 'app_tokens.dart';

export 'app_badges.dart' show AppTone;

/// A sheet's header: a tinted band in [tone] with an optional [icon] well, the title (and an optional [subtitle]),
/// an optional [trailing] widget (a Reset button) and the close button. Without an icon the title starts 20 px
/// from the sheet's edge, the inset [AppSheetContent] gives the body.
class AppSheetHeader extends StatelessWidget {
  const AppSheetHeader(
    this.title, {
    super.key,
    this.trailing,
    this.tone = AppTone.brand,
    this.icon,
    this.subtitle,
    this.closeTooltip,
    this.iconTone,
  });

  /// The icon well's colours in the kit's drawer head (default: the area's tint).
  final KitTone? iconTone;

  final String title;
  final Widget? trailing;
  final AppTone tone;
  final IconData? icon;
  final String? subtitle;

  /// The close button's tooltip ('close'.tr by default).
  final String? closeTooltip;

  /// The band's outer margin: the band sits [margin] in from the sheet's edges.
  static const double margin = AppSpace.xs;

  /// The well that holds the icon.
  static const double iconWell = AppTouch.min - AppSpace.xs;

  /// The kit's drawer head (`.k-dh`): padding 16 / 20, 12 between its parts, title 19 / 700, a 42 px round close
  /// button with the line edge, a hairline under it; no tinted band.
  static const double kitPadV = 16, kitPadH = 20, kitGap = 12, kitClose = 42;

  /// [kitPadV] less what the 48 px touch target adds around the [kitClose] button.
  static const double _kitPadTouch = kitPadV - (AppTouch.min - kitClose) / 2;

  Widget _kit(BuildContext context) {
    final c = context.colors;
    final sub = subtitle;
    return DecoratedBox(
      key: const ValueKey('app.sheet.header'),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.kit.line, width: AppBorder.hairline))),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: kitPadH, vertical: _kitPadTouch),
        child: Row(children: [
          if (icon != null) ...[
            ExcludeSemantics(
              child: Container(
                width: iconWell,
                height: iconWell,
                decoration: BoxDecoration(color: iconTone?.tint ?? AppAreaScope.of(context).tint, borderRadius: BorderRadius.circular(AppRadius.glyph)),
                child: Icon(icon, size: AppIconSize.md, color: iconTone?.ink ?? AppAreaScope.of(context).ink),
              ),
            ),
            const SizedBox(width: kitGap),
          ],
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(
                header: true,
                child: Text(title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.section(context).copyWith(color: c.textDark, fontSize: 19, fontWeight: FontWeight.w700)),
              ),
              if (sub != null && sub.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.hair),
                  child: Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.body(context)),
                ),
            ]),
          ),
          ?trailing,
          const SizedBox(width: kitGap - (AppTouch.min - kitClose) / 2),
          IconButton(
            key: const ValueKey('app.sheet.close'),
            tooltip: closeTooltip ?? 'close'.tr,
            constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
            style: IconButton.styleFrom(
              backgroundColor: c.cardBg,
              fixedSize: const Size.square(kitClose),
              side: BorderSide(color: c.kit.line, width: AppBorder.strong),
            ),
            onPressed: () => Navigator.pop(context),
            icon: Icon(Icons.close_rounded, color: c.textDark, size: AppIconSize.md),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (c.kit.gradient) return _kit(context);
    final base = appSheetToneColor(context, tone);
    // D-728: a quiet band in light mode (7 % fading to 2 %); the badge strength (14 %) read as a heavy slab.
    final tint = c.isDark ? appTintOn(context, base) : Color.alphaBlend(base.withValues(alpha: 0.07), c.cardBg);
    final fade = Color.alphaBlend(base.withValues(alpha: c.isDark ? 0.10 : 0.02), c.cardBg);
    final edge = base.withValues(alpha: c.isDark ? 0.34 : 0.20);
    final ink = c.textDark;
    final sub = subtitle;
    return Padding(
      padding: const EdgeInsets.fromLTRB(margin, margin, margin, AppSpace.sm),
      child: DecoratedBox(
        key: const ValueKey('app.sheet.header'),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [tint, fade],
          ),
          borderRadius: BorderRadius.circular(AppRadius.tile),
          border: Border.all(color: edge, width: AppBorder.hairline),
        ),
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(icon == null ? AppSpace.sm : AppSpace.xs + AppSpace.xxs, AppSpace.sm,
              AppSpace.xs, AppSpace.sm),
          child: Row(children: [
            if (icon != null) ...[
              ExcludeSemantics(
                child: Container(
                  width: iconWell,
                  height: iconWell,
                  decoration: BoxDecoration(color: base, borderRadius: BorderRadius.circular(AppRadius.glyph)),
                  child: Icon(icon, size: AppIconSize.md, color: appInkOnFill(context, base)),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
            ],
            Expanded(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Semantics(
                  header: true,
                  child: Text(title,
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.pageTitle(context).copyWith(color: ink)),
                ),
                if (sub != null && sub.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.hair),
                    child: Text(sub,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.body(context).copyWith(color: ensureContrast(c.textMedium, [tint, fade]))),
                  ),
              ]),
            ),
            ?trailing,
            AppSpace.gapXs,
            IconButton(
              key: const ValueKey('app.sheet.close'),
              tooltip: closeTooltip ?? 'close'.tr,
              constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
              style: IconButton.styleFrom(backgroundColor: c.cardBg.withValues(alpha: c.isDark ? 0.55 : 0.75)),
              onPressed: () => Navigator.pop(context),
              icon: Icon(Icons.close_rounded, color: c.textMedium, size: AppIconSize.md),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The colour of a sheet header's [tone]: the badge tones ([appToneColor]) except [AppTone.info], which is the
/// theme's violet here — the charcoal of an info badge made every import / export header a grey band (D-711).
Color appSheetToneColor(BuildContext context, AppTone tone) =>
    tone == AppTone.info ? context.colors.purple : appToneColor(context, tone);

/// A sheet's whole content: its [AppSheetHeader] and a body with the kit's side padding (in line with the header's
/// title) that scrolls when it is taller than the sheet. `showAppSheet` draws no padding of its own — a body put
/// straight under the header touches the sheet's edges — so a sheet is `showAppSheet(context, (_) =>
/// AppSheetContent(title: …, children: […]))`. The sheet sizes to this content (a dialog on wide windows, a bottom
/// sheet on phones) and the body scrolls once it reaches the sheet's height. Pumped on its own (a layout test,
/// unbounded height) the body simply takes its height.
/// [footer] (the action row) is pinned under the body with the drawer foot's hairline (`.k-df`): it stays in view while
/// the body scrolls, and the sheet is already lifted above the keyboard. When little height is left (a small phone with
/// the keyboard open) it goes to the end of the scroll instead of squeezing the body out.
class AppSheetContent extends StatelessWidget {
  const AppSheetContent({
    super.key,
    required this.title,
    required this.children,
    this.headerTrailing,
    this.tone = AppTone.brand,
    this.icon,
    this.subtitle,
    this.footer,
  });

  final String title;
  final List<Widget> children;

  /// The pinned actions: one button, a row of two, or an `AppButtonRow`.
  final Widget? footer;
  final Widget? headerTrailing;

  /// The header band's tone and icon (see the file header).
  final AppTone tone;
  final IconData? icon;
  final String? subtitle;

  /// The body's padding: the header title's start inset on both sides, a section gap under the last widget.
  static const EdgeInsets padding = EdgeInsets.fromLTRB(AppSpace.md + AppSpace.xxs, 0, AppSpace.md + AppSpace.xxs, AppSpace.lg);

  /// The least height (at text scale 1) that still pins the footer.
  static const double pinMinHeight = 300;

  Widget _foot(BuildContext context) => DecoratedBox(
        key: const ValueKey('app.sheet.footer'),
        decoration: BoxDecoration(
          color: context.colors.cardBg,
          border: Border(top: BorderSide(color: context.colors.divider, width: AppBorder.hairline)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSheetHeader.kitPadH, vertical: AppSpace.sm),
          child: footer,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final foot = footer == null ? null : _foot(context);
    final body = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
    // the kit's drawer body (`.k-db`): 20 on every side under the head's hairline
    final padding = context.colors.kit.gradient ? const EdgeInsets.all(AppSheetHeader.kitPadH) : AppSheetContent.padding;
    return LayoutBuilder(builder: (context, box) {
      final header = AppSheetHeader(title, trailing: headerTrailing, tone: tone, icon: icon, subtitle: subtitle);
      if (!box.maxHeight.isFinite) {
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          header,
          Padding(padding: padding, child: body),
          ?foot,
        ]);
      }
      final pinned = box.maxHeight >= MediaQuery.textScalerOf(context).scale(pinMinHeight);
      return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        header,
        if (foot == null)
          Flexible(child: SingleChildScrollView(padding: padding, child: body))
        else
          // one tree shape pinned or not, so a field in the body keeps its focus when the keyboard opens; a side panel
          // (tight height) keeps the footer on its bottom edge
          Flexible(
            fit: box.hasTightHeight ? FlexFit.tight : FlexFit.loose,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(padding: padding, child: body),
                if (!pinned) foot,
              ]),
            ),
          ),
        if (foot != null && pinned) foot,
      ]);
    });
  }
}
