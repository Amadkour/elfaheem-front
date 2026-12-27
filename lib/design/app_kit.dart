// lib/design/app_kit.dart
//
// THE premium component kit of the whole app — one import for every role (student · teacher · parent · admin ·
// organization):
//
//     import 'package:flutter_education_app/design/app_kit.dart';
//
// It is the Data Lab design language (theme radii & shadows, gradient hero with glass stats, tinted pills,
// calm banners, skeleton shimmer instead of spinners) + the organization kit (cards, stat tiles, empty states,
// picker, audience/permission inputs), under role-neutral names. Everything reads the LIVE theme
// (context.colors), and raw Material widgets are styled by ThemeConfigProvider.materialTheme(), so a screen built
// from these pieces looks the same in every role and follows the theme the super admin picks.
//
// The full system (tokens, type scale, gradient rules, every component with examples): lib/design/README.md.
//
// Rule of thumb for new screens:
//   dashboard page   → AppPageHeader + AppSection      records       → AppDataTable (cards on phones by itself)
//   actions          → AppButton.primary / secondary / tonal / ghost / danger · AppIconButton
//   KPIs             → AppKpiGrid(AppKpiCard …, one highlight: true)   status → AppStatusBadge(tone:)
//   tabs             → AppTabs / AppUnderlineTabs      side panel    → showAppDrawer · dialog → showAppDialog
//   desk page tabs   → AppSideTabsFrame(items: [AppSideTabItem(…)], …) (rail ≥ 1000 · compact ≥ 700 · bottom dock;
//                      the page width picks it; app_side_tabs.dart)
//   load / error     → AppStateView / AppErrorState (appErrorMessage(e), never '$e') · AppUnsavedGuard on forms
//   page header      → AppHeader (Scaffold / BasePage appBar: gradient, collapses by itself) · AppBackButton
//   big intro card   → AppHero(+ AppHeroStat)        section title → AppSectionTitle
//   any number       → AppNumberField(controller:, label:, min:, max:, step:)   gradient → AppGradients / AppMeshSurface
//   content block    → AppCard (paper: tone + warm hairline, radius 16, no shadow) · AppActionCard (icon, title,
//                      one sentence, a count) — a tinted container for one subject is AppBlock (radius 24)
//   numbers          → AppStatTile in an AppGrid (paper) · the page's ONE key figure → AppKpiCard(highlight: true)
//   nothing yet      → AppEmpty (a drawn plate, an editorial headline, one action; app_states.dart)
//   loading          → AppListSkeleton / AppSkeletonBox in an AppShimmer (warm bones, never a spinner)
//                      a page that is not here yet → AppLogoLoader (the mark writing itself; small / medium / large)
//   tip / warning    → AppBanner                       quick actions → AppPill
//   steps / journey  → AppRoadmap(nodes: [AppRoadmapNode(title:, state: done|current|todo|warn, actionLabel:, onAction:)])
//                      (connected nodes; vertical on phones, a row on wide boxes ≤ 6 nodes; the next one is the
//                      block with its button) · one request's path → AppStatusPath.request(reached: 0..2) (app_roadmap.dart)
//   form             → AppField / AppPicker / AppSwitchRow / AppPrimaryButton
//   on/off toggle    → AppSwitch / AppSwitchTile (the ONLY switch look in the app — never Switch/SwitchListTile)
//   any time / date  → AppTime.time / date / dateTime (UTC instant) · AppTime.clock("HH:MM") (12h/24h + timezone)
//   sheet / confirm  → showAppSheet / appConfirm       status        → AppBadgePill
//   sheet content    → AppSheetContent(title:, children: […])  (header + side-padded, scrolling body; showAppSheet
//                      itself draws no padding)
//   table export     → showAppExportSheet(context, AppTableExport(...))  (Excel · Word · PDF + column picker)
//   wide table/grid  → AppHScroll(child: …)  (draggable scrollbar · mouse drag · shift+wheel)
//   pull-to-refresh  → AppRefresh(onRefresh: provider.load, child: ListView(…)) + AppRefreshAction(onRefresh: …)
//                      in the app bar for mouse users (app_refresh.dart) — never a RefreshIndicator by hand
//   "needs attention"→ AttentionBadge(tabKey: AttentionTabs.x, child: …) (count + deep links, GET /me/attention)
//   role dashboard   → AppShell(width:, currentIndex:, onTap:, items: [DashboardItem(…, attentionKeys:)]) — the one
//                      sidebar / rail / bottom-bar shell, badges resolved at the leaf (app_shell.dart, D-062)
//   premium home     → AppGreetingHero(greeting:, summary:, ring:, cta: AppGreetingHeroButton(…)) (or HomeHeader(
//   (D-631)            greetingHero: true)) · AppStatCard(icon:, value:, label:, tone:, footer:, delta:) ×4 in an
//                      AppKpiGrid · AppKpiSpark · AppRingStat · AppShortcutGrid([AppShortcutTile(…)]) ·
//                      AppSectionCard(title:, actions:, tabs:, child:) · AppBreadcrumb (app_dashboard_kit.dart)
//   chart / trend    → AppTrendTile(label:, value:, delta:, spark:) · AppBarChart(series:, labels:) · AppDonut(parts:)
//                      · AppSparkline(values) · AppLegend — pure CustomPaint, theme palette (app_charts.dart, D-063)
//   More / settings  → AppSettingsPage(header: AppSettingsHeader(…), groups: [AppSettingsGroup(children: [AppSettingsTile(…)])])
//                      (search past 8 tiles, kill-switch per tile; app_settings.dart)
//   keyboard (web)   → nothing to do: Enter walks a form and presses its primary button, Ctrl+Enter submits a
//                      multi-line field, Esc leaves it, Ctrl+K / "/" jumps to the search box (app_keyboard.dart).
//                      EnterSubmits(onSubmit: …) / EnterSubmits.none decide it by hand for the fields inside.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';

