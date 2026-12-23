// lib/design/app_more_grid.dart — the More page as titled sections of equal boxes (D-2326, D-2327, R2-E).
//
//   AppMoreGrid(boxes: [...], sections: [AppMoreSection(title:, boxes:, rows:, countLabel:)], exit: AppMoreBox(...))
//       [boxes] is one untitled section ahead of [sections]. Each section is its title over equal boxes in rows
//       (1 column below 280 logical px, 2 below 600, 3 below 900, else 4; the width is divided by the text scale
//       first, so large text gets fewer, wider boxes), or with `rows: true` ONE card of rows. A box whose feature key
//       is switched off leaves no hole; a section with nothing visible draws nothing, its title included. [exit]
//       (Sign out) is a full-width 56 dp danger row under everything: the only element of the page in another
//       colour. Nothing visible draws nothing.
//   AppMoreBox(id:, icon:, title:, meta:, badge:, badgeTab:, badgeText:, featureKeys:, filled:, danger:, onTap:)
//       one box: a paper card with ONE petrol icon well (primary at 10 % over the card), an orange count pill
//       (`accent2`) at the top end, a two-line title and a two-line meta. Every box has the same decoration:
//       `filled` (the role's top shortcuts) is drawn as paper too; the shortcuts get a section title instead of a
//       fill. `danger` = the Sign out row.
//   AppMoreBox.category(group, onOpen:)
//       a settings category as a box. `accentFor` stays for callers that colour something else by category id.
//   moreTilesOn
//       false while the kill switch `more.tiles` is off: the callers draw today's rows instead.
library;

import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../config/theme/theme_config_provider.dart';
import '../core/app_digits.dart';
import 'app_kit.dart';
import 'app_motion_kit.dart' show AppPressScale, AppReveal;
import 'app_contrast.dart' show ensureContrast;
import 'kit_line_icons.dart' show kitIcon;
import 'app_settings_drill.dart' show settingsRowVisible;
import 'listenable_selector.dart';

const kMoreTilesFeatureKey = 'more.tiles';

/// The More page draws boxes (the kill switch `more.tiles` is on).
bool get moreTilesOn => !AppConfig.disableList.contains(kMoreTilesFeatureKey);

/// One box of the More grid (plain values; [AppMoreGrid] draws it).
class AppMoreBox {
  const AppMoreBox({
    required this.id,
    required this.icon,
    required this.title,
    required this.onTap,
    this.meta,
    this.accent,
    this.badge = 0,
    this.badgeTab,
    this.badgeText,
    this.featureKeys = const [],
    this.filled = false,
    this.danger = false,
    this.key,
  });

  final String id;
  final IconData icon;
  final String title;
  final String? meta;
  final VoidCallback onTap;

  /// Kept for callers; the box itself draws one petrol well whatever the accent (R2-E).
  final AppAccent? accent;

  /// A fixed count (0 = none); [badgeTab]'s live count wins while it is above zero.
  final int badge;

  /// An `AttentionTabs` key whose live count is the badge.
  final String? badgeTab;

  /// A word in the pill instead of a count ("New").
  final String? badgeText;

  /// Hidden while ANY of these is in the disable list.
  final List<String> featureKeys;

  /// The role's top shortcuts. Drawn as paper like every other box (R2-E); the caller titles their section.
  final bool filled;

  /// Sign out: the full-width danger row.
  final bool danger;

  /// The drawn box's key; null = `more.cat.<id>` for a category box, `more.box.<id>` otherwise. Lets a caller keep
  /// an old key its tests find (`profile.logout`).
  final Key? key;

  /// A box for a settings category: its icon, title, subtitle and count; a tap calls [onOpen]. [index] is its place
  /// among the categories.
  static AppMoreBox category(AppSettingsGroup g, {required VoidCallback onOpen, int index = 0}) => AppMoreBox(
        id: g.id ?? 'cat$index',
        key: ValueKey('more.cat.${g.id}'),
        icon: g.icon ?? Icons.circle_outlined,
        title: g.title,
        meta: g.subtitle,
        badge: g.badge,
        accent: accentFor(g.id, index),
        featureKeys: [?g.featureKey],
        onTap: onOpen,
      );

  static const Map<String, AppAccent> _byId = {
    'work': AppAccent.sky,
    'talk': AppAccent.sun,
    'money': AppAccent.mint,
    'prefs': AppAccent.lime,
    'security': AppAccent.mint,
    'help': AppAccent.sky,
  };

