// lib/design/app_settings.dart — grouped settings for every More / Settings / Profile page (Track B.1, D-612).
//
//   AppSettingsPage(header:, groups: [...], footer:)
//       the page body: SafeArea + scroll + ContentBox in the editorial rhythm (a group heading has more room above
//       it than below), and a search field at the top once the page holds more than `searchThreshold` (8) tiles —
//       typing filters the rows by label / subtitle / keywords, a group with no match disappears, "nothing matches"
//       when nothing is left.
//   AppSettingsGroup(title:, icon:, children:, danger:)
//       an editorial group heading (the section face in ink, an optional quiet glyph) over a paper card of rows
//       (the white card, one soft shadow, hairline dividers, D-632); `danger` tints the card for sign-out.
//   AppSettingsGroup(title:, icon:, accent: c.purple, subtitle:, children:)
//       a SECTION card (D-714): the heading moves inside the card under a tinted icon chip in [accent], and every row
//       without a colour of its own wears the accent too (AppSettingsAccent). The profile page's sections.
//   AppSettingsRule(child:)
//       the hairline above a row, drawn only when the row has a height (a kill-switched row leaves no stray line).
//   AppSettingsTile(icon:, label:, subtitle:, color:, trailing:, onTap:, badge:, featureKey:, keywords:)
//       one 48 px (or taller) row: a faint icon well in the row's colour, label, optional subtitle, a count pill, a
//       trailing widget or the direction-aware chevron. `featureKey` hides it with the kill switch (ParentComponent).
//   AppSettingsHeader(name:, role:, email:, username:, imageUrl:, onEdit:)
//       the profile hero: the page's one tinted block (identity, a soft primary gradient, D-713) over plain values (kill switch `profile.header`;
//       `appRoleLabel` names the role).
//   AppShortcutRow(items: [AppShortcut(...)])
//       profile E (D-1081): up to four most-used entries as equal tiles under the profile card (each keeps its
//       kill switch; a switched-off one leaves no hole).
//   AppVersionLine()
//       the app's name and version at the very end of an account page (support reads it without another page).
//   AppSettingsSearchable
//       implement it on a custom row (CalendarEntryTile does) so the search can see it; a row that is not
//       searchable is kept while the query is empty and left out while one is typed.
//
// The older SettingsGroup / SettingsTile / ProfileHeader (features/profile/components, profile_screen)
// keep working; a More page adopts this file by swapping the names (`color:` instead of iconBg + iconColor, the
// header takes values instead of the provider). Layout test: test/ui/app_settings_layout_test.dart.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:flutter_education_app/design/app_hero.dart' show AppHeroOverlap;
import 'package:flutter_education_app/design/app_kit.dart' show AppCard, AppCardVariant;
import 'package:flutter_education_app/design/app_search_field.dart' show AppSearchField;
import 'package:package_info_plus/package_info_plus.dart' show PackageInfo;

import '../config/app_config.dart';
import '../core/app_identity.dart' show AppIdentity;
import '../config/theme/theme_config_provider.dart';
import '../utils/widget/app_network_image.dart';
import '../utils/widget/parent_component.dart';
import 'app_async.dart';
import 'app_blocks.dart';
import 'app_gradients.dart' show AppGradientIcon;
import 'kit_line_icons.dart';
import 'app_responsive.dart';
import 'app_tokens.dart';
import 'app_settings_drill.dart';
import 'app_more_grid.dart' show AppMoreBox, AppMorePill, moreBoxPadding, moreBoxTone, moreTilesOn, moreWell;
import 'app_switch.dart' show AppSwitch;
import 'app_names.dart';

/// A row the settings search can read.
abstract class AppSettingsSearchable {
  String get searchText;
}

/// Role id (server) → translated label; an unknown id is shown as is.
String appRoleLabel(String role) =>
    const {
      'student': 'role_student',
      'teacher': 'role_teacher',
      'parent': 'role_parent',
      'admin': 'role_admin',
      'super-admin': 'role_super_admin',
      'super_admin': 'role_super_admin',
      'org-admin': 'role_org_admin',
      'org_admin': 'role_org_admin',
      'org-staff': 'role_org_staff',
      'org_staff': 'role_org_staff',
      'developer': 'role_developer',
    }[role]?.tr ??
    role;

// ─────────────────────────────────────────────────────────────────────────────
// Section accent (D-714)
// ─────────────────────────────────────────────────────────────────────────────

/// The colour of the section around a row: an [AppSettingsGroup] with an `accent` provides it, and every
/// [AppSettingsTile] inside that has no colour of its own (none, or the plain primary) wears it. Wrap a ready-made
/// group in one to give it a section colour.
class AppSettingsAccent extends InheritedWidget {
  const AppSettingsAccent({super.key, required this.color, required super.child});