import 'app_area.dart';
import 'app_async.dart';
import 'app_badges.dart';
import 'app_buttons.dart';
import 'app_contrast.dart' show ensureContrast;
import 'app_gradients.dart' show AppBrandLayer;
import 'app_inputs.dart';
import 'app_motion_kit.dart';
import 'app_responsive.dart' show Breakpoints;
import 'app_search_field.dart';
import 'app_sheet_header.dart';
import 'app_side_sheet.dart' show appScrimColor, AppSheetMode;
import 'app_chips.dart';
import 'app_tiles.dart';
import 'app_tokens.dart';
import 'stu_home_tokens.dart';
import '../core/app_digits.dart';
import '../features/admin/admin_common.dart' as admin;
import '../features/org/org_ui.dart' as org;
import 'package:flutter_education_app/features/data_lab/data_lab_widgets.dart' as dl;

// The design system (D-180, lib/design/README.md): tokens, the gradient rules and the components added on top of
// the Data Lab / org kits below.
export 'app_tokens.dart';
export 'app_async.dart';
export 'app_hero.dart';
export 'app_live.dart';
export 'app_blocks.dart';
export 'app_gradients.dart';
export 'app_buttons.dart';
export 'app_badges.dart';
export 'app_area.dart';
export 'app_names.dart';
export 'app_subject_colors.dart';
export 'app_tiles.dart';
export 'app_chips.dart';
export 'app_progress.dart';
export 'app_tabs.dart';
export 'app_inputs.dart';
export 'app_search_field.dart';
export 'app_pagination.dart';
export 'app_data_table.dart';
export 'app_states.dart';
export 'app_overlays.dart';
export 'app_kpi.dart';
export 'app_page_header.dart';
export 'app_header.dart';
export 'app_back_button.dart';
export 'app_side_sheet.dart';
export 'app_sheet_header.dart';
export 'app_depth.dart';
export 'app_focus_mode.dart';
export 'app_number_field.dart';
export 'app_notice.dart' show showAppNotice;
export 'app_errors.dart';
export 'app_switch.dart';
export 'app_refresh.dart';
export 'app_logo_loader.dart';
export 'app_shell.dart';
export 'app_side_tabs.dart';
export 'app_charts.dart';
export 'app_dashboard_kit.dart';
export 'app_settings.dart';
export 'app_more_grid.dart';
export 'app_keyboard.dart' show EnterSubmits;
export 'attention_badge.dart';
export '../core/attention/attention_service.dart' show AttentionService, AttentionTabs, AttentionItem;
export 'app_hscroll.dart';
export 'app_roadmap.dart';
export 'app_responsive.dart' show AppWidthBox;
export 'app_table_export.dart' show showAppExportSheet, exportAppTable, AppTableExport, AppExportColumn, AppColType, AppColAlign, AppTotal, AppExportFormat, AppStatusTone, bilingualExport;
export '../core/app_time.dart';
export '../features/org/org_ui.dart'
    show hexColor, statusColor, statusLabel, priorityColor, priorityLabel, relTime, permsFromJson, permsToJson,
        fileSizeLabel;

