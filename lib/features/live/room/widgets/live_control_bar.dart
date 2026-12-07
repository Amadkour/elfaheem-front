// lib/features/live/room/widgets/live_control_bar.dart
//
// The live classroom's control bar — presentational only (no Room / LocalParticipant), so it can be laid out
// in tests. ControlsWidget (controls.dart) builds the list of actions and hands it over.
//
//   width < 600  → mobile: a floating glass pill in the reading direction: the primary actions as icons, "More" (a
//                  bottom sheet with everything that did not fit, the lobby and the secondary actions), red End last.
//   width ≥ 600  → web / desktop: one glass capsule per group (devices | share | people | sound), each button an icon
//                  over its word, then the red End on its own. The groups stay in one physical order in Arabic too (End
//                  is the rightmost, as in the design); inside a group the buttons follow the reading direction. A device
//                  button's list opens with a long press / right click, and "Sound" lists every device.
//
// A [LiveControlAction.pinned] primary (the chat) never moves into "More" on phones: the pill makes room for it and
// its buttons shrink to fit (320 px included).
//
// Recording is not on the bar (D-095): Record / Pause / Resume / Stop and the REC time live in the room's top row
// (live_top_row.dart).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart' show appInk, showAppSheet, AppSheetHeader;
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppPressScale;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/live/room/widgets/live_palette.dart';

/// Breakpoint between the mobile pill and the wide bar.
const double kLiveControlsMobileBreakpoint = 600;

/// One entry of a device picker (microphone / camera / speaker).
class LiveDeviceOption {
  const LiveDeviceOption({required this.label, required VoidCallback this.onTap, this.selected = false});

  /// A title between devices ("Microphone").
  const LiveDeviceOption.header(this.label)
      : onTap = null,
        selected = false;

  final String label;

  /// Null: a title.
  final VoidCallback? onTap;
  final bool selected;
}

/// One button of the bar.
class LiveControlAction {
  const LiveControlAction({
    required this.icon,
    required this.label,
    this.onTap,
    this.key,
    this.active = false,
    this.off = false,
    this.loading = false,
    this.color,
    this.shortcut,
    this.menu,
    this.menuTitle,
    this.badge = 0,
    this.attention,
    this.pinned = false,
    this.compactLabel,
  });

  /// The phone pill's label under the round button when [label] is too long for it ("Request" for "Ask to
  /// share"); tooltips, the "More" sheet and screen readers keep [label]. Null = [label].
  final String? compactLabel;

  final IconData icon;
  final String label;
  /// Null (and not [loading]) → disabled look. Null with a [menu] → tapping opens the menu.
  final VoidCallback? onTap;
  final Key? key;
  /// Accent fill (mic on, camera on, reactions open, …).
  final bool active;
  /// Device off: red tint, the icon should be the slashed one.
  final bool off;
  final bool loading;
  /// Overrides the active colour (amber "pause", green "resume").
  final Color? color;
  /// Keyboard hint shown in the tooltip on wide screens ("M", "V", …).
  final String? shortcut;
  /// Device picker: a chevron on wide screens, a section in the "More" sheet on mobile.
  final List<LiveDeviceOption>? menu;
  final String? menuTitle;
  /// Count shown as a small bubble on the button's corner (unread chat, raised hands); 0 hides it.
  final int badge;
  /// What this action adds to the "More" button's badge while it sits in the sheet (phones): new things only —
  /// unread chat, hands raised since the queue was last opened, unseen lobby requests. Null = [badge].
  final int? attention;

  int get attentionCount => attention ?? badge;

  /// Mobile: always in the pill, never in the "More" sheet (the chat).
  final bool pinned;

  bool get enabled => onTap != null || (menu != null && menu!.isNotEmpty);
}

