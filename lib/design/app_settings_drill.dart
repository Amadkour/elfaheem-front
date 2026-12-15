// lib/design/app_settings_drill.dart — the More page as a list of categories (D-2220).
//
//   AppSettingsCategoryList(groups:, onOpen:, lead:, exit:, sections:)
//       while `moreTilesOn` (D-2326, R2-E): ONE `AppMoreGrid` — the [lead] boxes under «الأكثر استخدامًا», a box per
//       category that still has a visible row (key `more.cat.<id>`) under «كل الأقسام» (titles only when both
//       parts are there), [exit] last as the danger row. [sections] instead splits the categories by
//       `AppSettingsGroup.section` into titled parts, each as boxes or as one card of rows. With `more.tiles` off: one card per
//       `AppSettingsGroup.section`, a row per group (icon box, title, subtitle, count pill, chevron), [lead] and
//       [exit] ignored (the caller draws its old cards). A group whose rows are all kill-switched (or whose own
//       switch is off) is not listed either way.
//   AppSettingsCategoryPage(group:)
//       the page a row opens: a header with back, ONE card with the group's rows exactly as they were.
//   openSettingsCategory(context, group)
//       pushes the page as `/more/<id>` inside the current tab's Navigator.
//   settingsRowVisible / settingsVisibleCount
//       the pure "does this row draw anything" check; a self-hiding custom row implements AppSettingsVisibility.
library;

import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../utils/widget/app_navigator.dart';
import '../utils/widget/base_page.dart';
import '../utils/widget/parent_component.dart';
import 'app_kit.dart';

/// A custom settings row that can say it draws nothing right now (a kill switch, a role that does not get it).
abstract class AppSettingsVisibility {
  bool get visibleNow;
}

/// Whether [w] draws something while [off] (the disabled feature ids) is in force. A row it cannot read is shown.
bool settingsRowVisible(Widget w, Set<String> off) {
  if (w is ParentComponent) {
    final id = w.featureKey;
    if (id != null && off.contains(id)) return false;
    return settingsRowVisible(w.child, off);
  }
  if (w is AppSettingsTile) return w.featureKey == null || !off.contains(w.featureKey);
  if (w is AppSettingsVisibility) return (w as AppSettingsVisibility).visibleNow;
  if (w is Padding && w.child != null) return settingsRowVisible(w.child!, off);
  if (w is KeyedSubtree) return settingsRowVisible(w.child, off);
  return true;
}

/// How many rows of [g] draw something; 0 when the group's own switch is off.
int settingsVisibleCount(AppSettingsGroup g, Set<String> off) {
  if (g.featureKey != null && off.contains(g.featureKey)) return 0;
  return g.children.where((w) => settingsRowVisible(w, off)).length;
}

/// How one `AppSettingsGroup.section` of categories is drawn in the More grid (R2-E).
class AppMoreCategorySection {
  const AppMoreCategorySection({required this.title, this.rows = false, this.countLabel});

  final String title;

  /// True: one card of rows; false: boxes.
  final bool rows;

  /// The pill's words for a category's count ("3 waiting"); null = the bare count.
  final String Function(int n)? countLabel;
}

/// The category rows, in one card per section.
class AppSettingsCategoryList extends StatelessWidget {
  const AppSettingsCategoryList({
    super.key,
    required this.groups,
    required this.onOpen,
    this.lead = const [],
    this.exit,
    this.sections,
    this.leadOnHero = false,
  });

  final List<AppSettingsGroup> groups;
  final void Function(AppSettingsGroup) onOpen;

  /// Boxes before the categories (the role's shortcuts), drawn only while `moreTilesOn`.
  final List<AppMoreBox> lead;

  /// The last box (Sign out), drawn only while `moreTilesOn`.
  final AppMoreBox? exit;

  /// While `moreTilesOn`: the categories split by `AppSettingsGroup.section` into these titled parts (a section
  /// missing here joins the last part). Null = one part «كل الأقسام».
  final Map<int, AppMoreCategorySection>? sections;