// ── Data Lab language ───────────────────────────────────────────────────────
typedef AppPill = dl.DlActionPill;
typedef AppProgressBar = dl.DlBar;
typedef AppRing = dl.DlRing;
typedef AppAvatar = dl.DlAvatar;
typedef AppTag = dl.DlTag;
typedef AppSectionTitle = dl.DlSectionTitle;
typedef AppPrimaryButton = dl.DlPrimaryButton;
// AppField is the kit's own text field now (app_inputs.dart, exported above): the same constructor as the Data
// Lab's DlField, in the Warm Editorial field language (label above, warm well, the 2 px ring).
typedef AppChoiceChip = AppChip;
typedef AppStatChip = dl.DlStatChip;
typedef AppShimmer = dl.DlShimmer;
typedef AppBanner = dl.DlBanner;

/// One text style helper for the whole app (same as the Data Lab's).
TextStyle appText(double size, {FontWeight w = FontWeight.w500, Color? c, double? h}) => dl.dlText(size, w: w, c: c, h: h);

/// Traffic-light colour for 0–100 (grades, completion, attendance …).
Color appScoreColor(BuildContext context, double? v) => dl.dlScoreColor(context, v);

// ── Organization kit (role-neutral names) ──────────────────────────────────
typedef AppGrid = org.OrgGrid;
typedef AppBadgePill = org.OrgPill;
typedef AppInfoRow = org.OrgInfoRow;
typedef AppAsync = org.OrgAsync;
typedef AppSwitchRow = org.OrgSwitchRow;
// AppPicker is the kit's own "choose one" field now (below): the same constructor as the org kit's OrgPickField,
// drawn like AppField and AppDropdown.
typedef AppAudiencePicker = org.OrgAudiencePicker;

// ── Sheets, confirmations, toasts ──────────────────────────────────────────
/// The app's sheet (D-710): sized to its content — a centred dialog on wide windows, a bottom sheet on phones.
/// [AppSheetMode.side] opens the full-height side panel instead: only for a real editor or detail panel.
Future<T?> showAppSheet<T>(BuildContext context, Widget Function(BuildContext) builder,
        {AppSheetMode mode = AppSheetMode.auto, double? width}) =>
    admin.showAdminSheet<T>(context, builder, mode: mode, width: width);

/// "Are you sure?" with one message. The paper dialog (radius 28, the warm scrim, `AppPopIn`, D-612) with a tinted
/// mark on top, the message centred in the body role, and two equal buttons: Cancel, then Confirm — the danger fill
/// when [danger]. Resolves true only on Confirm.
Future<bool> appConfirm(BuildContext context, {required String message, bool danger = false, String? confirmLabel, String? cancelLabel}) async {
  final scoped = AppAreaScope.keeper(context);
  final r = await showDialog<bool>(
    context: context,
    barrierColor: appScrimColor(context),
    builder: (ctx) => scoped(Directionality(
        textDirection: admin.dir,
        child: AppConfirmDialog(message: message, danger: danger, confirmLabel: confirmLabel, cancelLabel: cancelLabel),
      ),
    ),
  );
  return r ?? false;
}

void appToast(String message, {bool error = false}) => admin.toast(message, error: error);

/// The confirm dialog's panel from plain values (public so a layout test can pump it). Pops `true` / `false`.
class AppConfirmDialog extends StatelessWidget {
  const AppConfirmDialog({super.key, required this.message, this.danger = false, this.confirmLabel, this.cancelLabel});

  final String message;
  final bool danger;
  final String? confirmLabel;

  /// The way out's label (null = «Cancel»): a question that itself cancels something says «Back» (`ds_back`).
  final String? cancelLabel;

  /// The widest a question gets: two buttons side by side and a short measure.
  static const double maxWidth = 440;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tint = danger ? c.danger : (c.isDark ? c.primaryLight : c.primary);
    final badge = danger ? c.dangerTint : c.primaryTint;
    final confirm = confirmLabel ?? 'confirm'.tr;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(AppSpace.md),
      child: AppPopIn(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxWidth),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.sheet),
              boxShadow: AppElevation.of(context, 4),
            ),
            child: Material(
              color: c.cardBg,
              surfaceTintColor: Colors.transparent,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.sheet),
                side: AppElevation.border(context, 4)?.top ?? BorderSide.none,
              ),
              child: Semantics(
                scopesRoute: true,
                explicitChildNodes: true,
                namesRoute: true,
                label: message,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.lg),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Center(
                      child: SizedBox(
                        width: AppTouch.min,
                        height: AppTouch.min,
                        child: DecoratedBox(
                          decoration: BoxDecoration(color: badge, borderRadius: AppRadius.controlAll),
                          child: Icon(
                            danger ? Icons.warning_amber_rounded : Icons.help_outline_rounded,
                            size: AppIconSize.lg,
                            color: tint,
                          ),
                        ),
                      ),
                    ),
                    AppSpace.gapMd,
                    // long messages / big text scale / 320 px: scroll inside the dialog instead of overflowing
                    Flexible(
                      child: SingleChildScrollView(
                        child: Text(message,
                            textAlign: TextAlign.center,
                            style: AppType.body(context).copyWith(color: c.textDark, height: 1.5)),
                      ),
                    ),
                    AppSpace.gapLg,
                    Row(children: [
                      Expanded(
                        child: AppButton.secondary(
                          key: const ValueKey('app.confirm.cancel'),
                          label: cancelLabel ?? 'exam_cancel'.tr,
                          expand: true,
                          onPressed: () => Navigator.pop(context, false),
                        ),
                      ),
                      AppSpace.gapSm,
                      Expanded(
                        child: danger
                            ? AppButton.dangerFilled(
                                key: const ValueKey('app.confirm.ok'),
                                label: confirm,
                                expand: true,
                                onPressed: () => Navigator.pop(context, true),
                              )
                            : AppButton.primary(
                                key: const ValueKey('app.confirm.ok'),
                                label: confirm,
                                expand: true,
                                onPressed: () => Navigator.pop(context, true),
                              ),
                      ),
                    ]),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// D-1081: the primary → gold edge of a screen's ONE main card around any [child] (AppCard(highlight: true) uses
