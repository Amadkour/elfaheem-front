// lib/design/app_more_grid.dart — the More page as ONE grid of boxes (D-2326, D-2327).
//
//   AppMoreGrid(boxes: [...], exit: AppMoreBox(...))
//       equal boxes in rows (1 column below 280 logical px, 2 below 600, 3 below 900, else 4; the width is divided
//       by the text scale first, so large text gets fewer, wider boxes). A box whose feature key is switched off
//       leaves no hole; [exit] (Sign out) is always the last box. Nothing visible draws nothing.
//   AppMoreBox(id:, icon:, title:, meta:, badge:, badgeTab:, badgeText:, featureKeys:, filled:, danger:, onTap:)
//       one box: a paper card with a tinted icon box, an orange count pill at the top end, a two-line title and a
//       two-line meta. `filled` = the role's top shortcuts (the petrol brand fill with an orange glow, the accent on
//       the icon well), `danger` = Sign out.
//   AppMoreBox.category(group, onOpen:)
//       a settings category as a box; its colour is fixed by the category id (`AppMoreBox.accentFor`), so a category
//       has one colour in every role. Never grape.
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

  /// The box's colour; null = [accentFor] its id and place.
  final AppAccent? accent;

  /// A fixed count (0 = none); [badgeTab]'s live count wins while it is above zero.
  final int badge;

  /// An `AttentionTabs` key whose live count is the badge.
  final String? badgeTab;

  /// A word in the pill instead of a count ("New").
  final String? badgeText;

  /// Hidden while ANY of these is in the disable list.
  final List<String> featureKeys;

  /// The role's top shortcuts: the petrol brand fill (the accent colours the icon well).
  final bool filled;

  /// Sign out: danger tint on the icon box, danger ink on the title.
  final bool danger;

  /// The drawn box's key; null = `more.cat.<id>` for a category box, `more.box.<id>` otherwise. Lets a caller keep
  /// an old key its tests find (`profile.logout`).
  final Key? key;

  /// A box for a settings category: its icon, title, subtitle and count, the colour fixed by [g]'s id; a tap calls
  /// [onOpen]. [index] is its place among the categories (the colour of an unknown id).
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
    'talk': AppAccent.pink,
    'money': AppAccent.mint,
    'prefs': AppAccent.sun,
    'security': AppAccent.lime,
    'help': AppAccent.sky,
  };

  static const List<AppAccent> _cycle = [AppAccent.sky, AppAccent.mint, AppAccent.sun, AppAccent.pink, AppAccent.lime];

  /// The colour of the box [id] at [index] (D-2327): a known category id has its own colour in every role, anything
  /// else cycles sky · mint · sun · pink · lime. Never grape.
  static AppAccent accentFor(String? id, int index) => _byId[id] ?? _cycle[index.abs() % _cycle.length];
}

/// The More page's grid of boxes, [exit] last.
class AppMoreGrid extends StatelessWidget {
  const AppMoreGrid({super.key, required this.boxes, this.exit});

  final List<AppMoreBox> boxes;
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
          final all = [for (final b in boxes) if (shown(b)) b, if (exit != null && shown(exit!)) exit!];
          if (all.isEmpty) return const SizedBox.shrink();
          return LayoutBuilder(builder: (context, box) {
            final scale = MediaQuery.textScalerOf(context).scale(1);
            final cols = columnsFor(box.maxWidth / (scale <= 0 ? 1 : scale));
            final rows = <Widget>[];
            for (var start = 0; start < all.length; start += cols) {
              final cells = <Widget>[];
              for (var i = start; i < start + cols; i++) {
                if (i > start) cells.add(const SizedBox(width: AppSpace.sm));
                cells.add(Expanded(
                  child: i < all.length
                      ? AppReveal(index: i, group: 'more', child: _MoreBoxView(box: all[i], index: i))
                      : const SizedBox.shrink(),
                ));
              }
              if (rows.isNotEmpty) rows.add(const SizedBox(height: AppSpace.sm));
              rows.add(IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: cells),
              ));
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: rows);
          });
        },
      );
}

class _MoreBoxView extends StatelessWidget {
  const _MoreBoxView({required this.box, required this.index});

  final AppMoreBox box;
  final int index;

  @override
  Widget build(BuildContext context) {
    final tab = box.badgeTab;
    if (tab == null) return _draw(context, box.badge);
    final svc = AttentionService.instance;
    return ListenableSelector<int>(
      listenable: svc,
      select: () => svc.count(tab),
      builder: (context, n) => _draw(context, n > 0 ? n : box.badge),
    );
  }