  static const List<AppAccent> _cycle = [AppAccent.sky, AppAccent.mint, AppAccent.sun, AppAccent.lime];

  /// The colour of the box [id] at [index] (D-2327): a known category id has its own colour in every role, anything
  /// else cycles sky · mint · sun · lime. Never grape or pink.
  static AppAccent accentFor(String? id, int index) => _byId[id] ?? _cycle[index.abs() % _cycle.length];
}

/// One titled part of the More grid.
class AppMoreSection {
  const AppMoreSection({
    this.title,
    this.boxes = const [],
    this.children = const [],
    this.rows = false,
    this.countLabel,
    this.titleOnHero = false,
    this.tone,
    this.key,
  });

  /// A section of settings tiles drawn as boxes (D-2863): each child is an `AppSettingsTile` (or a widget that builds
  /// one) and wears the box layout through [AppSettingsBoxScope]; the columns are the boxes' columns.
  const AppMoreSection.tiles({String? title, required List<Widget> children, int? tone, Key? key})
      : this(title: title, children: children, tone: tone, key: key);

  /// The tones of the groups, in order (D-2863): petrol first, then calm kit accents: never grape or pink.
  static const List<AppAccent?> tones = [null, AppAccent.sun, AppAccent.mint, AppAccent.sky, AppAccent.lime];

  /// The group's place in [tones]; null = the section's order on the page.
  final int? tone;

  /// Tiles instead of [boxes] (see [AppMoreSection.tiles]).
  final List<Widget> children;

  /// The section's heading; null = none.
  final String? title;
  final List<AppMoreBox> boxes;

  /// True: one card of rows (icon, title, meta, count, chevron) instead of boxes.
  final bool rows;

  /// The pill's words for a count above zero ("3 waiting"); null = the bare count.
  final String Function(int n)? countLabel;

  /// The title sits on a hero the grid rides over (the teacher's account page): drawn in the on-hero ink.
  final bool titleOnHero;

  /// The section's key (on its column); null = none.
  final Key? key;
}

/// The More page's sections of boxes, [exit] last (see the file header).
class AppMoreGrid extends StatelessWidget {
  const AppMoreGrid({super.key, this.boxes = const [], this.sections = const [], this.exit});

  final List<AppMoreBox> boxes;
  final List<AppMoreSection> sections;
  final AppMoreBox? exit;

  static const double _oneBelow = 280;
  static const double _twoBelow = 600;
  static const double _threeBelow = 900;

  /// The columns for [width] logical pixels at text scale 1.
  static int columnsFor(double width) =>
      width < _oneBelow ? 1 : (width < _twoBelow ? 2 : (width < _threeBelow ? 3 : 4));

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: AppConfig.disableListVersion,
        builder: (context, _, _) {
          final off = AppConfig.disableList.toSet();
          bool shown(AppMoreBox b) => !b.featureKeys.any(off.contains);
          final parts = [
            for (final s in [if (boxes.isNotEmpty) AppMoreSection(boxes: boxes), ...sections])
              (s, [for (final b in s.boxes) if (shown(b)) b], [for (final w in s.children) if (settingsRowVisible(w, off)) w]),
          ].where((p) => p.$2.isNotEmpty || p.$3.isNotEmpty).toList();
          final ex = exit != null && shown(exit!) ? exit : null;
          if (parts.isEmpty && ex == null) return const SizedBox.shrink();
          return LayoutBuilder(builder: (context, box) {
            final scale = MediaQuery.textScalerOf(context).scale(1);
            final cols = columnsFor(box.maxWidth / (scale <= 0 ? 1 : scale));
            final out = <Widget>[];
            var index = 0;
            for (final (slot, (s, visible, tiles)) in parts.indexed) {
              if (out.isNotEmpty) out.add(const SizedBox(height: AppSpace.sm));
              final title = s.title;
              final tone = _toneOf(context, s.tone ?? slot);
              final Widget body;
              if (tiles.isNotEmpty) {
                body = _grid([
                  for (final (i, w) in tiles.indexed)
                    AppReveal(index: index + i, group: 'more', child: AppSettingsBoxScope(color: tone, child: w)),
                ], cols);
              } else if (s.rows) {
                body = _rows(visible, s.countLabel, tone);
              } else {
                body = _grid([
                  for (final (i, b) in visible.indexed)
                    AppReveal(
                      index: index + i,
                      group: 'more',
                      child: _MoreBoxView(box: b, tone: tone, countLabel: s.countLabel),
                    ),
                ], cols);
              }
              index += tiles.isNotEmpty ? tiles.length : visible.length;
              out.add(Column(
                key: s.key,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (title != null && title.isNotEmpty)
                    s.titleOnHero ? _HeroTitle(title) : _ToneTitle(title: title, tone: tone),
                  body,
                ],
              ));
            }
            if (ex != null) {
              if (out.isNotEmpty) out.add(const SizedBox(height: AppSpace.lg));
              out.add(AppReveal(index: index, group: 'more', child: _MoreBoxView(box: ex)));
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: out);
          });
        },
      );

  /// The colour of the group at [slot] of [AppMoreSection.tones] (petrol first), resolved for the brightness.
  static Color _toneOf(BuildContext context, int slot) {
    final a = AppMoreSection.tones[slot % AppMoreSection.tones.length];
    return a == null ? context.colors.primary : context.colors.kit.accent(a).color;
  }

  Widget _grid(List<Widget> all, int cols) {
    final rows = <Widget>[];
    for (var start = 0; start < all.length; start += cols) {
      final cells = <Widget>[];
      for (var i = start; i < start + cols; i++) {
        if (i > start) cells.add(const SizedBox(width: AppSpace.sm));
        cells.add(Expanded(child: i < all.length ? all[i] : const SizedBox.shrink()));
      }
      if (rows.isNotEmpty) rows.add(const SizedBox(height: AppSpace.sm));
      rows.add(IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: cells),
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: rows);
  }

  Widget _rows(List<AppMoreBox> all, String Function(int)? countLabel, Color tone) => AppCard(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final (i, b) in all.indexed)
            i == 0
                ? _MoreRowView(box: b, tone: tone, countLabel: countLabel)
                : AppSettingsRule(child: _MoreRowView(box: b, tone: tone, countLabel: countLabel)),
        ]),
      );
}