/// it; a block such as the home's attention block wraps itself in it). [radius] is the child's outer radius.
class AppHighlightEdge extends StatelessWidget {
  const AppHighlightEdge({super.key, required this.child, this.radius = AppRadius.card});

  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
            gradient: AppBrandLayer.highlightEdge(context), borderRadius: BorderRadius.circular(radius + AppBorder.strong)),
        child: Padding(padding: const EdgeInsets.all(AppBorder.strong), child: child),
      );
}

// ── Cards (the redesign kit, KIT_SPEC §5.3) ─────────────────────────────────────────────────────────────────────

/// The four card looks: raised (the default: the card on the page with the kit shadow), flat (the kit line, no
/// shadow), tint (a soft wash of a tone with a darker edge), dark (the area gradient, on-hero inks).
enum AppCardVariant { raised, flat, tint, dark }

/// The card: radius 20 on phones, 24 from 700 px (`AppRadius.cardFor`); padding `AppSpace.card` / `cardWide` unless
/// [padding] is given. [title] / [action] draw a head row above [child]. A tappable card presses in (AppJelly under
/// a student area, AppPressScale otherwise) and rises under the mouse. [highlight] (D-1081) gives the ONE main card
/// of a screen a thin primary → gold edge — never two per screen. An [onTap] that returns a Future (or [busy]) draws
/// a thin ring in the top-end corner and ignores taps until it completes (D-1937).
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.onTap,
    this.busy = false,
    this.onLongPress,
    this.highlight = false,
    this.variant = AppCardVariant.raised,
    this.tone,
    this.title,
    this.action,
    this.radius,
  });

  final Widget child;

  /// The corner radius; null: `AppRadius.cardFor` the screen width.
  final double? radius;

  /// Null: `AppSpace.card` below 700 px, `AppSpace.cardWide` from it.
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  /// A returned Future = busy until it completes (D-1937).
  final AppAsyncCallback? onTap;

  /// ORed with a running onTap Future.
  final bool busy;

  /// D-1081: the screen's ONE main card: a primary → gold edge.
  final bool highlight;

  /// A long press (e.g. starts a selection); null: none.
  final VoidCallback? onLongPress;
  final AppCardVariant variant;

  /// The tone of a [AppCardVariant.tint] card (default: the area set's tone).
  final KitTone? tone;

  /// A head row: the title (AppType.section) and an [action] at the end.
  final String? title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    if (onTap == null) return _card(context, busy, null);
    return AppAsyncTap(onTap: onTap, busy: busy, builder: (b, run) => _card(context, b, run));
  }

  /// The action on the card's end edge (`.k-ch`: space-between), whatever room its share of the row leaves.
  static Widget _headAction(Widget a) {
    if (a is Flexible && a.fit == FlexFit.tight) return a;
    return Flexible(
      flex: a is Flexible ? a.flex : 1,
      child: Align(alignment: AlignmentDirectional.centerEnd, heightFactor: 1, child: a is Flexible ? a.child : a),
    );
  }

  Widget _card(BuildContext context, bool busy, VoidCallback? tap) {
    final c = context.colors;
    final kit = c.kit;
    final width = MediaQuery.sizeOf(context).width;
    final r = this.radius ?? AppRadius.cardFor(width);
    final radius = BorderRadius.circular(r);
    final tappable = onTap != null || onLongPress != null;
    final dark = variant == AppCardVariant.dark;
    final set = AppAreaScope.of(context);

    Widget content = child;
    if (title != null || action != null) {
      content = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          if (title != null)
            Expanded(
              child: Text(title!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.section(context).copyWith(color: dark ? c.onHero : null)),
            )
          else
            const Spacer(),
          // Flexible: a long action shrinks on a 320 px phone instead of overflowing; a short one keeps its size.
          if (action != null) ...[AppSpace.gapSm, _headAction(action!)],
        ]),
        const SizedBox(height: StuHome.cardInnerGap),
        child,
      ]);
    }
    if (dark) {
      content = DefaultTextStyle.merge(
        style: TextStyle(color: c.onHero),
        child: IconTheme.merge(data: IconThemeData(color: c.onHero), child: content),
      );
    }
    // the design's card (StuHome): padding 20 (phone 16), inner gap 14, no border in light mode under a gradient kit
    final pad = padding ??
        (width < Breakpoints.mobile
            ? const EdgeInsets.all(StuHome.cardPadPhone)
            : const EdgeInsets.all(StuHome.cardPadWide));
    Widget body = Padding(padding: pad, child: content);
    if (busy) {
      // D-1937: a thin ring in the top-end corner; the content keeps its place
      body = Stack(children: [
        body,
        PositionedDirectional(
          top: AppSpace.xs,
          end: AppSpace.xs,
          child: AppBusySpinner(size: AppIconSize.sm, strokeWidth: 2, color: dark ? c.onHero : set.ink),
        ),
      ]);
      body = Semantics(value: appBusyText(), liveRegion: true, child: body);
    }

    final Decoration deco;
    final t = tone ?? set.tone;
    switch (variant) {
      case AppCardVariant.raised:
        deco = BoxDecoration(color: c.cardBg, borderRadius: radius);
      case AppCardVariant.flat:
        final borderless = kit.gradient && AppAreaScope.playful(context) && Theme.of(context).brightness == Brightness.light;
        deco = BoxDecoration(
            color: c.cardBg,
            borderRadius: radius,
            border: borderless ? null : Border.all(color: kit.line, width: AppBorder.strong));
      case AppCardVariant.tint:
        deco = BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [c.cardBg, c.cardBg, t.tint],
            stops: const [0, .5, 1],
          ),
          borderRadius: radius,
          border: Border.all(color: Color.lerp(t.tint, t.color, .25)!, width: AppBorder.strong),
        );
      case AppCardVariant.dark:
        final rtl = Directionality.of(context) == TextDirection.rtl;
        deco = BoxDecoration(
          gradient: RadialGradient(
            center: Alignment((rtl ? 1 : -1) * 0.7, -1.6),
            radius: 1.4,
            colors: set.heroStops,
            stops: const [0, .45, 1],
          ),
          borderRadius: radius,
        );
    }

    Widget card = Material(
      type: MaterialType.transparency,
      child: Ink(
        decoration: deco,
        child: tappable
            ? InkWell(onTap: busy ? null : tap, onLongPress: busy ? null : onLongPress, borderRadius: radius, child: body)
            : body,
      ),
    );
    card = ClipRRect(borderRadius: radius, child: card);
    if (highlight) card = AppHighlightEdge(radius: r, child: card);
    final shadowed = variant == AppCardVariant.raised || dark;
    if (shadowed) {
      card = AppLift(hover: tappable, radius: radius, child: card);
    }
    if (tappable) {
      card = AppAreaScope.playful(context)
          ? AppJelly(wide: true, child: card)
          : AppPressScale(enabled: true, child: card);
    }
    return Padding(padding: margin ?? EdgeInsets.zero, child: card);
  }
}

