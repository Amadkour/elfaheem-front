// lib/design/app_overlays.dart
//
// The overlays of the dashboards: a dialog, a side drawer and the "unsaved changes" guard. Every one of them is
// paper (cardBg) with the sheet radius (24), an editorial title, the warm scrim (`appScrimColor`) and the modal
// shadow in the theme's warm tone (D-612); the dialog settles in with `AppPopIn`, the drawer slides in from the end
// edge on `AppEase.out` (280 ms in, 200 ms out) like the side sheet.
//
//   showAppDialog(context, title:, body:, actions: [...], icon:, danger:, closeButton:)   centred, max 520 wide
//   showAppDrawer(context, title:, builder: (ctx) => form, actions: [Save], icon:, footer:) slides in from the END edge (right in
//       LTR, left in RTL) from 700 px wide; phones get the same content in showAppSheet. Scrim, Esc, focus trapped.
//   appConfirmDiscard(context)                                              "Discard your changes?" -> true = discard
//   AppUnsavedGuard(dirty: _dirty, child: …)                                 asks before the page is left dirty
//
// Buttons in `actions` are plain widgets (FilledButton / TextButton …); close with `Navigator.pop(context, value)`
// from a Builder / the button's own context.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';

import 'app_kit.dart';
import 'app_motion_kit.dart';
import 'app_responsive.dart';

// ── Dialog ──────────────────────────────────────────────────────────────────

/// [closeButton]: the round close button of the head. Null = shown when the dialog can be dismissed and has no [actions],
/// so there is always a visible way out.
Future<T?> showAppDialog<T>(
  BuildContext context, {
  required String title,
  required Widget body,
  List<Widget> actions = const [],
  bool dismissible = true,
  IconData? icon,
  bool danger = false,
  bool? closeButton,
}) {
  final scoped = AppAreaScope.keeper(context);
  return showDialog<T>(
    context: context,
    barrierDismissible: dismissible,
    barrierColor: appScrimColor(context),
    builder: (ctx) => scoped(_AppDialog(
            title: title,
            body: body,
            actions: actions,
            icon: icon,
            danger: danger,
            close: closeButton ?? (dismissible && actions.isEmpty))),
  );
}

/// The dialog's panel: paper, radius 24, the modal shadow, an editorial headline beside an optional icon in a
/// tinted square, the body in the body role, the actions at the end. Max 520 wide; long bodies scroll inside.
class _AppDialog extends StatelessWidget {
  const _AppDialog({required this.title, required this.body, required this.actions, this.icon, this.danger = false, this.close = false, this.titleWidget});

  final String title;
  final Widget? titleWidget;
  final Widget body;
  final List<Widget> actions;
  final IconData? icon;
  final bool danger, close;

  /// The widest a dialog gets: a comfortable reading measure for a question and two buttons.
  static const double maxWidth = 520;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tint = danger ? c.danger : (c.isDark ? c.primaryLight : c.primary);
    final badge = danger ? c.dangerTint : c.primaryTint;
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
                label: title,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.lg),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                      if (icon != null) ...[
                        SizedBox(
                          width: AppTouch.min - AppSpace.xs,
                          height: AppTouch.min - AppSpace.xs,
                          child: DecoratedBox(
                            decoration: BoxDecoration(color: badge, borderRadius: AppRadius.controlAll),
                            child: Icon(icon, size: AppIconSize.lg, color: tint),
                          ),
                        ),
                        AppSpace.gapSm,
                      ],
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: titleWidget ?? Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.headline(context)),
                        ),
                      ),
                      if (close) ...[AppSpace.gapSm, const _CloseButton()],
                    ]),
                    AppSpace.gapSm,
                    Flexible(
                      child: SingleChildScrollView(
                        child: DefaultTextStyle.merge(style: AppType.body(context), child: body),
                      ),
                    ),
                    if (actions.isNotEmpty) ...[
                      AppSpace.gapLg,
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, alignment: WrapAlignment.end, children: actions),
                      ),
                    ],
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

/// A drop-in for Material's `AlertDialog` that draws the kit's dialog panel (for a dialog that is a widget returned from
/// a `builder`, a `PopScope` or a `StatefulWidget.build`). [title] is any widget, drawn in the headline role; [content]
/// scrolls inside the panel. It has no close button: a blocking dialog stays blocking.
class AppAlertDialog extends StatelessWidget {
  const AppAlertDialog({super.key, this.title, this.content, this.actions = const [], this.icon, this.danger = false});

  final Widget? title;
  final Widget? content;
  final List<Widget> actions;
  final IconData? icon;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final t = title;
    return _AppDialog(
      title: t is Text ? (t.data ?? '') : '',
      titleWidget: t == null ? const SizedBox.shrink() : DefaultTextStyle.merge(style: AppType.headline(context), child: t),
      body: content ?? const SizedBox.shrink(),
      actions: actions,
      icon: icon,
      danger: danger,
    );
  }
}

/// The round close button of a dialog's and a drawer's head.
class _CloseButton extends StatelessWidget {
  const _CloseButton();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return IconButton(
      key: const ValueKey('app.overlay.close'),
      tooltip: 'close'.tr,
      constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
      style: IconButton.styleFrom(backgroundColor: c.inputBg),
      onPressed: () => Navigator.of(context).maybePop(),
      icon: Icon(Icons.close_rounded, size: AppIconSize.md, color: c.textMedium),
    );
  }
}

// ── Drawer ──────────────────────────────────────────────────────────────────

/// The drawer's entrance: 280 ms on [AppEase.out]; the exit rests after its first 200 ms (a dialog route has one
/// duration both ways, so the reverse curve ends early).
const Duration _drawerIn = AppMotionSpec.drawer;
const Curve _drawerOut = Interval(1 - 200 / 450, 1, curve: AppEase.outReversed);