  final Color color;

  static Color? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppSettingsAccent>()?.color;

  @override
  bool updateShouldNotify(AppSettingsAccent old) => old.color != color;
}

/// While a More section draws its tiles as boxes (D-2863), every [AppSettingsTile] (and [AppSwitchTile]) below it
/// draws a compact box of the group's [color] instead of a row: the icon well beside the label (two lines at most),
/// a one-line subtitle where the box has room, the count / switch at the end ([narrow] boxes leave the subtitle out,
/// and a switch takes the icon's room so the box stays as high as its neighbour). Search results and the old rows page never provide it.
class AppSettingsBoxScope extends InheritedWidget {
  const AppSettingsBoxScope({super.key, required this.color, this.narrow = false, this.width, required super.child});

  final Color color;

  /// The grid's boxes are narrow (a phone's two columns): no subtitle, a switch in the icon's room.
  final bool narrow;

  /// A box's width in the grid (the grid sizes its rows by intrinsics, so a box can't measure itself).
  final double? width;

  static Color? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppSettingsBoxScope>()?.color;

  static bool narrowOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppSettingsBoxScope>()?.narrow ?? false;

  static double? widthOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppSettingsBoxScope>()?.width;

  @override
  bool updateShouldNotify(AppSettingsBoxScope old) => old.color != color || old.narrow != narrow || old.width != width;
}

/// The hairline above a settings row, from where the row's text starts. Painted, not laid out: a row that draws
/// nothing (a kill switch, a role that does not get it) leaves no line behind.
class AppSettingsRule extends StatelessWidget {
  const AppSettingsRule({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
        foregroundPainter: _RulePainter(
          color: context.colors.divider,
          start: AppSettingsTile.textStart,
          end: AppSpace.md,
          rtl: Directionality.of(context) == TextDirection.rtl,
        ),
        child: child,
      );
}

class _RulePainter extends CustomPainter {
  _RulePainter({required this.color, required this.start, required this.end, required this.rtl});

  final Color color;
  final double start, end;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.height < 1 || size.width <= start + end) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = AppBorder.hairline;
    const y = AppBorder.hairline / 2;
    final a = rtl ? end : start;
    final b = rtl ? size.width - start : size.width - end;
    canvas.drawLine(Offset(a, y), Offset(b, y), paint);
  }

  @override
  bool shouldRepaint(_RulePainter old) => old.color != color || old.start != start || old.end != end || old.rtl != rtl;
}

// ─────────────────────────────────────────────────────────────────────────────
// Tile
// ─────────────────────────────────────────────────────────────────────────────