/// A tappable row that leads somewhere: the kit's [AppTile] with a tinted icon, a title, one human sentence and a
/// count over the icon. The chevron mirrors by itself.
class AppActionCard extends StatelessWidget {
  const AppActionCard({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.color,
    this.badge = 0,
    this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  /// The icon's tone (the area set's by default).
  final Color? color;

  /// A count over the icon (0 = none).
  final int badge;
  final AppAsyncCallback? onTap;

  /// Replaces the chevron (a pill, a switch); at most 150 px wide.
  final Widget? trailing;

  static const double _trailingMax = 150;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = appToneFor(context, color);
    return AppTile(
      leading: AppCountBadge(count: badge, child: AppIconBox(icon: icon, tone: tone)),
      tone: tone,
      title: title,
      subtitle: subtitle,
      onTap: onTap,
      trailing: trailing != null
          ? ConstrainedBox(constraints: const BoxConstraints(maxWidth: _trailingMax), child: trailing)
          : Icon(Icons.chevron_right_rounded, color: c.textLight),
    );
  }
}

/// A [KitTone] for an old caller's single [color] (null: the area set's tone).
KitTone appToneFor(BuildContext context, Color? color) {
  if (color == null) return AppAreaScope.of(context).tone;
  final tint = appTintOn(context, color);
  return KitTone(color, tint, appInkOn(context, color, tint));
}

/// A small counter tile on the well (two per row on phones, a strip of up to 4 on wide screens): an icon box, the
/// figure (rolls once, M10, remembered by its label), a two-line label and an optional [delta].
class AppStatTile extends StatelessWidget {
  const AppStatTile(
      {super.key, required this.icon, required this.label, required this.value, this.color, this.onTap, this.delta});