/// The count bubble on a button's corner.
class _CountBadge extends StatelessWidget {
  const _CountBadge(this.count);
  final int count;
  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('live.attention_badge'),
        constraints: const BoxConstraints(minWidth: AppIconSize.sm),
        height: AppIconSize.sm,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: LivePalette.warning, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Text(
          count > 99 ? '${appNumber(99)}+' : appNumber(count),
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          style: AppType.meta(context)
              .copyWith(fontSize: _kBarWord, height: 1.2, color: LivePalette.bg, fontWeight: FontWeight.w800),
        ),
      );
}

/// The phone pill's "More" badge: what waits among the actions inside the sheet. Pure (layout test).
int liveMoreBadge(List<LiveControlAction> overflow) => overflow.fold(0, (s, a) => s + a.attentionCount);

class LiveControlBar extends StatelessWidget {
  const LiveControlBar({
    super.key,
    required this.primary,
    this.secondary = const [],
    required this.end,
    this.groups,
    this.onInteraction,
    this.onLobby,
    this.waitingCount = 0,
    this.lobbyAttention,
  });

  /// Admission lobby (host only): non-null adds "Lobby" with [waitingCount] as its badge to the phone's "More" sheet; a
  /// wide screen has it on the top row (the amber pill, or ⋮).
  final VoidCallback? onLobby;
  final int waitingCount;

  /// Lobby requests the host has not seen yet (what the lobby adds to the "More" badge); null = [waitingCount].
  final int? lobbyAttention;

  LiveControlAction? get _lobbyAction => onLobby == null
      ? null
      : LiveControlAction(
          key: const ValueKey('live_room.lobby'),
          icon: waitingCount > 0 ? Icons.meeting_room_rounded : Icons.meeting_room_outlined,
          label: t('غرفة الانتظار', 'Lobby'),
          compactLabel: t('الانتظار', 'Lobby'),
          active: waitingCount > 0,
          color: waitingCount > 0 ? LivePalette.warning : null,
          badge: waitingCount,
          attention: lobbyAttention,
          shortcut: 'L',
          onTap: onLobby,
        );

  /// Mobile: shown in the pill while they fit (extra ones move into the "More" sheet).
  final List<LiveControlAction> primary;
  /// Mobile: always in the "More" sheet.
  final List<LiveControlAction> secondary;
  /// The red End button (always last).
  final LiveControlAction end;
  /// Wide: the segments. Defaults to one group of [primary] followed by one of [secondary].
  final List<List<LiveControlAction>>? groups;
  /// Called on any pointer-down inside the bar (used to restart the auto-hide timer).
  final VoidCallback? onInteraction;

  static const _textHigh = LivePalette.textHigh;
  static const _textLow = LivePalette.textSoft;
  static const _glassBdr = LivePalette.glassBorder;

