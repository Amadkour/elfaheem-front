import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_blocks.dart';
import 'package:flutter_education_app/design/app_canvas.dart';
import 'package:flutter_education_app/design/app_page_bleed.dart';
import 'package:flutter_education_app/design/app_reload.dart';
import 'package:flutter_education_app/design/app_tokens.dart';

import '../helpers.dart';
import 'app_bar.dart';

class BasePage extends StatelessWidget {
  const BasePage({
    super.key,
    required this.child,
    this.background,
    this.floatingActionButton,
    this.bottomNavigationBar,
    this.appBar,
    this.useWebCard = false,
    this.maxWith,
    this.width,
    this.enableFooterWidget = true,
    this.extendBody = false,
    this.reloadLoading,
  });

  /// The page's own first-load look, shown while its refresh runs (D-2862, app_reload.dart); null = the kit's list
  /// skeleton at the page's width.
  final Widget? reloadLoading;

  /// The body runs under the [bottomNavigationBar] (Scaffold.extendBody): the phone shell's floating bar overlays the
  /// page, which reads the bar's room as its MediaQuery bottom padding, so the bar can hide without the page resizing.
  final bool extendBody;

  /// The card's max width in pixels — older pages; new code names a [width] role instead.
  final double? maxWith;

  /// The page-width role of a [useWebCard] page (D-304): form · reading · content · wide · full. It wins over
  /// [maxWith]; with neither, the card is [AppWidth.content].
  final AppWidth? width;
  final Widget child;
  final Color? background;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;
  final PreferredSizeWidget? appBar;
  final bool useWebCard;

  /// No effect any more, kept so existing callers compile: the background-upload footer is drawn ONCE for the whole
  /// app by [UploadQueueHost] in the MaterialApp.builder stack (D-949), not by every BasePage (nested pages and
  /// shells stacked one copy each).
  final bool enableFooterWidget;

  /// Several BasePages can be alive in the same route at once (admin shell,
  /// tabs, stacked pages), and every FloatingActionButton is a Hero. Duplicate
  /// hero tags throw "multiple heroes share the same tag", so FABs are excluded
  /// from hero transitions here instead of relying on unique tags per page.
  ///
  /// Under the phone shell's floating bar (extendBody) the Scaffold puts the button at the screen's bottom edge, behind
  /// the bar (it reads viewPadding, the bar's room is in padding only): the room is added here (QA29 D9).
  Widget? _buildFab(BuildContext context) {
    final fab = floatingActionButton;
    if (fab == null) return null;
    final room = PageUnderFloatingBar.of(context) ? MediaQuery.paddingOf(context).bottom : 0.0;
    return HeroMode(enabled: false, child: room > 0 ? Padding(padding: EdgeInsets.only(bottom: room), child: fab) : fab);
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild whenever the disable list changes (silent FCM push / theme fetch).
    // The reload scope (D-2862) holds the header AND the body: a refresh in the header shows the body's loading look.
    return AppReloadScope(
      child: ValueListenableBuilder<int>(
        valueListenable: AppConfig.disableListVersion,
        // the canvas (D-949): the sidebar-tinted colour and its faint lattice behind a transparent Scaffold
        builder: (context, _, _) => AppCanvas.page(context, explicit: background, child: _buildPage(context)),
      ),
    );
  }

  Widget _buildPage(BuildContext context) {
    Color bg=background ??Colors.transparent;
    if (key case ValueKey(
    value: final v,
    ) when AppConfig.disableList.contains(v)) {
      // "Coming soon" (D-622): a vector mark on a peach block, the title in the editorial face — no emoji, no gold
      return Scaffold(
        appBar: ScreenAppBar(title: (key as ValueKey).value.toString().tr),
        backgroundColor: bg,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.lg),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: AppWidth.form.max),
              child: AppBlock(
                tone: AppBlockTone.peach,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.rocket_launch_rounded, size: AppIconSize.hero),
                    const SizedBox(height: AppSpace.md),
                    Text(
                      'coming_soon'.tr,
                      textAlign: TextAlign.center,
                      style: AppType.headline(context).copyWith(color: AppBlock.colorsOf(context).ink),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    // A card page's header lies across the whole page, on top, like every other page's header (D-575): inside the card it
    // was a second floating box on the page.
    final headerOutside = useWebCard && appBar != null && context.width >= AppWidth.phoneMax;
    final webCard = useWebCard && context.width >= AppWidth.phoneMax;
    // D-949: the canvas (painted by AppCanvas.page above) is a light tint of the sidebar's colour under a faint
    // lattice; depth comes from the paper cards and the blocks on it.
    Widget w = Scaffold(
      appBar: headerOutside ? null : appBar,
      backgroundColor:bg,
      floatingActionButton: _buildFab(context), // was: floatingActionButton
      bottomNavigationBar: bottomNavigationBar,
      extendBody: extendBody,
      body: Directionality(
        textDirection: Helpers.pageDirection,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(context.colors.radiusXL),
          ),
          child: AppReloadBody(loading: reloadLoading, child: child),
        ),
      ),
    );

    if (webCard) {
      return Directionality(
        textDirection: Helpers.pageDirection,
        child: Scaffold(
          backgroundColor: bg,
          appBar: headerOutside ? appBar : null,
          // The card is measured against the room the page really has (a shell's sidebar or rail already took its
          // share), not the window: the role's width, less a gutter each side once the room is narrower (D-304).
          // The margins are the canvas (D-949): the paper cards and blocks on it carry the depth.
          body: LayoutBuilder(builder: (context, box) {
            final cardWidth = width != null
                ? width!.inside(box.maxWidth)
                : AppWidth.content.inside(box.maxWidth, max: maxWith);
            // The body runs the whole height: a margin here stopped the scrolling content 12 px short of the window's
            // edge, cut off by an invisible line (D-560).
            // A carved green head in the card runs edge to edge: the room paints the field beside it (D-1900 v8).
            return AppPageBleedRoom(
              cardWidth: cardWidth,
              child: Align(
                alignment: AlignmentDirectional.topCenter,
                child: SizedBox(width: cardWidth, height: double.infinity, child: w),
              ),
            );
          }),
        ),
      );
    }

    // under the phone shell's floating bar the page runs to the bottom edge: the bar's room stays in MediaQuery for the
    // page's scrollables to pad their ends with, instead of a safe area that would stop the page above the bar
    return SafeArea(bottom: !PageUnderFloatingBar.of(context), child: w);
  }
}
/// Marks pages drawn under the phone shell's floating bar (MobileShell): the bar overlays them and slides away with
/// the scroll, so a [BasePage] here keeps no bottom safe area. The bar's room is the MediaQuery bottom padding, which
/// the page's scrollables add to their ends so the last item scrolls clear of the shown bar.
class PageUnderFloatingBar extends InheritedWidget {
  const PageUnderFloatingBar({super.key, required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PageUnderFloatingBar>() != null;

  @override
  bool updateShouldNotify(PageUnderFloatingBar oldWidget) => false;
}