  final IconData icon;
  final String label;

  /// A number or an already formatted string.
  final dynamic value;

  /// The icon's tone (the area set's by default).
  final Color? color;
  final VoidCallback? onTap;

  /// A signed, already formatted change ("+12%"), drawn in the ok ink.
  final String? delta;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final text = '${value ?? 0}';
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final radius = BorderRadius.circular(AppRadius.tile);
    Widget tile = Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: kit.well,
        borderRadius: radius,
        border: Border.all(color: kit.line, width: AppBorder.strong),
      ),
      child: Row(children: [
        AppIconBox(icon: icon, tone: appToneFor(context, color)),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: AppOdometer(text, memoryKey: 'stat:$label', style: AppType.statFigure(context, wide: wide)),
                ),
              ),
              if (delta != null && delta!.isNotEmpty) ...[
                AppSpace.gapXs,
                Text(appDigits(delta!),
                    maxLines: 1,
                    textDirection: TextDirection.ltr,
                    style: AppType.meta(context).copyWith(color: kit.ok.ink, fontWeight: FontWeight.w600)),
              ],
            ]),
            const SizedBox(height: AppSpace.xxs / 2),
            Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
        ),
      ]),
    );
    if (onTap != null) {
      tile = Material(
        type: MaterialType.transparency,
        child: InkWell(onTap: onTap, borderRadius: radius, child: tile),
      );
      tile = AppAreaScope.playful(context) ? AppJelly(wide: true, child: tile) : AppPressScale(enabled: true, child: tile);
    }
    return Semantics(
      container: true,
      button: onTap != null,
      label: '$label: ${appDigits(text)}${delta == null ? '' : ' ($delta)'}',
      excludeSemantics: true,
      child: tile,
    );
  }
}

// ── Skeletons (warm bones; the page does not jump when data arrives) ───────

/// One bone of a skeleton: a rounded bar in a warm tone (the input surface pulled toward the hairline), pulsed by
/// the [AppShimmer] around it.
class AppSkeletonBox extends StatelessWidget {
  const AppSkeletonBox({super.key, this.width, this.height = 12, this.radius = AppSpace.xs});