  /// The list rides over a hero (the teacher's account page): the lead's title is drawn in the on-hero ink.
  final bool leadOnHero;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: AppConfig.disableListVersion,
        builder: (context, _, _) {
          final off = AppConfig.disableList.toSet();
          final shown = [for (final g in groups) if (settingsVisibleCount(g, off) > 0) g];
          if (moreTilesOn) {
            AppMoreBox box(int i, AppSettingsGroup g) => AppMoreBox.category(g, index: i, onOpen: () => onOpen(g));
            final split = this.sections;
            final leadPart = AppMoreSection(
              key: const ValueKey('more.section.lead'),
              title: 'r2_more_most_used'.tr,
              titleOnHero: leadOnHero,
              boxes: lead,
            );
            if (split == null || split.isEmpty) {
              final titled = lead.isNotEmpty;
              return AppMoreGrid(sections: [
                if (lead.isNotEmpty) leadPart,
                AppMoreSection(
                  key: const ValueKey('more.section.all'),
                  title: titled ? 'r2_more_all_sections'.tr : null,
                  boxes: [for (final (i, g) in shown.indexed) box(i, g)],
                ),
              ], exit: exit);
            }
            final order = split.keys.toList()..sort();
            int part(AppSettingsGroup g) => split.containsKey(g.section) ? g.section : order.last;
            return AppMoreGrid(sections: [
              if (lead.isNotEmpty) leadPart,
              for (final k in order)
                AppMoreSection(
                  key: ValueKey('more.section.$k'),
                  title: split[k]!.title,
                  rows: split[k]!.rows,
                  countLabel: split[k]!.countLabel,
                  boxes: [for (final (i, g) in shown.indexed) if (part(g) == k) box(i, g)],
                ),
            ], exit: exit);
          }
          final sections = <int, List<AppSettingsGroup>>{};
          for (final g in shown) {
            (sections[g.section] ??= []).add(g);
          }
          final keys = sections.keys.toList()..sort();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, k) in keys.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpace.md),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
                child: Column(children: [
                  for (final (j, g) in sections[k]!.indexed)
                    _row(g, first: j == 0),
                ]),
              ),
            ],
          ]);
        },
      );

  Widget _row(AppSettingsGroup g, {required bool first}) {
    final tile = AppSettingsTile(
      key: ValueKey('more.cat.${g.id}'),
      icon: g.icon ?? Icons.circle_outlined,
      color: g.accent,
      label: g.title,
      subtitle: g.subtitle,
      badge: g.badge,
      onTap: () => onOpen(g),
    );
    return first ? tile : AppSettingsRule(child: tile);
  }
}

/// What a category row opens: its rows, as they are, on one card under a header with back.
class AppSettingsCategoryPage extends StatelessWidget {
  const AppSettingsCategoryPage({super.key, required this.group, this.helpPageId});

  final AppSettingsGroup group;
  final String? helpPageId;

  @override
  Widget build(BuildContext context) => BasePage(
        width: AppWidth.reading,
        appBar: AppHeader(title: group.title, subtitle: group.subtitle, showBack: true),
        child: ValueListenableBuilder<int>(
          valueListenable: AppConfig.disableListVersion,
          builder: (context, _, _) {
            final off = AppConfig.disableList.toSet();
            if (settingsVisibleCount(group, off) == 0) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (context.mounted) Navigator.of(context).maybePop();
              });
            }
            final kids = group.childrenBuilder?.call(context) ?? group.children;
            final rows = [
              for (final (i, w) in kids.indexed) i == 0 ? w : AppSettingsRule(child: w),
            ];
            final accent = group.accent;
            final body = AppCard(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
              child: Column(children: rows),
            );
            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                  AppSpace.gutter(MediaQuery.sizeOf(context).width), AppSpace.md,
                  AppSpace.gutter(MediaQuery.sizeOf(context).width), AppSpace.xl),
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: AppWidth.reading.max),
                  child: accent == null ? body : AppSettingsAccent(color: accent, child: body),
                ),
              ),
            );
          },
        ),
      );
}

/// Opens [g]'s page in the tab's Navigator, named `/more/<id>` for the address bar. [wrap] puts the page inside the
/// caller's area (the student's petrol scope), which a pushed route would otherwise lose.
Future<void> openSettingsCategory(BuildContext context, AppSettingsGroup g, {Widget Function(Widget page)? wrap}) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        settings: RouteSettings(name: '/more/${g.id}'),
        builder: (_) => wrap == null ? AppSettingsCategoryPage(group: g) : wrap(AppSettingsCategoryPage(group: g)),
      ),
    );

/// Wraps a More page: when `AppNavigator.requestedMoreCategory` names one of [groups] (a `/more/<id>` link, a
/// notification), that category opens on top. An id that is not listed (hidden, unknown) is dropped, so the page
/// stays on its list.
class AppMoreCategoryHost extends StatefulWidget {
  const AppMoreCategoryHost({super.key, required this.groups, required this.child, this.wrap});

  final List<AppSettingsGroup> Function() groups;
  final Widget child;
  final Widget Function(Widget page)? wrap;

  @override
  State<AppMoreCategoryHost> createState() => _AppMoreCategoryHostState();
}

class _AppMoreCategoryHostState extends State<AppMoreCategoryHost> {
  @override
  void initState() {
    super.initState();
    AppNavigator.requestedMoreCategory.addListener(_check);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    AppNavigator.requestedMoreCategory.removeListener(_check);
    super.dispose();
  }

  void _check() {
    final id = AppNavigator.requestedMoreCategory.value;
    if (id == null || !mounted) return;
    // only the page on top answers (a stale More under another page must not steal the request)
    if (ModalRoute.of(context)?.isCurrent == false) return;
    AppNavigator.requestedMoreCategory.value = null;
    final off = AppConfig.disableList.toSet();
    for (final g in widget.groups()) {
      if (g.id == id && settingsVisibleCount(g, off) > 0) {
        openSettingsCategory(context, g, wrap: widget.wrap);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