class AppSettingsTile extends StatelessWidget implements AppSettingsSearchable {
  const AppSettingsTile({
    super.key,
    required this.icon,
    required this.label,
    this.subtitle,
    this.color,
    this.trailing,
    this.onTap,
    this.badge,
    this.featureKey,
    this.keywords,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final String? subtitle;

  /// D-1081: an exit row (leave, sign out) on a plain card — the icon and the label in the danger ink, no chevron.
  /// The action still asks before it runs.
  final bool danger;

  /// Icon colour; the well is this colour at a faint tint. Default: the section's accent ([AppSettingsAccent]), else
  /// primary. A row that passes the plain primary also takes the section's accent.
  final Color? color;
  final Widget? trailing;

  /// A returned Future = busy (a thin ring at the end, taps ignored) until it completes (D-1937).
  final AppAsyncCallback? onTap;

  /// A count pill before the chevron (null / 0 = none).
  final int? badge;

  /// Kill-switch id (AppConfig.disableList) — the row disappears when the feature is off.
  final String? featureKey;

  /// Extra words the search matches (synonyms, the other language).
  final String? keywords;

  /// The icon well's side.
  static const double well = AppIconSize.xl + AppSpace.xxs;

  /// Where a row's text starts (the group's dividers line up with it).
  static const double textStart = AppSpace.md + well + AppSpace.sm;

  /// Help rows draw the design's question mark, not the shell's shield for a support agent.
  String? _glyph() => icon == Icons.support_agent_rounded ? 'help' : kitLineGlyphForIcon(icon);

  @override
  String get searchText => '$label ${subtitle ?? ''} ${keywords ?? ''}';

  /// The width of the label's longest word: the least room it needs without breaking a word.
  double _longestWord(BuildContext context, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: DefaultTextStyle.of(context).style.merge(style)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final w = painter.minIntrinsicWidth;
    painter.dispose();
    return w;
  }

  /// The box layout (see [AppSettingsBoxScope]): the whole box is the target, a switch in [trailing] is toggled by it.
  Widget _box(BuildContext context, Color tone) {
    final c = context.colors;
    final sub = subtitle;
    final n = badge ?? 0;
    final sw = trailing;
    final col = danger ? c.danger : tone;
    final AppAsyncCallback? tap = onTap ?? (sw is AppSwitch && sw.onChanged != null ? () => sw.onChanged!(!sw.value) : null);
    final ink = c.blockAccentInk(col, c.cardBg);
    final Widget? end = sw ?? (n > 0 ? AppMorePill(text: n > 99 ? '99+' : '$n') : null);
    final narrow = AppSettingsBoxScope.narrowOf(context);
    final well = Container(
      width: moreWell,
      height: moreWell,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Color.alphaBlend(col.withValues(alpha: c.isDark ? .18 : .10), c.cardBg),
        borderRadius: BorderRadius.circular(AppRadius.moreWell),
      ),
      child: _glyph() != null
          ? KitLineIcon(_glyph()!, size: AppIconSize.md, color: ink)
          : Icon(icon, size: AppIconSize.md, color: ink),
    );
    final labelStyle = AppType.tileTitle(context).copyWith(color: danger ? ink : c.textDark, fontWeight: FontWeight.w700);
    final words = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: labelStyle),
      if (!narrow && sub != null && sub.isNotEmpty)
        Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
      // a narrow box has no room for the count beside the label
      if (narrow && sw == null && end != null) ...[const SizedBox(height: AppSpace.hair), end],
    ]);
    // a switch in a narrow box takes the icon's room, one row as high as the neighbour's; only where a word of the
    // label would not fit beside it (large text, a long English word on a small phone) it sits above the label
    final width = AppSettingsBoxScope.widthOf(context);
    final beside = narrow && sw != null && width != null &&
        _longestWord(context, labelStyle) <= width - moreBoxPadding.horizontal - 2 * AppBorder.strong - AppSwitch.width - AppSpace.xs;
    final stacked = narrow && sw != null && !beside;
    final face = stacked
        ? Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [well, const Spacer(), sw]),
            const SizedBox(height: AppSpace.xxs),
            words,
          ])
        : Row(children: [
            if (!beside) ...[well, const SizedBox(width: AppSpace.xs)],
            Expanded(child: words),
            // the whole box toggles it: the switch needs no 48 px target of its own, which would make the box taller
            if (beside) ...[const SizedBox(width: AppSpace.xs), SizedBox(width: AppSwitch.width, height: moreWell, child: sw)],
            if (end != null && !narrow) ...[const SizedBox(width: AppSpace.xxs), end],
          ]);
    final box = AppCard(
      variant: AppCardVariant.tint,
      tone: moreBoxTone(context, col),
      radius: AppRadius.moreBox,
      onTap: tap,
      padding: moreBoxPadding,
      child: ConstrainedBox(constraints: const BoxConstraints(minHeight: AppTouch.min - 2 * AppSpace.xs), child: face),
    );
    final out = MergeSemantics(child: Semantics(button: tap != null, child: box));
    return featureKey == null ? out : ParentComponent(featureKey: featureKey, child: out);
  }

  @override
  Widget build(BuildContext context) {
    final boxTone = AppSettingsBoxScope.of(context);
    if (boxTone != null) return _box(context, boxTone);
    final c = context.colors;
    final section = AppSettingsAccent.of(context);
    final own = danger ? c.danger : (color == null || color == c.primary ? null : color);
    final col = own ?? section ?? c.primary;
    final n = badge ?? 0;
    final sub = subtitle;
    // D-948: the row's ink (hover, focus, press) is a soft wash of its own colour; the chevron leans toward the
    // reading end and darkens under the mouse
    final row = _RowInk(
      color: col,
      onTap: onTap,
      builder: (hovered, busy) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        child: _busyEnd(busy, col, Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
          child: Row(children: [
            Container(
              width: well,
              height: well,
              alignment: Alignment.center, // loose: a line glyph keeps its own size
              decoration: BoxDecoration(
                color: col.withValues(alpha: c.isDark ? 0.18 : 0.10),
                borderRadius: AppRadius.chipAll,
              ),
              // the glyph darkened (lifted in dark mode) until it reads on the card; a brand row (no colour of its
              // own) wears the gradient glyph on its well (D-650 r3)
              // the design's line glyph where it has one (Stu2Profile `.pf-it`), else the Material icon
              child: _glyph() != null
                  ? KitLineIcon(_glyph()!, size: AppIconSize.md, color: c.blockAccentInk(col, c.cardBg))
                  : own == null && section == null
                      ? AppGradientIcon(icon, size: AppIconSize.md, on: [Color.alphaBlend(col.withValues(alpha: c.isDark ? 0.18 : 0.10), c.cardBg)])
                      : Icon(icon, size: AppIconSize.md, color: c.blockAccentInk(col, c.cardBg)),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: danger ? AppType.row(context).copyWith(color: c.blockAccentInk(c.danger, c.cardBg)) : AppType.row(context)),
                if (sub != null && sub.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.xxs / 2),
                  Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                ],
              ]),
            ),
            if (n > 0) ...[
              const SizedBox(width: AppSpace.xs),
              Container(
                constraints: const BoxConstraints(minWidth: AppIconSize.md, minHeight: AppIconSize.md),
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs + 2),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: c.dangerBase, borderRadius: BorderRadius.circular(AppRadius.pill)),
                child: Text(n > 99 ? '99+' : '$n',
                    maxLines: 1, style: AppType.overline(context).copyWith(color: c.onHero, height: 1.2, letterSpacing: 0)),
              ),
            ],
            if (trailing != null) ...[
              const SizedBox(width: AppSpace.sm),
              Opacity(opacity: busy ? 0 : 1, child: trailing!),
            ] else if (onTap != null && !danger) ...[
              const SizedBox(width: AppSpace.xs),
              if (busy)
                // the chevron's box, so nothing moves while the ring turns
                const SizedBox(width: AppIconSize.lg, height: AppIconSize.lg)
              else
              AnimatedSlide(
                offset: Offset(hovered ? 0.12 : 0, 0), // Flutter mirrors the icon, the slide follows the direction
                duration: AppMotion.of(context).fast,
                curve: AppMotion.curve,
                // a thin chevron toward the reading end, drawn like the design's (mirrored in RTL)
                child: Transform.flip(
                  flipX: Directionality.of(context) == TextDirection.rtl,
                  child: KitLineIcon('chevron', size: AppIconSize.md, color: hovered ? c.textMedium : c.textLight, stroke: 2),
                ),
              ),
            ],
          ]),
        )),
      ),
    );
    return featureKey == null ? row : ParentComponent(featureKey: featureKey, child: row);
  }

  /// busy (D-1937): a thin ring at the row's end, over the faded trailing / the chevron's place.
  Widget _busyEnd(bool busy, Color col, Widget row) {
    if (!busy) return row;
    return Stack(children: [
      row,
      PositionedDirectional(
        end: AppSpace.md,
        top: 0,
        bottom: 0,
        child: Center(child: AppBusySpinner(size: AppIconSize.sm, strokeWidth: 2, color: col)),
      ),
    ]);
  }
}