  final double? width;
  final double height, radius;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: width,
      height: height,
      // the kit's bones (KIT_SPEC §5.9): the track tone (the divider in dark mode)
      decoration: BoxDecoration(
        color: c.kit.track,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// The calm shape of a list while it loads — the page does not jump when data arrives. Shrink-wrapped, so it also
/// works inside another scroll view (a chat's ListView) where the height is unbounded.
class AppListSkeleton extends StatelessWidget {
  const AppListSkeleton({super.key, this.items = 6, this.withAvatar = true, this.padding});
  final int items;
  final bool withAvatar;
  final EdgeInsetsGeometry? padding;

  static const double _avatar = AppTouch.min - AppSpace.xxs;
  static const double _boneTitle = 12, _boneMeta = 10;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppShimmer(
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: padding ?? const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, 0),
        itemCount: items,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
        itemBuilder: (_, i) => Container(
          padding: const EdgeInsets.all(AppSpace.sm + 2),
          decoration: BoxDecoration(
            color: c.cardBg,
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: c.divider, width: AppBorder.hairline),
          ),
          child: Row(children: [
            if (withAvatar) ...[
              const AppSkeletonBox(width: _avatar, height: _avatar, radius: AppRadius.chip),
              AppSpace.gapSm,
            ],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                AppSkeletonBox(width: 120.0 + (i * 37) % 90, height: _boneTitle),
                const SizedBox(height: AppSpace.xs),
                AppSkeletonBox(width: 70.0 + (i * 23) % 60, height: _boneMeta),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}


// ── Choose one: AppDropdown · AppPicker share ONE sheet and ONE well ────────
/// One row of a pick sheet.
class _PickOption<T> {
  const _PickOption(this.value, this.child, this.text, {this.enabled = true});
  final T? value;
  final Widget child;
  final String text;
  final bool enabled;
}

class _Pick<T> {
  const _Pick(this.value);
  final T? value;
}

/// The kit's pick sheet on its own, for a compact inline trigger that is not a field well (a filter bar's value):
/// `value → text` options, a check on [current]; the picked value, or null when dismissed.
Future<T?> showAppPickSheet<T extends Object>(BuildContext context,
    {required String title, required Map<T, String> options, T? current}) async {
  final picked = await _showPickSheet<T>(
    context,
    title: title,
    options: [for (final e in options.entries) _PickOption<T>(e.key, Text(e.value), e.value)],
    current: current,
  );
  return picked?.value;
}

/// The sheet behind [AppDropdown] and [AppPicker]: the title, a search box once the list is long, 48 px rows with a
/// check on the current one, the kit's radius and type.
Future<_Pick<T>?> _showPickSheet<T>(
  BuildContext context, {
  required String title,
  required List<_PickOption<T>> options,
  required T? current,
}) {
  var query = '';
  return showAppSheet<_Pick<T>>(context, (ctx) => StatefulBuilder(builder: (ctx, set) {
        final c = ctx.colors;
        final shown = options.where((o) => query.isEmpty || o.text.toLowerCase().contains(query.toLowerCase())).toList();
        final rows = <Widget>[
          for (final o in shown)
            _PickRow(
              selected: o.value == current,
              enabled: o.enabled,
              onTap: () => Navigator.pop(ctx, _Pick<T>(o.value)),
              child: o.child,
            ),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSpace.lg),
              child: Text(admin.t('ما لقينا شي', 'No results'),
                  textAlign: TextAlign.center, style: AppType.body(ctx).copyWith(color: c.textMedium)),
            ),
        ];
        return AppSheetContent(
          title: title,
          children: [
            if (options.length > 8)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: AppSearchField(
                  hint: admin.t('ابحث', 'Search'),
                  debounce: const Duration(milliseconds: 120),
                  onChanged: (q) => set(() => query = q),
                ),
              ),
            ...rows,
          ],
        );
      }));
}

class _PickRow extends StatelessWidget {
  const _PickRow({required this.selected, required this.enabled, required this.onTap, required this.child});
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = selected ? ensureContrast(c.primary, [Color.alphaBlend(c.primaryTint, c.cardBg)]) : c.textDark;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xxs),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: AppRadius.controlAll,
          child: Opacity(
            opacity: enabled ? 1 : 0.45,
            child: Container(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
              decoration: BoxDecoration(color: selected ? c.primaryTint : null, borderRadius: AppRadius.controlAll),
              child: Row(children: [
                Expanded(
                  child: DefaultTextStyle.merge(
                    style: (selected ? AppType.bodyStrong(context) : AppType.row(context)).copyWith(color: ink),
                    child: child,
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: AppSpace.sm),
                  Icon(Icons.check_circle_rounded, size: AppIconSize.md, color: ink),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The well of a "choose one" field: the kit's decoration, the value in the field's text style, a chevron at the
/// end, the 2 px ring while the well has keyboard focus. The label (when there is one) sits above it.
class _PickWell extends StatefulWidget {
  const _PickWell({
    required this.label,
    required this.decoration,
    required this.isEmpty,
    required this.enabled,
    required this.onTap,
    required this.child,
    this.bottomGap = 0,
  });

  final String? label;
  final InputDecoration decoration;
  final bool isEmpty;
  final bool enabled;
  final VoidCallback onTap;
  final Widget child;
  final double bottomGap;

  @override
  State<_PickWell> createState() => _PickWellState();
}

class _PickWellState extends State<_PickWell> {
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final well = Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: AppRadius.controlAll,
        onTap: widget.enabled ? widget.onTap : null,
        onFocusChange: (v) => setState(() => _focus = v),
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        focusColor: Colors.transparent,
        mouseCursor: widget.enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: InputDecorator(
          decoration: widget.decoration,
          isEmpty: widget.isEmpty,
          isFocused: _focus && appKeyboardFocus(),
          child: DefaultTextStyle.merge(
            style: appFieldTextStyle(context),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            child: widget.child,
          ),
        ),
      ),
    );
    final label = widget.label;
    return Padding(
      padding: EdgeInsets.only(bottom: widget.bottomGap),
      child: Semantics(
        container: true,
        button: true,
        enabled: widget.enabled,
        label: label,
        child: label == null
            ? well
            : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                AppFieldLabel(label),
                well,
              ]),
      ),
    );
  }
}

/// The kit's decoration for a pick well, keeping what a caller's own [InputDecoration] said about the hint, helper,
/// error, prefix, density and padding — never its label (drawn above) or its borders (the kit's).
InputDecoration _pickDecoration(BuildContext context, InputDecoration? given, {required bool enabled}) {
  final c = context.colors;
  final deco = appFieldDecoration(
    context,
    hint: given?.hintText,
    helper: given?.helperText,
    errorText: given?.errorText,
    dense: given?.isDense ?? false,
    enabled: enabled,
    suffix: Icon(Icons.expand_more_rounded, size: AppIconSize.lg, color: enabled ? c.textMedium : c.textLight),
  );
  return deco.copyWith(
    prefixIcon: given?.prefixIcon,
    prefix: given?.prefix,
    prefixText: given?.prefixText,
    contentPadding: given?.contentPadding,
    counterText: given?.counterText,
  );
}

/// Drop-in replacement for DropdownButtonFormField / DropdownButton (same `items`, `onChanged`, `decoration`,
/// `initialValue` / `value`, `hint`): looks like every other field (the kit's well; a `labelText` in the decoration is
/// drawn ABOVE the well), opens a bottom sheet with the items (search when the list is long), a check on the current
/// one, safe-area and RTL/LTR aware.
class AppDropdown<T> extends StatefulWidget {
  const AppDropdown({
    super.key,
    required this.items,
    required this.onChanged,
    this.initialValue,
    this.value,
    this.decoration,
    this.hint,
    this.isExpanded = true,
    this.enabled = true,
  });

