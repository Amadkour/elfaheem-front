// lib/features/home/student/stu_learn_switch.dart — the "play and learn" pages' hero switch (Stu2Games, Stu2Quran,
// Stu2Nahw, Stu2Store): Games · Quran · Nahw · Store as one pill track on the hero, the open page raised in the card
// colour. A tap asks the dashboard for that tab (AppNavigator.requestedTab), so each page keeps its own route, kill
// switch (`student_tab_<id>`) and loading; a switched-off tab is not drawn, and with fewer than two the switch hides.
//
//   StuLearnSwitch  the pill track (plain values: [current], [available] for tests)
//   StuLearnHero    an AppHero with the switch on top of it, on the same hero surface and carved edge
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/main.dart' show navigatorKey;
import 'package:flutter_education_app/utils/widget/app_navigator.dart';

/// The four pages of the switch, in the design's order.
const List<String> kStuLearnTabs = ['games', 'quran', 'nahw', 'store'];

/// The tabs the dashboard draws (the same `student_tab_<id>` switches it reads).
List<String> stuLearnAvailable() => [
      for (final id in kStuLearnTabs)
        if (!AppConfig.disableList.contains('student_tab_$id')) id,
    ];

IconData _icon(String id) => switch (id) {
      'games' => Icons.sports_esports_outlined,
      'quran' => Icons.menu_book_outlined,
      'nahw' => Icons.notes_rounded,
      _ => Icons.shopping_bag_outlined,
    };

String _label(String id) => 'stu_learn_$id'.tr;

/// Opens another tab of the student dashboard (back to the root first, like the home's shortcuts).
void stuOpenLearnTab(String id) {
  navigatorKey.currentState?.popUntil((r) => r.isFirst);
  AppNavigator.requestedTab.value = null;
  AppNavigator.requestedTab.value = id;
}

class StuLearnSwitch extends StatelessWidget {
  const StuLearnSwitch({super.key, required this.current, this.available, this.onOpen});

  /// The open page: `games` / `quran` / `nahw` / `store`.
  final String current;

  /// Default: [stuLearnAvailable].
  final List<String>? available;

  /// Default: [stuOpenLearnTab].
  final ValueChanged<String>? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tabs = available ?? stuLearnAvailable();
    if (tabs.length < 2) return const SizedBox.shrink();
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final shape = BorderRadius.circular(AppRadius.pill);
    Widget tab(String id) {
      final on = id == current;
      final ink = on ? appInk(context, c.primary) : c.onHero;
      final label = Text(_label(id),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w700));
      return Semantics(
        key: ValueKey('stu.learn.$id'),
        button: true,
        selected: on,
        label: _label(id),
        excludeSemantics: true,
        child: AnimatedContainer(
          duration: AppMotion.of(context).base,
          curve: AppMotion.curve,
          decoration: BoxDecoration(
            color: on ? c.cardBg : Colors.transparent,
            borderRadius: shape,
            boxShadow: on ? AppElevation.of(context, 1) : null,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: shape,
              onTap: on ? null : () => (onOpen ?? stuOpenLearnTab)(id),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppTouch.min),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
                  child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (wide) ...[
                      Icon(_icon(id), size: AppIconSize.sm, color: ink),
                      const SizedBox(width: AppSpace.xs),
                    ],
                    Flexible(child: label),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final track = Container(
      padding: const EdgeInsets.all(AppSpace.xxs),
      decoration: BoxDecoration(
        color: c.heroGlass,
        borderRadius: shape,
        border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
      ),
      child: Row(mainAxisSize: wide ? MainAxisSize.min : MainAxisSize.max, children: [
        for (final id in tabs) wide ? tab(id) : Expanded(child: tab(id)),
      ]),
    );
    return Align(alignment: AlignmentDirectional.centerStart, child: track);
  }
}

/// [hero] (drawn without its own surface) under the switch, on one hero surface with the carved edge.
class StuLearnHero extends StatelessWidget {
  const StuLearnHero({super.key, required this.current, required this.hero, this.available, this.onOpen});

  final String current;

  /// Built with `surface: false` (the switch and the hero share this surface).
  final AppHero hero;
  final List<String>? available;
  final ValueChanged<String>? onOpen;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final side = wide ? AppSpace.lg : AppSpace.md;
    return AppCarvedHead(
      child: AppHeroSurface(
        child: Padding(
          padding: EdgeInsets.only(bottom: AppCarvedHead.roomOf(context)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                side,
                wide ? AppHeroMetrics.padTopWide : AppHeroMetrics.padTopPhone,
                side,
                0,
              ),
              child: StuLearnSwitch(current: current, available: available, onOpen: onOpen),
            ),
            hero,
          ]),
        ),
      ),
    );
  }
}

/// A student tab's phone bar tools (the v7 shell's ShellPhoneTools: messages, the bell, the menu holding help and the
/// rest); nothing on a wide window (the shell's top bar has them) or for a guest.
class StuPhoneTools extends StatelessWidget {
  const StuPhoneTools({super.key, this.helpPageId, this.onRefresh});

  final String? helpPageId;

  /// The page's reload, drawn first in the phone bar (D-2862).
  final Future<void> Function()? onRefresh;

  /// True on a phone: the page passes its help to these tools instead of its own bar.
  static bool on(BuildContext context) => MediaQuery.sizeOf(context).width < Breakpoints.mobile && !GuestState.active;

  @override
  Widget build(BuildContext context) => on(context) ? ShellPhoneTools(helpPageId: helpPageId, onRefresh: onRefresh) : const SizedBox.shrink();
}