/// A settings row's ink (D-948): hover, keyboard focus and press are washes of the row's [color] (never a grey), and
/// the row knows when the mouse is on it ([builder]).
class _RowInk extends StatefulWidget {
  const _RowInk({required this.color, required this.onTap, required this.builder});

  final Color color;
  final AppAsyncCallback? onTap;
  final Widget Function(bool hovered, bool busy) builder;

  @override
  State<_RowInk> createState() => _RowInkState();
}

class _RowInkState extends State<_RowInk> with AppAsyncGuardMixin {
  bool _hovered = false;

  void _tap() {
    final f = runGuarded(widget.onTap);
    if (f != null) unawaited(f);
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.colors.isDark;
    final col = widget.color;
    final busy = guardBusy;
    final ink = InkWell(
      onTap: widget.onTap == null || busy ? null : _tap,
      onHover: widget.onTap == null ? null : (v) => setState(() => _hovered = v),
      hoverColor: col.withValues(alpha: dark ? 0.10 : 0.05),
      focusColor: col.withValues(alpha: dark ? 0.16 : 0.10),
      highlightColor: col.withValues(alpha: dark ? 0.12 : 0.07),
      splashColor: col.withValues(alpha: dark ? 0.14 : 0.08),
      child: widget.builder(_hovered && widget.onTap != null, busy),
    );
    if (widget.onTap == null) return ink;
    return Semantics(value: busy ? appBusyText() : null, liveRegion: busy ? true : null, child: ink);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Group
// ─────────────────────────────────────────────────────────────────────────────

class AppSettingsGroup extends StatelessWidget {
  const AppSettingsGroup({
    super.key,
    required this.title,
    required this.children,
    this.icon,
    this.subtitle,
    this.danger = false,
    this.spaceAbove = true,
    this.accent,
    this.id,
    this.featureKey,
    this.section = 0,
    this.badge = 0,
    this.childrenBuilder,
  });

  /// Rebuilds the rows on the category page with that page's own context (a row that shows a live value, such as a
  /// switch, reads its provider there instead of freezing the value it had when the page was opened).
  final List<Widget> Function(BuildContext context)? childrenBuilder;

  /// The category id of a drill-down More page (route `/more/<id>`, key `more.cat.<id>`); null = never listed as one.
  final String? id;

  /// A group switch (`profile.settings`, …): the category disappears with it.
  final String? featureKey;

  /// Which card of the category list the row sits in.
  final int section;

  /// A count pill on the category row.
  final int badge;

  final String title;
  final String? subtitle;
  final IconData? icon;
  final List<Widget> children;

  /// Tints the card (sign out, delete account).
  final bool danger;

  /// The editorial 32 above the heading; false for a group that starts its surface.
  final bool spaceAbove;

  /// A section card (D-714): the heading sits inside the card under a tinted icon chip in this colour, and the rows
  /// without a colour of their own wear it. Null: the editorial heading above a plain card.
  final Color? accent;

  AppSettingsGroup copyWith({List<Widget>? children, String? id, int? section, int? badge, String? subtitle}) => AppSettingsGroup(
      key: key,
      title: title,
      subtitle: subtitle ?? this.subtitle,
      icon: icon,
      danger: danger,
      spaceAbove: spaceAbove,
      accent: accent,
      id: id ?? this.id,
      featureKey: featureKey,
      section: section ?? this.section,
      badge: badge ?? this.badge,
      childrenBuilder: childrenBuilder,
      children: children ?? this.children);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sub = subtitle;
    final headInk = danger ? c.blockAccentInk(c.danger, c.background) : c.textDark;
    // the hairline between rows is painted on the row below, so a row that draws nothing leaves no line
    final rows = <Widget>[
      for (var i = 0; i < children.length; i++) i == 0 ? children[i] : AppSettingsRule(child: children[i]),
    ];
    final tone = accent;
    if (tone != null && !danger) return _section(context, tone, rows);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: EdgeInsetsDirectional.fromSTEB(AppSpace.xxs, spaceAbove ? AppSpace.sectionHead.top : 0, AppSpace.xxs, AppSpace.sectionHead.bottom),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          if (icon != null) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.xxs / 2),
              child: danger
                  ? Icon(icon, size: AppIconSize.md, color: headInk)
                  : AppGradientIcon(icon!, size: AppIconSize.md, on: [c.background]),
            ),
            const SizedBox(width: AppSpace.xs),
          ],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Semantics(
                header: true,
                child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: headInk)),
              ),
              if (sub != null && sub.isNotEmpty) ...[
                const SizedBox(height: AppSpace.xxs / 2),
                Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              ],
            ]),
          ),
        ]),
      ),
      // the white card on the tinted page (D-632); the sign-out group keeps its flat danger tint
      _lifted(danger, Material(
        color: danger ? c.dangerTint : c.cardBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.cardAll,
          side: danger
              ? BorderSide(color: c.danger.withValues(alpha: 0.35), width: AppBorder.hairline)
              : AppShadow.cardEdge(context),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs), child: Column(children: rows)),
      )),
    ]);
  }

  static Widget _lifted(bool danger, Widget card) => danger ? card : AppLift(child: card);

  /// The section card (D-714): a tinted icon chip, the title and the subtitle inside the card, then the rows.
  Widget _section(BuildContext context, Color tone, List<Widget> rows) {
    final c = context.colors;
    final ink = c.blockAccentInk(tone, c.cardBg);
    final dir = Directionality.of(context);
    final sub = subtitle;
    final head = Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.md, AppSpace.md, AppSpace.md, AppSpace.xs),
      child: Row(children: [
        Container(
          width: AppSettingsTile.well,
          height: AppSettingsTile.well,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart.resolve(dir),
              end: AlignmentDirectional.bottomEnd.resolve(dir),
              colors: [tone.withValues(alpha: c.isDark ? 0.34 : 0.20), tone.withValues(alpha: c.isDark ? 0.18 : 0.08)],
            ),
            borderRadius: AppRadius.chipAll,
          ),
          child: Icon(icon ?? Icons.circle_outlined, size: AppIconSize.md, color: ink),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Semantics(
              header: true,
              child: Text(title,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.textDark)),
            ),
            if (sub != null && sub.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xxs / 2),
              Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ],
          ]),
        ),
      ]),
    );
    return Padding(
      padding: EdgeInsets.only(top: spaceAbove ? AppSpace.lg : 0),
      child: AppSettingsAccent(
        color: tone,
        child: AppLift(
          child: Material(
            color: c.cardBg,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(borderRadius: AppRadius.cardAll, side: AppShadow.cardEdge(context)),
            clipBehavior: Clip.antiAlias,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // a thin band of the section colour along the top edge: the card reads as one subject at a glance
              Container(height: AppSpace.xxs, color: tone.withValues(alpha: c.isDark ? 0.55 : 0.45)),
              head,
              Padding(padding: const EdgeInsets.only(bottom: AppSpace.xxs), child: Column(children: rows)),
            ]),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Header (profile hero)
// ─────────────────────────────────────────────────────────────────────────────

class AppSettingsHeader extends StatelessWidget {
  const AppSettingsHeader({
    super.key,
    required this.name,
    this.role = '',
    this.email = '',
    this.imageUrl = '',
    this.onEdit,
    this.heroTag,
    this.username = '',
  });

  final String name, role, email, imageUrl;

  /// The @username without the "@" ('' = none); hidden by the kill switch `auth.username`.
  final String username;
  final VoidCallback? onEdit;
  final String? heroTag;

  /// The avatar's side and its paper ring.
  static const double avatar = 96;
  static const double ring = AppSpace.xxs;

  @override
  Widget build(BuildContext context) => ParentComponent(
        featureKey: 'profile.header',
        child: AppBlock(
          tone: AppBlockTone.identity,
          hero: true,
          child: Builder(builder: _body),
        ),
      );

  Widget _body(BuildContext context) {
    final c = context.colors;
    final b = AppBlock.colorsOf(context);
    final avatarBox = Container(
      width: avatar,
      height: avatar,
      padding: const EdgeInsets.all(ring),
      decoration: BoxDecoration(shape: BoxShape.circle, color: c.cardBg),
      child: ClipOval(
        child: imageUrl.isNotEmpty
            ? AppNetworkImage(url: imageUrl, heroTag: heroTag ?? 'profile-user-$name')
            : ColoredBox(
                color: b.surface,
                child: Center(
                  child: Text(name.isNotEmpty ? name.withoutTitle.characters.first.toUpperCase() : '?',
                      style: AppType.display(context).copyWith(color: b.accentInk(c.primary))),
                ),
              ),
      ),
    );
    Widget chip(IconData icon, String text, {bool ltr = false}) => Container(
          constraints: const BoxConstraints(minHeight: AppIconSize.xl),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
          decoration: BoxDecoration(
            color: c.cardBg,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: c.divider, width: AppBorder.hairline),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: AppIconSize.sm, color: c.textMedium),
            const SizedBox(width: AppSpace.xs),
            Flexible(
              child: Text(text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: ltr ? TextDirection.ltr : null,
                  style: AppType.label(context).copyWith(color: c.textDark)),
            ),
          ]),
        );
    return SizedBox(
      width: double.infinity,
      child: Column(children: [
        Semantics(
          button: onEdit != null,
          label: onEdit == null ? null : 'update_account'.tr,
          child: GestureDetector(
            onTap: onEdit,
            child: Stack(clipBehavior: Clip.none, children: [
              avatarBox,
              if (onEdit != null)
                PositionedDirectional(
                  bottom: 0,
                  end: 0,
                  child: Container(
                    width: AppIconSize.xl,
                    height: AppIconSize.xl,
                    decoration: BoxDecoration(
                      color: c.primaryFill,
                      shape: BoxShape.circle,
                      border: Border.all(color: c.cardBg, width: AppBorder.focus),
                    ),
                    child: Icon(Icons.photo_camera_rounded, size: AppIconSize.sm, color: c.onHero),
                  ),
                ),
            ]),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        Text(name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppType.headline(context).copyWith(color: b.ink)),
        const SizedBox(height: AppSpace.sm),
        Wrap(alignment: WrapAlignment.center, spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          if (role.isNotEmpty) chip(Icons.verified_user_rounded, appRoleLabel(role)),
          if (email.isNotEmpty) chip(Icons.alternate_email_rounded, email, ltr: true),
          if (username.isNotEmpty)
            ParentComponent(featureKey: 'auth.username', child: chip(Icons.person_pin_rounded, '@$username', ltr: true)),
        ]),
      ]),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Page
// ─────────────────────────────────────────────────────────────────────────────

class AppSettingsPage extends StatefulWidget {
  const AppSettingsPage({
    super.key,
    this.header,
    required this.groups,
    this.footer,
    this.searchThreshold = 8,
    this.searchHint,
    this.gutter,
    this.columns = false,
    this.bleedHeader,
    this.searchOnHero = false,
    this.drill = false,
    this.leadBoxes = const [],
    this.exitBox,
    this.moreSections,
  });

  /// Drill-down mode: the body is a list of category rows (groups with an [AppSettingsGroup.id]); each opens its rows
  /// on its own page. While `moreTilesOn` (D-2326, R2-E) the list is ONE grid: [leadBoxes] under «الأكثر استخدامًا»,
  /// the categories under «كل الأقسام» (or split by [moreSections]), [exitBox] last as the danger row. A search shows today's flat rows. Danger groups stay inline after the list (not while the grid
  /// has an [exitBox]). Fewer than three categories stay flat.
  final bool drill;

  /// D-2326, drill mode while `moreTilesOn`: the role's shortcut boxes ahead of the category boxes.
  final List<AppMoreBox> leadBoxes;

  /// D-2326, drill mode while `moreTilesOn`: the last box (Sign out). Given, the danger groups are not drawn inline
  /// (the caller has moved their rows into a category).
  final AppMoreBox? exitBox;

  /// R2-E, drill mode while `moreTilesOn`: the categories split by `AppSettingsGroup.section` into titled parts
  /// (boxes or one card of rows); null = one part. See [AppSettingsCategoryList.sections].
  final Map<int, AppMoreCategorySection>? moreSections;

  final Widget? header;

  /// A header drawn edge to edge over the page (the More page's hero), above [header] and outside the gutter and
  /// the content width; it runs under the status bar, so it pads for it itself. Null = none (the default).
  final Widget? bleedHeader;

  /// The search is a card riding over the [bleedHeader]'s foot (an [AppHero] with its overlap); the hero then stays
  /// while searching.
  final bool searchOnHero;
  final List<AppSettingsGroup> groups;
  final Widget? footer;

  /// D-1081: on a wide body (≥ [twoColumnMin]) the groups sit in two balanced columns on the content width, the
  /// header and the footer across both; a phone keeps one column.
  final bool columns;

  /// The body width from which [columns] splits the groups.
  static const double twoColumnMin = Breakpoints.contentMax + AppSpace.xl * 2;

  /// A search field appears once the groups hold more tiles than this.
  final int searchThreshold;

  /// The search field's hint ("Search settings" when null); a More page names what its tiles are about.
  final String? searchHint;

  /// The side gutter; null follows the page gutter (16 on phones, 24 above).
  final double? gutter;

  @override
  State<AppSettingsPage> createState() => _AppSettingsPageState();
}

class _AppSettingsPageState extends State<AppSettingsPage> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  bool get _drilling => widget.drill && widget.groups.where((g) => !g.danger && g.id != null).length >= 3;

  int get _tileCount => widget.groups.fold(0, (n, g) => n + g.children.length);

  /// Groups that match [q] (every group when the query is empty).
  List<AppSettingsGroup> _filtered(String q) {
    final needle = q.trim().toLowerCase();
    if (needle.isEmpty) return widget.groups;
    final out = <AppSettingsGroup>[];
    for (final g in widget.groups) {
      final kept = [
        for (final w in g.children)
          if (w is AppSettingsSearchable && (w as AppSettingsSearchable).searchText.toLowerCase().contains(needle)) w,
      ];
      if (kept.isNotEmpty) out.add(g.copyWith(children: kept));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final searchable = _tileCount > widget.searchThreshold;
    final side = EdgeInsets.symmetric(horizontal: widget.gutter ?? AppSpace.gutter(MediaQuery.sizeOf(context).width));
    final bleed = widget.bleedHeader;
    return SafeArea(
      top: bleed == null,
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _query,
        builder: (context, q, _) {
          final groups = _filtered(searchable ? q.text : '');
          final searching = searchable && q.text.trim().isNotEmpty;
          return LayoutBuilder(builder: (context, box) {
          final drill = !searching && _drilling;
          final two = !drill && widget.columns && box.maxWidth >= AppSettingsPage.twoColumnMin && groups.length > 1;
          final content = ContentBox(
              width: two ? AppWidth.content : null,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SizedBox(height: searchable && widget.searchOnHero && bleed != null ? 0 : AppSpace.lg),
                if (bleed == null && widget.header != null && !searching) Padding(padding: side, child: widget.header),
                if (searchable && !(widget.searchOnHero && bleed != null)) ...[
                  if (bleed == null && widget.header != null && !searching) const SizedBox(height: AppSpace.lg),
                  Padding(
                    padding: side,
                    child: TextField(
                      controller: _query,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: widget.searchHint ?? 'settings_search'.tr,
                        prefixIcon: Icon(Icons.search_rounded, size: AppIconSize.md, color: c.textLight),
                        suffixIcon: q.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'clear'.tr,
                                constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
                                icon: Icon(Icons.close_rounded, color: c.textLight, size: AppIconSize.md),
                                onPressed: _query.clear,
                              ),
                      ),
                    ),
                  ),
                ],
                // under a hero the search comes first (the More pages' order)
                if (bleed != null && widget.header != null && !searching) ...[
                  if (searchable && !widget.searchOnHero) const SizedBox(height: AppSpace.md),
                  Padding(padding: side, child: widget.header),
                ],
                if (groups.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.xl),
                    child: Column(children: [
                      Icon(Icons.search_off_rounded, size: AppIconSize.hero, color: c.textLight),
                      const SizedBox(height: AppSpace.sm),
                      Text('settings_no_match'.tr, textAlign: TextAlign.center, style: AppType.body(context)),
                    ]),
                  ),
                // every group brings its own 32 above its heading (the editorial rhythm): nothing between them
                if (drill && (searchable || widget.header != null)) SizedBox(height: widget.searchOnHero ? AppSpace.md : AppSpace.lg),
                if (drill)
                  Padding(
                    padding: side,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      AppSettingsCategoryList(
                        groups: [for (final g in groups) if (!g.danger && g.id != null) g],
                        onOpen: (g) => openSettingsCategory(context, g),
                        lead: widget.leadBoxes,
                        exit: widget.exitBox,
                        sections: widget.moreSections,
                      ),
                      for (final g in groups)
                        if (g.danger ? !(moreTilesOn && widget.exitBox != null) : g.id == null) g,
                    ]),
                  )
                else if (two)
                  Padding(
                    padding: side,
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (final (i, part) in appSettingsColumns(groups).indexed) ...[
                        if (i > 0) const SizedBox(width: AppSpace.lg),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: part)),
                      ],
                    ]),
                  )
                else
                  for (final g in groups) Padding(padding: side, child: g),
                if (widget.footer != null && !searching) ...[
                  const SizedBox(height: AppSpace.lg),
                  Padding(padding: side, child: widget.footer),
                ],
                const SizedBox(height: AppSpace.xl),
              ]),
            );
          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: bleed != null && searchable && widget.searchOnHero
                ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    AppHeroOverlap(
                      hero: bleed,
                      body: ContentBox(
                        child: Padding(
                          padding: side,
                          child: AppCard(
                            child: AppSearchField(controller: _query, hint: widget.searchHint ?? 'settings_search'.tr, onChanged: (_) {}),
                          ),
                        ),
                      ),
                    ),
                    content,
                  ])
                : bleed == null || searching
                ? content
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [bleed, content]),
          );
          });
        },
      ),
    );
  }
}