  @override
  Widget build(BuildContext context) {
    final reading = Directionality.of(context);
    return Listener(
      onPointerDown: onInteraction == null ? null : (_) => onInteraction!(),
      behavior: HitTestBehavior.translucent,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth.isFinite ? box.maxWidth : MediaQuery.sizeOf(context).width;
          return w < kLiveControlsMobileBreakpoint ? _mobile(context, w, reading) : _wide(context, reading);
        }),
      ),
    );
  }

  BoxDecoration _shell(double radius) => BoxDecoration(
        color: LivePalette.surfaceHi.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: LivePalette.ink(.12), width: AppBorder.hairline),
      );

  // ── Mobile ────────────────────────────────────────────────────────────────
  Widget _mobile(BuildContext context, double width, TextDirection reading) {
    final inner = width - 2 * AppSpace.sm - 2 * _kPillPad - _kEndPhone;
    final columns = (inner / _kPillButton).floor().clamp(3, 8);
    final lobby = _lobbyAction;
    final needMore = secondary.isNotEmpty || lobby != null || primary.length > columns;
    final firstShown = primary.take(needMore ? columns - 1 : columns).toList();
    // Pinned actions that did not fit stay in the pill anyway (kept in their order); the buttons shrink to fit.
    final shown = [for (final a in primary) if (firstShown.contains(a) || a.pinned) a];
    final overflow = [...primary.where((a) => !shown.contains(a)), ?lobby, ...secondary];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
      child: Container(
        padding: const EdgeInsets.all(_kPillPad),
        decoration: _shell(AppRadius.hero),
        child: Directionality(
          textDirection: reading,
          child: Row(children: [
            for (final a in shown) Expanded(child: _MobileButton(action: a)),
            if (overflow.isNotEmpty)
              Expanded(
                child: _MobileButton(
                  action: LiveControlAction(
                    key: const ValueKey('live_room.more'),
                    icon: Icons.more_horiz_rounded,
                    label: 'more'.tr,
                    // What waits inside the sheet (unread chat, new hands, lobby requests): the "More" badge.
                    badge: liveMoreBadge(overflow),
                    onTap: () => _openMoreSheet(context, overflow),
                  ),
                ),
              ),
            SizedBox(width: _kEndPhone, child: _MobileButton(action: end, danger: true)),
          ]),
        ),
      ),
    );
  }

  void _openMoreSheet(BuildContext context, List<LiveControlAction> actions) {
    showAppSheet<void>(context, (ctx) => _MoreSheet(actions: actions));
  }

  // ── Wide ──────────────────────────────────────────────────────────────────
  Widget _wide(BuildContext context, TextDirection reading) {
    final segs = (groups ?? [primary, secondary]).where((g) => g.isNotEmpty).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.md),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (final g in segs)
              Container(
                margin: const EdgeInsets.only(right: AppSpace.sm),
                padding: const EdgeInsets.all(AppSpace.xxs),
                decoration: _shell(_kCapsule),
                child: Directionality(
                  textDirection: reading,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [for (final a in g) _WideButton(a)]),
                ),
              ),
            _WideEndButton(end),
          ]),
        ),
      ),
    );
  }
}

/// The design's own sizes: the capsules, a button's word, End; the phone's pill, its buttons and End.
const double _kCapsule = 22;
const double _kBarWord = 10;
const double _kEndWide = 54;
const double _kPillPad = 6;
const double _kPillButton = 44;
const double _kEndPhone = 78;

// ── Colour helpers ──────────────────────────────────────────────────────────
class _Look {
  _Look(LiveControlAction a, {bool danger = false})
      : fg = danger
            ? LivePalette.textHigh
            : !a.enabled && !a.loading
                ? LiveControlBar._textLow
                : a.off
                    ? Color.alphaBlend(LivePalette.ink(.4), LivePalette.danger)
                    : (a.active && a.color != null ? Color.alphaBlend(LivePalette.ink(.25), a.color!) : LiveControlBar._textHigh),
        fill = danger
            ? LivePalette.danger
            : !a.enabled && !a.loading
                ? Colors.transparent
                : a.off
                    ? LivePalette.danger.withValues(alpha: 0.18)
                    : a.color != null && a.active
                        ? a.color!.withValues(alpha: 0.22)
                        : a.active
                            ? LivePalette.ink(0.18)
                            : Colors.transparent;
  // State reads from the fill alone: no edge, no coloured glow under a button.
  final Color fg;
  final Color fill;
}

Widget _spinner(Color c, double size) => Center(
      child: SizedBox(
        width: size,
        height: size,
        child: CircularProgressIndicator(strokeWidth: 2, color: c),
      ),
    );