/// [box]'s live count (its attention tab while above zero, else its fixed badge) handed to [builder].
Widget _withCount(AppMoreBox box, Widget Function(int count) builder) {
  final tab = box.badgeTab;
  if (tab == null) return builder(box.badge);
  final svc = AttentionService.instance;
  return ListenableSelector<int>(
    listenable: svc,
    select: () => svc.count(tab),
    builder: (context, n) => builder(n > 0 ? n : box.badge),
  );
}

/// A section title over the hero's foot: the section role in the on-hero ink, one line.
class _HeroTitle extends StatelessWidget {
  const _HeroTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.xxs, AppSpace.xs, AppSpace.xxs, AppSpace.xs),
        child: Text(title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.section(context).copyWith(color: context.colors.onHero)),
      );
}

/// A group's title with a small dot of the group's tone before it.
class _ToneTitle extends StatelessWidget {
  const _ToneTitle({required this.title, required this.tone});

  final String title;
  final Color tone;

  @override
  Widget build(BuildContext context) => Row(children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: AppSpace.xxs),
          child: ExcludeSemantics(
            child: Container(
              width: AppSpace.xs,
              height: AppSpace.xs,
              decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
            ),
          ),
        ),
        Expanded(child: AppSectionTitle(title)),
      ]);
}

/// The icon well of the More page: the group's [tone] at 10 % (dark mode 18 %) over the card, the glyph in the tone
/// darkened (or lifted) until it reads.
Widget _well(BuildContext context, IconData icon, Color tone) {
  final c = context.colors;
  return Container(
    width: AppDashSize.glyph,
    height: AppDashSize.glyph,
    decoration: BoxDecoration(
      color: Color.alphaBlend(tone.withValues(alpha: c.isDark ? .18 : .10), c.cardBg),
      borderRadius: BorderRadius.circular(AppRadius.glyph),
    ),
    child: kitIcon(icon, size: AppIconSize.md, color: c.blockAccentInk(tone, c.cardBg)),
  );
}

/// A card of the group's tone for the More boxes: the card with a 5 % (dark 8 %) wash of [tone] in its far corner.
KitTone moreBoxTone(BuildContext context, Color tone) {
  final c = context.colors;
  final wash = Color.alphaBlend(tone.withValues(alpha: c.isDark ? .10 : .07), c.cardBg);
  // the card's hairline is the tone halfway to the card: a hint, not an outline
  return KitTone(Color.lerp(c.cardBg, tone, .5)!, wash, c.blockAccentInk(tone, c.cardBg));
}

/// A box drawn as a row (a `rows: true` section): the same petrol well, the title, the meta, the pill, a chevron.
class _MoreRowView extends StatelessWidget {
  const _MoreRowView({required this.box, required this.tone, this.countLabel});