/// [icon]: a tinted well before the title. [footer]: the pinned foot at the panel's full width (`.k-df`, a button with
/// `expand: true`), in place of the end-aligned [actions].
Future<T?> showAppDrawer<T>(
  BuildContext context, {
  required String title,
  required Widget Function(BuildContext) builder,
  double width = 480,
  List<Widget>? actions,
  IconData? icon,
  Widget? footer,
}) {
  final foot = footer ??
      (actions == null || actions.isEmpty
          ? null
          : Align(
              alignment: AlignmentDirectional.centerEnd,
              heightFactor: 1,
              child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, alignment: WrapAlignment.end, children: actions)));
  if (MediaQuery.sizeOf(context).width < Breakpoints.mobile) {
    return showAppSheet<T>(
      context,
      (ctx) => AppSheetContent(title: title, icon: icon, footer: foot, children: [builder(ctx)]),
    );
  }
  final rtl = Directionality.of(context) == TextDirection.rtl;
  final label = MaterialLocalizations.of(context).modalBarrierDismissLabel;
  final motion = AppMotion.of(context);
  final scoped = AppAreaScope.keeper(context);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: label,
    barrierColor: appScrimColor(context),
    transitionDuration: motion.off ? Duration.zero : _drawerIn,
    pageBuilder: (ctx, _, _) => scoped(_DrawerPanel(title: title, width: width, icon: icon, footer: foot, builder: builder)),
    transitionBuilder: (ctx, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: AppMotionSpec.drawerCurve, reverseCurve: _drawerOut);
      return SlideTransition(
        position: Tween<Offset>(begin: Offset(rtl ? -1 : 1, 0), end: Offset.zero).animate(curved),
        child: child,
      );
    },
  );
}

/// The design's drawer (KIT_SPEC §5.8): flush to the end edge, full height, the sheet radius on its inner side, the
/// modal shadow; an editorial headline with the close button, the scrolling body, and the actions under a hairline
/// when there are any.
const BorderRadiusDirectional _drawerRadius = BorderRadiusDirectional.horizontal(start: Radius.circular(AppRadius.sheet));

class _DrawerPanel extends StatelessWidget {
  const _DrawerPanel({required this.title, required this.width, required this.builder, this.icon, this.footer});

  final String title;
  final double width;
  final IconData? icon;
  final Widget? footer;
  final Widget Function(BuildContext) builder;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final screen = MediaQuery.sizeOf(context).width;
    final w = width.clamp(0.0, screen - AppSpace.xxl).toDouble();
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).maybePop()},
      child: FocusScope(
        autofocus: true,
        child: FocusTraversalGroup(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Padding(
              padding: EdgeInsets.zero,
              child: SizedBox(
                width: w,
                height: double.infinity,
                child: DecoratedBox(
                  key: const ValueKey('app.drawer.panel'),
                  decoration: BoxDecoration(
                    color: c.cardBg,
                    borderRadius: _drawerRadius,
                    boxShadow: AppElevation.of(context, 4),
                  ),
                  child: Material(
                    color: c.cardBg,
                    surfaceTintColor: Colors.transparent,
                    clipBehavior: Clip.antiAlias,
                    shape: const RoundedRectangleBorder(borderRadius: _drawerRadius),
                    child: SafeArea(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.lg, AppSpace.md, AppSpace.sm, AppSpace.sm),
                          child: Row(children: [
                            if (icon != null) ...[
                              SizedBox.square(
                                dimension: AppTouch.min - AppSpace.xs,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(color: c.primaryTint, borderRadius: AppRadius.controlAll),
                                  child: Icon(icon, size: AppIconSize.lg, color: c.isDark ? c.primaryLight : c.primary),
                                ),
                              ),
                              AppSpace.gapSm,
                            ],
                            Expanded(
                              child: Semantics(
                                header: true,
                                child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.headline(context)),
                              ),
                            ),
                            AppSpace.gapSm,
                            const _CloseButton(),
                          ]),
                        ),
                        Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.divider),
                        Expanded(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(AppSpace.lg),
                            child: Builder(builder: builder),
                          ),
                        ),
                        if (footer != null) ...[
                          Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.divider),
                          Padding(
                            padding: const EdgeInsets.all(AppSpace.md),
                            child: footer,
                          ),
                        ],
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Unsaved changes ─────────────────────────────────────────────────────────

/// "Discard your changes?" - true = leave and discard, false = keep editing (or dismissed).
Future<bool> appConfirmDiscard(BuildContext context) async {
  final r = await showAppDialog<bool>(
    context,
    title: 'ds_unsaved_title'.tr,
    icon: Icons.edit_note_rounded,
    body: Text('ds_unsaved_body'.tr),
    actions: [
      Builder(builder: (ctx) => TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(minimumSize: const Size(AppTouch.min, AppTouch.min)),
            child: Text('ds_keep_editing'.tr),
          )),
      Builder(builder: (ctx) => TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
                minimumSize: const Size(AppTouch.min, AppTouch.min), foregroundColor: ctx.colors.danger),
            child: Text('ds_discard'.tr),
          )),
    ],
  );
  return r ?? false;
}

/// Wraps a form page: while [dirty], leaving it (back button, swipe, Esc) asks [appConfirmDiscard] first.
class AppUnsavedGuard extends StatelessWidget {
  const AppUnsavedGuard({super.key, required this.dirty, required this.child});

  final bool dirty;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !dirty,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          final leave = await appConfirmDiscard(context);
          if (leave && context.mounted) Navigator.of(context).pop();
        },
        child: child,
      );
}