  Widget _draw(BuildContext context, int count) {
    final pill = box.badgeText ?? (count > 0 ? appCountText(count) : null);
    final label = [box.title, ?box.meta, ?pill].join('، ');
    final key = box.key ?? ValueKey('more.box.${box.id}');
    final body = box.filled ? _filled(context, pill) : _paper(context, pill);
    return Semantics(
      key: key,
      button: true,
      label: appDigits(AppConfig.lang == 'ar' ? label : label.replaceAll('، ', ', ')),
      excludeSemantics: true,
      child: ConstrainedBox(constraints: const BoxConstraints(minHeight: AppTouch.primary), child: body),
    );
  }

  Widget _content(BuildContext context,
      {required Widget icon, required Color titleInk, required Color metaInk, String? pill}) {
    final meta = box.meta;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        icon,
        const SizedBox(width: AppSpace.xs),
        Expanded(
          child: pill == null
              ? const SizedBox.shrink()
              : Align(alignment: AlignmentDirectional.topEnd, child: _Pill(text: pill)),
        ),
      ]),
      const SizedBox(height: AppSpace.sm),
      Text(box.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppType.tileTitle(context).copyWith(color: titleInk, fontWeight: FontWeight.w700)),
      if (meta != null && meta.isNotEmpty) ...[
        const SizedBox(height: AppSpace.xxs),
        Text(appDigits(meta),
            maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: metaInk)),
      ],
    ]);
  }

  Widget _paper(BuildContext context, String? pill) {
    final c = context.colors;
    final KitTone tone;
    final Color titleInk;
    if (box.danger) {
      tone = KitTone(c.danger, appToneTint(context, AppTone.danger), appToneInk(context, AppTone.danger));
      titleInk = ensureContrast(c.danger, [c.cardBg]);
    } else {
      final t = c.kit.accent(box.accent ?? AppMoreBox.accentFor(box.id, index));
      tone = KitTone(t.color, t.tint, t.ink);
      titleInk = c.textDark;
    }
    return AppCard(
      onTap: box.onTap,
      padding: const EdgeInsets.all(AppSpace.md),
      child: _content(
        context,
        icon: AppIconBox(icon: box.icon, tone: tone),
        titleInk: titleInk,
        metaInk: c.textMedium,
        pill: pill,
      ),
    );
  }

  Widget _filled(BuildContext context, String? pill) {
    final c = context.colors;
    // the home's hand: the petrol brand fill with an orange glow; the box's accent colours only its icon well
    // dark mode's primary is a bright teal: the fill leans to the deep petrol so light ink reads as on the hero
    final fill = c.isDark ? Color.lerp(c.kit.deep, c.primary, .4)! : c.primary;
    final ink = appInkOnFill(context, fill);
    final well = c.kit.accent(box.accent ?? AppMoreBox.accentFor(box.id, index));
    final radius = BorderRadius.circular(AppRadius.cardFor(MediaQuery.sizeOf(context).width));
    final card = Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [fill, Color.lerp(fill, c.kit.deep, .45)!],
          ),
        ),
        child: InkWell(
          onTap: box.onTap,
          child: Stack(children: [
            // a soft disc in the bottom-end corner, as the home's shortcut cards
            PositionedDirectional(
              end: -AppSpace.xl,
              bottom: -AppSpace.xl,
              child: ExcludeSemantics(
                child: Container(
                  width: AppSpace.xxxl * 1.6,
                  height: AppSpace.xxxl * 1.6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [c.kit.hot.withValues(alpha: .42), c.kit.hot.withValues(alpha: 0)]),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: _content(
                context,
                icon: Container(
                  width: AppDashSize.glyph,
                  height: AppDashSize.glyph,
                  decoration: BoxDecoration(
                    color: well.tint,
                    borderRadius: BorderRadius.circular(AppRadius.glyph),
                  ),
                  child: kitIcon(box.icon, size: AppIconSize.md, color: well.ink),
                ),
                titleInk: ink,
                metaInk: ink.withValues(alpha: .86),
                pill: pill,
              ),
            ),
          ]),
        ),
      ),
    );
    return AppPressScale(child: AppLift(hover: true, radius: radius, child: card));
  }
}

/// The count / word pill: the kit's orange with readable ink (on paper and on the petrol fill alike).
class _Pill extends StatelessWidget {
  const _Pill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hot = c.kit.hot;
    final fill = hot;
    final ink = ensureContrast(appInkOnFill(context, hot), [hot]);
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