// ── Mobile button: an icon in the pill; End is a red button with its word ────
class _MobileButton extends StatelessWidget {
  const _MobileButton({required this.action, this.danger = false});
  final LiveControlAction action;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final a = action;
    final look = _Look(a, danger: danger);
    final VoidCallback? tap = a.loading
        ? null
        : a.onTap ??
            ((a.menu != null && a.menu!.isNotEmpty)
                ? () => showAppSheet<void>(context, (ctx) => _MoreSheet(actions: [a]))
                : null);
    return Semantics(
      button: true,
      enabled: tap != null,
      label: a.label,
      excludeSemantics: true,
      child: GestureDetector(
        key: a.key,
        behavior: HitTestBehavior.opaque,
        onTap: tap,
        child: AppPressScale(
          enabled: tap != null,
          scale: 0.94,
          child: SizedBox(
            height: AppTouch.min,
            child: Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
              AnimatedContainer(
                duration: AppMotion.of(context).base,
                curve: AppMotion.curve,
                margin: const EdgeInsets.symmetric(vertical: AppSpace.hair, horizontal: AppSpace.hair / 2),
                padding: danger ? const EdgeInsets.symmetric(horizontal: AppSpace.xxs) : null,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: look.fill,
                  borderRadius: BorderRadius.circular(AppRadius.nav),
                  boxShadow: danger ? [_endGlow()] : null,
                ),
                child: a.loading
                    ? _spinner(look.fg, AppIconSize.sm)
                    : danger
                        ? FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(a.icon, color: look.fg, size: AppIconSize.sm),
                              const SizedBox(width: AppSpace.xs),
                              Text(a.compactLabel ?? a.label,
                                  maxLines: 1,
                                  style: AppType.label(context).copyWith(color: look.fg, fontWeight: FontWeight.w700)),
                            ]),
                          )
                        : Icon(a.icon, color: look.fg, size: AppIconSize.lg),
              ),
              if (a.badge > 0) PositionedDirectional(top: -AppSpace.hair, end: AppSpace.xxs, child: _CountBadge(a.badge)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The one glow of the bar: under the red End.
BoxShadow _endGlow() => BoxShadow(
    color: LivePalette.danger.withValues(alpha: .4), blurRadius: AppSpace.lg, offset: const Offset(0, AppSpace.xs));

// ── Wide button: an icon over its word, hover, tooltip with hint; a device's list on a long press / right click ──
class _WideButton extends StatefulWidget {
  const _WideButton(this.action);
  final LiveControlAction action;
  @override
  State<_WideButton> createState() => _WideButtonState();
}

/// How long a hover waits before its tooltip.
const Duration _tipWait = Duration(milliseconds: 500);

class _WideButtonState extends State<_WideButton> {
  bool _hover = false;

  Future<void> _openMenu(BuildContext anchor) async {
    final a = widget.action;
    final menu = a.menu;
    if (menu == null || menu.isEmpty) return;
    final box = anchor.findRenderObject() as RenderBox;
    final overlay = Overlay.of(anchor).context.findRenderObject() as RenderBox;
    final topLeft = box.localToGlobal(Offset.zero, ancestor: overlay);
    final picked = await showMenu<VoidCallback>(
      context: anchor,
      color: LivePalette.surfaceHi,
      elevation: AppSpace.md,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.cardAll,
        side: const BorderSide(color: LiveControlBar._glassBdr),
      ),
      position: RelativeRect.fromLTRB(topLeft.dx, topLeft.dy - AppSpace.xs - AppTouch.min * (menu.length + 1), overlay.size.width - topLeft.dx - box.size.width, overlay.size.height - topLeft.dy + AppSpace.xs),
      items: [
        if (a.menuTitle != null)
          PopupMenuItem<VoidCallback>(
            enabled: false,
            height: AppSpace.xl + AppSpace.xxs,
            child: Text(a.menuTitle!, style: AppType.meta(anchor).copyWith(fontWeight: FontWeight.w600, color: LiveControlBar._textLow)),
          ),
        for (final d in menu)
          if (d.onTap == null)
            PopupMenuItem<VoidCallback>(
              enabled: false,
              height: AppSpace.xl + AppSpace.xxs,
              child: Text(d.label, style: AppType.meta(anchor).copyWith(fontWeight: FontWeight.w600, color: LiveControlBar._textLow)),
            )
          else
          PopupMenuItem<VoidCallback>(
            value: d.onTap,
            child: Row(children: [
              Icon(d.selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  size: AppIconSize.sm, color: d.selected ? LivePalette.accent : LiveControlBar._textLow),
              const SizedBox(width: AppSpace.sm),
              Flexible(
                child: Text(d.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.row(anchor).copyWith(
                        fontWeight: d.selected ? FontWeight.w600 : FontWeight.w400, color: LiveControlBar._textHigh)),
              ),
            ]),
          ),
      ],
    );
    picked?.call();
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.action;
    final look = _Look(a);
    final hasMenu = a.menu != null && a.menu!.isNotEmpty;
    final VoidCallback? tap = a.loading ? null : a.onTap ?? (hasMenu ? () => _openMenu(context) : null);
    final tip = a.shortcut == null ? a.label : '${a.label}  ·  ${a.shortcut}';
    final hoverFill = Color.alphaBlend(LivePalette.ink(0.08), look.fill);
    final VoidCallback? list = hasMenu && !a.loading ? () => _openMenu(context) : null;
    return Semantics(
      button: true,
      enabled: tap != null,
      label: a.label,
      excludeSemantics: true,
      child: Tooltip(
        message: tip,
        waitDuration: _tipWait,
        decoration: BoxDecoration(color: LivePalette.tooltipBg, borderRadius: AppRadius.chipAll),
        textStyle: AppType.meta(context).copyWith(color: LivePalette.textHigh, fontWeight: FontWeight.w600),
        child: MouseRegion(
          cursor: tap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            key: a.key,
            behavior: HitTestBehavior.opaque,
            onTap: tap,
            onLongPress: list,
            onSecondaryTap: list,
            child: AppPressScale(
              enabled: tap != null,
              scale: 0.94,
              child: Stack(clipBehavior: Clip.none, children: [
                AnimatedContainer(
                  duration: AppMotion.of(context).fast,
                  curve: AppMotion.curve,
                  constraints: const BoxConstraints(minWidth: AppTouch.min + AppSpace.xxs, minHeight: AppTouch.min),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
                  decoration: BoxDecoration(
                    color: _hover && tap != null ? hoverFill : look.fill,
                    borderRadius: BorderRadius.circular(AppRadius.nav),
                  ),
                  child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                    a.loading ? _spinner(look.fg, AppIconSize.md) : Icon(a.icon, color: look.fg, size: AppIconSize.md),
                    const SizedBox(height: AppSpace.hair),
                    Text(a.compactLabel ?? a.label,
                        maxLines: 1,
                        style: AppType.meta(context).copyWith(fontSize: _kBarWord, height: 1.2, color: look.fg, fontWeight: FontWeight.w700)),
                  ]),
                ),
                if (a.badge > 0) PositionedDirectional(top: 0, end: AppSpace.xxs, child: _CountBadge(a.badge)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Wide End button: red pill with icon + text ───────────────────────────────
class _WideEndButton extends StatefulWidget {
  const _WideEndButton(this.action);
  final LiveControlAction action;
  @override
  State<_WideEndButton> createState() => _WideEndButtonState();
}

class _WideEndButtonState extends State<_WideEndButton> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final a = widget.action;
    final tip = a.shortcut == null ? a.label : '${a.label}  ·  ${a.shortcut}';
    final red = LivePalette.danger;
    return Tooltip(
      message: tip,
      waitDuration: _tipWait,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: Semantics(
          button: true,
          label: a.label,
          excludeSemantics: true,
          child: GestureDetector(
            key: a.key,
            onTap: a.onTap,
            child: AppPressScale(
              enabled: a.onTap != null,
              child: AnimatedContainer(
                duration: AppMotion.of(context).fast,
                curve: AppMotion.curve,
                height: _kEndWide,
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.ml),
                decoration: BoxDecoration(
                  color: _hover ? Color.alphaBlend(LivePalette.shade(0.12), red) : red,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  boxShadow: [_endGlow()],
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.call_end_rounded, color: LivePalette.textHigh, size: AppIconSize.md),
                  const SizedBox(width: AppSpace.xs),
                  Text(a.label, maxLines: 1, style: AppType.label(context).copyWith(color: LivePalette.textHigh, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── "More" sheet (mobile) ───────────────────────────────────────────────────
class _MoreSheet extends StatelessWidget {
  const _MoreSheet({required this.actions});
  final List<LiveControlAction> actions;

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      AppSheetHeader('lr_more_controls'.tr),
      Flexible(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(AppSpace.sm, 0, AppSpace.sm, AppSpace.md),
          children: [
            for (final a in actions) ...[
              if (a.onTap != null || a.loading || a.menu == null) _SheetRow(a),
              if (a.menu != null && a.menu!.isNotEmpty) ...[
                // a device group: an editorial section title, more air above than below
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.sm, AppSpace.md, AppSpace.sm, AppSpace.xxs),
                  child: Text(a.menuTitle ?? a.label, style: AppType.section(context), maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                for (final d in a.menu!)
                  if (d.onTap == null)
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.sm, AppSpace.sm, AppSpace.sm, AppSpace.xxs),
                      child: Text(d.label, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w700)),
                    )
                  else
                  _SheetRow(
                    LiveControlAction(
                      icon: d.selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                      label: d.label,
                      active: d.selected,
                      onTap: d.onTap,
                    ),
                    dense: true,
                  ),
              ],
            ],
          ],
        ),
      ),
    ]);
  }
}

class _SheetRow extends StatelessWidget {
  const _SheetRow(this.action, {this.dense = false});
  final LiveControlAction action;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final a = action;
    final enabled = a.onTap != null && !a.loading;
    // text-safe ink for the state colour (an icon on the paper sheet), its faint tint behind the icon
    final tone = a.off ? c.danger : a.active ? (a.color ?? c.primary) : c.textMedium;
    final tint = a.off || a.active ? appInk(context, tone) : c.textMedium;
    final tile = dense ? AppSpace.xl : AppSpace.xl + AppSpace.xs;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xxs / 2),
      // paper rows: only the switched-on action carries a tone (the primary's tint), the rest stay quiet
      child: Material(
        color: a.active && !dense ? c.primaryTint : Colors.transparent,
        borderRadius: AppRadius.controlAll,
        child: InkWell(
          key: a.key == null ? null : ValueKey('${(a.key as ValueKey?)?.value ?? a.key}.sheet'),
          borderRadius: AppRadius.controlAll,
          onTap: enabled
              ? () {
                  Navigator.of(context).pop();
                  a.onTap!();
                }
              : null,
          child: Opacity(
            opacity: enabled || a.loading ? 1 : 0.45,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: dense ? AppSpace.xxs : AppSpace.xs),
                child: Row(children: [
                  Container(
                    width: tile,
                    height: tile,
                    decoration: BoxDecoration(
                      color: dense ? null : tone.withValues(alpha: 0.12),
                      borderRadius: AppRadius.controlAll,
                    ),
                    child: a.loading
                        ? _spinner(tint, AppIconSize.xs)
                        : Icon(a.icon, color: enabled ? tint : c.textLight, size: dense ? AppIconSize.sm : AppIconSize.md),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Text(a.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: a.active ? AppType.bodyStrong(context) : AppType.row(context)),
                  ),
                  if (a.badge > 0) ...[
                    const SizedBox(width: AppSpace.xs),
                    _CountBadge(a.badge),
                  ],
                  if (a.shortcut != null && !dense) ...[
                    const SizedBox(width: AppSpace.xs),
                    // a keycap: the hairline and the meta role, so it reads as a hint and not a button
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs / 2),
                      decoration: BoxDecoration(
                        border: Border.all(color: c.divider, width: AppBorder.hairline),
                        borderRadius: BorderRadius.circular(AppSpace.xs - 2),
                      ),
                      child: Text(a.shortcut!, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600)),
                    ),
                  ],
                  if (a.active && !dense) ...[
                    const SizedBox(width: AppSpace.xs),
                    Icon(Icons.check_circle_rounded, size: AppIconSize.sm, color: tint),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