  final List<DropdownMenuItem<T>>? items;
  final ValueChanged<T?>? onChanged;
  final T? initialValue;
  final T? value;
  final InputDecoration? decoration;
  final Widget? hint;
  final bool isExpanded; // kept for API compatibility (always full width)
  final bool enabled;

  @override
  State<AppDropdown<T>> createState() => _AppDropdownState<T>();
}

class _AppDropdownState<T> extends State<AppDropdown<T>> {
  late T? _value = widget.value ?? widget.initialValue;

  @override
  void didUpdateWidget(covariant AppDropdown<T> old) {
    super.didUpdateWidget(old);
    final v = widget.value ?? widget.initialValue;
    if (v != (old.value ?? old.initialValue)) _value = v;
  }

  String _plain(Widget w) => w is Text ? (w.data ?? w.textSpan?.toPlainText() ?? '') : '';

  Future<void> _open() async {
    final items = widget.items ?? const [];
    final label = widget.decoration?.labelText ?? widget.decoration?.hintText ?? '';
    final picked = await _showPickSheet<T>(
      context,
      title: label,
      options: [for (final i in items) _PickOption<T>(i.value, i.child, _plain(i.child), enabled: i.enabled)],
      current: _value,
    );
    if (picked == null || !mounted) return;
    setState(() => _value = picked.value);
    widget.onChanged?.call(picked.value);
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items ?? const [];
    final sel = items.where((i) => i.value == _value).toList();
    final enabled = widget.enabled && widget.onChanged != null && items.isNotEmpty;
    return _PickWell(
      label: widget.decoration?.labelText,
      decoration: _pickDecoration(context, widget.decoration, enabled: enabled),
      isEmpty: sel.isEmpty && widget.hint == null,
      enabled: enabled,
      onTap: _open,
      child: sel.isNotEmpty ? sel.first.child : (widget.hint ?? const SizedBox.shrink()),
    );
  }
}

/// A "choose one" field over a `value → text` map: the label above the well, a tap opens the pick sheet (search for
/// long lists), a "None" row when [allowNone], a check on the current value. The same on phones, tablets and web.
/// (The org kit's `OrgPickField` with the kit's look; 12 px under it like every field.)
class AppPicker<T> extends StatelessWidget {
  const AppPicker({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.allowNone = false,
    this.noneLabel,
    this.icon,
    this.enabled = true,
    this.hint,
  });

  final String label;
  final T? value;
  final Map<T, String> options; // value → shown text (insertion order is kept)
  final ValueChanged<T?> onChanged;
  final bool allowNone;
  final String? noneLabel;
  final IconData? icon;
  final bool enabled;

  /// Shown in the well while nothing is chosen.
  final String? hint;

  String get _none => noneLabel ?? admin.t('بدون', 'None');

  Future<void> _open(BuildContext context) async {
    final picked = await _showPickSheet<T>(
      context,
      title: label,
      options: [
        if (allowNone) _PickOption<T>(null, Text(_none), _none),
        for (final e in options.entries) _PickOption<T>(e.key, Text(e.value), e.value),
      ],
      current: value,
    );
    if (picked != null) onChanged(picked.value);
  }

  @override
  Widget build(BuildContext context) {
    final text = value == null ? (allowNone ? _none : '') : (options[value] ?? '');
    return _PickWell(
      label: label,
      bottomGap: AppSpace.sm,
      decoration: _pickDecoration(
        context,
        InputDecoration(hintText: hint, prefixIcon: icon == null ? null : Icon(icon, size: AppIconSize.md)),
        enabled: enabled,
      ),
      isEmpty: text.isEmpty,
      enabled: enabled,
      onTap: () => _open(context),
      child: Text(text),
    );
  }
}