/// The groups in two columns of about the same height (counted in rows, a heading worth two), in order: the first
/// column takes groups until it holds half the rows.
List<List<AppSettingsGroup>> appSettingsColumns(List<AppSettingsGroup> groups) {
  int weight(AppSettingsGroup g) => g.children.length + 2;
  final total = groups.fold<int>(0, (n, g) => n + weight(g));
  final first = <AppSettingsGroup>[];
  var sum = 0;
  for (final g in groups) {
    if (first.isNotEmpty && sum + weight(g) / 2 > total / 2) break;
    first.add(g);
    sum += weight(g);
  }
  return [first, groups.sublist(first.length)];
}

/// One shortcut tile of [AppShortcutRow] (profile E, D-1081).
class AppShortcut {
  const AppShortcut({required this.key, required this.icon, required this.label, required this.hint, required this.onTap, this.featureKey});
  final String key;
  final IconData icon;
  final String label, hint;
  final VoidCallback onTap;
  final String? featureKey;
}

/// The shortcut tiles in one row: equal tiles, the icon on a primary tint, a two-line label; a switched-off entry
/// leaves no hole.
class AppShortcutRow extends StatelessWidget {
  const AppShortcutRow({super.key, required this.items});
  final List<AppShortcut> items;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shown = [for (final x in items) if (x.featureKey == null || !AppConfig.disableList.contains(x.featureKey)) x];
    if (shown.isEmpty) return const SizedBox.shrink();
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final (i, x) in shown.indexed) ...[
        if (i > 0) const SizedBox(width: AppSpace.xs),
        Expanded(
          child: Semantics(
            button: true,
            label: x.hint,
            excludeSemantics: true,
            child: Material(
              color: c.cardBg,
              shape: RoundedRectangleBorder(borderRadius: AppRadius.cardAll, side: BorderSide(color: c.divider)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: ValueKey(x.key),
                onTap: x.onTap,
                child: Tooltip(
                  message: x.hint,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs, vertical: AppSpace.sm),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Container(
                        width: AppSettingsTile.well,
                        height: AppSettingsTile.well,
                        decoration: BoxDecoration(color: c.primaryTint, borderRadius: AppRadius.chipAll),
                        child: Icon(x.icon, size: AppIconSize.md, color: c.blockAccentInk(c.primary, c.cardBg)),
                      ),
                      const SizedBox(height: AppSpace.xs),
                      Text(x.label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: AppType.meta(context).copyWith(color: c.textDark, fontWeight: FontWeight.w500)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ]);
  }
}

/// The app's name and version at the very end of an account page; nothing until the version is known.
class AppVersionLine extends StatelessWidget {
  const AppVersionLine({super.key});

  static Future<String>? _version;

  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
        future: _version ??= PackageInfo.fromPlatform().then((i) => i.version).catchError((_) => ''),
        builder: (context, snap) {
          final v = snap.data ?? '';
          if (v.isEmpty) return const SizedBox.shrink();
          return Text('${AppIdentity.instance.name} $v',
              textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: context.colors.textLight));
        },
      );
}