  final AppMoreBox box;
  final Color tone;
  final String Function(int)? countLabel;

  @override
  Widget build(BuildContext context) => _withCount(box, (count) {
        final c = context.colors;
        final pill = box.badgeText ?? (count > 0 ? (countLabel?.call(count) ?? appCountText(count)) : null);
        final meta = box.meta;
        final label = [box.title, ?meta, ?pill].join(AppConfig.lang == 'ar' ? '، ' : ', ');
        return Semantics(
          key: box.key ?? ValueKey('more.box.${box.id}'),
          button: true,
          label: appDigits(AppConfig.lang == 'ar' ? label : label.replaceAll('، ', ', ')),
          excludeSemantics: true,
          child: InkWell(
            onTap: box.onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
                child: Row(children: [
                  _well(context, box.icon, tone),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(box.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.row(context).copyWith(color: c.textDark)),
                      if (meta != null && meta.isNotEmpty)
                        Text(appDigits(meta),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.meta(context).copyWith(color: c.textMedium)),
                    ]),
                  ),
                  if (pill != null) ...[const SizedBox(width: AppSpace.xs), AppMorePill(text: pill)],
                  const SizedBox(width: AppSpace.xs),
                  Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textLight),
                ]),
              ),
            ),
          ),
        );
      });
}

class _MoreBoxView extends StatelessWidget {
  const _MoreBoxView({required this.box, this.tone, this.countLabel});

  final AppMoreBox box;

  /// The group's colour; null only for the Sign out row.
  final Color? tone;
  final String Function(int)? countLabel;

  @override
  Widget build(BuildContext context) => _withCount(box, (count) => _draw(context, count));

  Widget _draw(BuildContext context, int count) {
    final pill = box.badgeText ?? (count > 0 ? (countLabel?.call(count) ?? appCountText(count)) : null);
    final label = [box.title, ?box.meta, ?pill].join(AppConfig.lang == 'ar' ? '، ' : ', ');
    final key = box.key ?? ValueKey('more.box.${box.id}');
    final body = box.danger ? _exitRow(context) : _paper(context, pill, tone ?? context.colors.primary);
    return Semantics(
      key: key,
      button: true,
      label: appDigits(AppConfig.lang == 'ar' ? label : label.replaceAll('، ', ', ')),
      excludeSemantics: true,
      child: ConstrainedBox(constraints: const BoxConstraints(minHeight: AppTouch.primary), child: body),
    );
  }

  Widget _paper(BuildContext context, String? pill, Color tone) {
    final c = context.colors;
    final meta = box.meta;
    final well = _well(context, box.icon, tone);
    return AppCard(
      variant: AppCardVariant.tint,
      tone: moreBoxTone(context, tone),
      onTap: box.onTap,
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          well,
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: pill == null
                ? const SizedBox.shrink()
                : Align(alignment: AlignmentDirectional.topEnd, child: AppMorePill(text: pill)),
          ),
        ]),
        const SizedBox(height: AppSpace.sm),
        Text(box.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppType.tileTitle(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
        if (meta != null && meta.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(appDigits(meta),
              maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
        ],
      ]),
    );
  }

  /// Sign out: a full-width 56 dp row on the danger tint with a 40 % danger border, the page's one other colour.
  Widget _exitRow(BuildContext context) {
    final c = context.colors;
    final fill = appToneTint(context, AppTone.danger);
    final ink = ensureContrast(appToneInk(context, AppTone.danger), [fill]);
    final radius = BorderRadius.circular(AppRadius.cardFor(MediaQuery.sizeOf(context).width));
    final meta = box.meta;
    return AppPressScale(
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: radius,
            border: Border.all(color: c.danger.withValues(alpha: .40), width: AppBorder.hairline),
          ),
          child: InkWell(
            onTap: box.onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.primary),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
                child: Row(children: [
                  kitIcon(box.icon, size: AppIconSize.md, color: ink),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(box.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.tileTitle(context).copyWith(color: ink, fontWeight: FontWeight.w700)),
                      if (meta != null && meta.isNotEmpty)
                        Text(appDigits(meta),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.meta(context).copyWith(color: ink)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The count / word pill: the accent orange (`accent2`) with readable ink.
class AppMorePill extends StatelessWidget {
  const AppMorePill({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final fill = context.colors.accent2;
    final ink = ensureContrast(appInkOnFill(context, fill), [fill]);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.hair),
      constraints: const BoxConstraints(minWidth: AppIconSize.lg),
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Text(appDigits(text),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w800)),
    );
  }
}
