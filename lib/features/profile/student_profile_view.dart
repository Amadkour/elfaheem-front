// lib/features/profile/student_profile_view.dart
//
// The student's "المزيد" hub (P5-M; it was "حسابي"): plain values in slots, no provider, so the layout harness and the
// review renders draw it as it is. `ProfileScreen` fills the slots for a student; the other roles keep their own page.
//
//   hero          the identity band: the initial (never a photo for a student, RULES §2), the name, the role and
//                 @username pills, "عدّل", and (wide only) three quick figures
//   org           the "join your university" card: prominent over the shortcuts, or a slim row after them
//   shortcuts     four tinted cards riding up over the hero (grades, wallet, payments, favourites), dealt in (M5)
//   categories    the five groups of rows (my learning, messages, settings, account, help) as a list of category rows
//                 (D-2220); a row opens its rows on a page of their own, inside the tab
//   exits         sign out and delete the account, two quiet pill buttons centred at the end
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/app_settings_drill.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';

/// One shortcut card: its accent, icon, title and one line.
class SdShortcut {
  const SdShortcut({required this.id, required this.accent, required this.icon, required this.title, this.meta, required this.onTap, this.featureKey});

  final String id;
  final AppAccent accent;
  final IconData icon;
  final String title;
  final String? meta;
  final VoidCallback onTap;

  /// The kill switch; a switched-off card leaves no hole.
  final String? featureKey;
}

/// The identity band of the student's account page.
class StudentProfileHero extends StatelessWidget {
  const StudentProfileHero({super.key, required this.name, this.username, this.role, this.stats = const <AppHeroStat>[], this.onEdit, this.onRefresh});

  final String name;
  final String? username;

  /// The role pill ("طالب"); null = none.
  final String? role;

  /// Quick figures, drawn on wide screens only.
  final List<AppHeroStat> stats;
  final VoidCallback? onEdit;

  /// The page's reload, first among the hero's actions on a phone (D-2862).
  final Future<void> Function()? onRefresh;

  /// From this width "عدّل" shows its word beside the pencil.
  static const double _pillFrom = 360;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '؟' : name.withoutTitle.characters.first;
    // the handle reads left to right inside the Arabic line ("@faisal", not "faisal@")
    final user = username == null || username!.isEmpty ? null : '\u2066@$username\u2069';
    final edit = onEdit == null
        ? null
        : MediaQuery.sizeOf(context).width < _pillFrom || MediaQuery.textScalerOf(context).scale(1) > 1.15
        ? AppIconButton(
            key: const ValueKey('profile.edit'),
            icon: Icons.edit_outlined,
            tooltip: 'sd_profile_edit'.tr,
            onHero: true,
            onPressed: onEdit,
          )
        : AppButton.secondary(
            key: const ValueKey('profile.edit'),
            label: 'sd_profile_edit'.tr,
            icon: Icons.edit_outlined,
            size: AppButtonSize.sm,
            onPressed: onEdit,
          );
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.mobile;
    final headAction = onRefresh == null || !phone
        ? edit
        : Row(mainAxisSize: MainAxisSize.min, children: [
            AppRefreshAction(onRefresh: onRefresh!, color: refreshInk(context, onHero: true)),
            ?edit,
          ]);
    return AppHero(
      title: name.trim().isEmpty ? 'sd_profile_title'.tr : name,
      belowTitle: role == null && user == null
          ? null
          : Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
              if (role != null) _Pill(text: role!),
              if (user != null) _Pill(text: user),
            ]),
      stats: stats,
      leading: _Avatar(initial: initial, onEdit: onEdit),
      leadingWide: 96, // Stu2Profile `.pf-bigav`
      // Stu2Profile: "عدّل" stands on the hero's end side, level with the name, on a phone too
      // a narrow phone or large text keeps the pencil alone, so the name keeps its room
      headAction: headAction,
      icon: Icons.person_outline_rounded,
      // the shortcut cards are dealt in (M5): the screen's one hero move
      wipe: false,
    );
  }
}

/// A glass pill on the hero (the role, the @username).
class _Pill extends StatelessWidget {
  const _Pill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
      decoration: BoxDecoration(color: c.heroGlass, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHero)),
    );
  }
}

/// The initial in a soft square with the area gradient, and a small pencil at its bottom corner.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.initial, this.onEdit});

  final String initial;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    return LayoutBuilder(builder: (context, box) {
      final side = box.maxWidth;
      return Stack(clipBehavior: Clip.none, children: [
        Container(
          width: side,
          height: side,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [set.a, set.b]),
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: c.heroGlassBorder, width: AppBorder.focus),
          ),
          child: Text(initial, style: AppType.headline(context).copyWith(color: c.onHero)),
        ),
        if (onEdit != null)
          PositionedDirectional(
            start: -AppSpace.xxs,
            bottom: -AppSpace.xxs,
            child: Container(
              width: AppIconSize.lg,
              height: AppIconSize.lg,
              decoration: BoxDecoration(color: c.cardBg, shape: BoxShape.circle, border: Border.all(color: set.a, width: AppBorder.strong)),
              child: Icon(Icons.edit_outlined, size: AppIconSize.xs, color: set.ink),
            ),
          ),
      ]);
    });
  }
}

class StudentProfileView extends StatelessWidget {
  const StudentProfileView({
    super.key,
    required this.hero,
    required this.shortcuts,
    this.org,
    this.orgProminent = false,
    required this.categories,
    this.onOpenCategory,
    this.exits = const [],
    this.footer,
    this.extra,
    this.exitBox,
    this.primary,
    this.sections,
  });

  final Widget hero;
  final List<SdShortcut> shortcuts;

  /// The join-your-university card: over the shortcuts when [orgProminent], else a slim row after them.
  final Widget? org;
  final bool orgProminent;

  /// The category rows (`AppSettingsGroup.id` / `section` / `featureKey`); on 900 px and up the list stays one column
  /// of reading width under the hero.
  final List<AppSettingsGroup> categories;

  /// Opens a category; null = [openSettingsCategory] (pushes `/more/<id>` in the current tab).
  final void Function(AppSettingsGroup)? onOpenCategory;
  final List<Widget> exits;

  /// Under the cards: the version line.
  final Widget? footer;

  /// After the groups (the book shelf, the recommendations).
  final Widget? extra;

  /// D-2326, while `moreTilesOn`: Sign out as the grid's last box (the [exits] row is not drawn then).
  final AppMoreBox? exitBox;

  /// PK, while `moreTilesOn` and [sections] is set: the wide primary card, then [sections] (the open sections of the
  /// More page) instead of the shortcut tiles and the category boxes; Sign out and the shelf are inside them.
  final Widget? primary, sections;

  /// A shortcut as a filled box of the More grid.
  static AppMoreBox boxOf(SdShortcut s) => AppMoreBox(
        id: s.id,
        icon: s.icon,
        title: s.title,
        meta: s.meta,
        accent: s.accent == AppAccent.grape ? AppAccent.sky : s.accent,
        featureKeys: [?s.featureKey, 'profile.account'],
        filled: true,
        onTap: s.onTap,
      );

  @override
  Widget build(BuildContext context) {
    final tiles = moreTilesOn;
    final open = tiles ? sections : null;
    final shown = [for (final s in shortcuts) if (s.featureKey == null || !AppConfig.disableList.contains(s.featureKey)) s];
    if (open != null) {
      return SdHeroList(hero: hero, width: AppWidth.content, children: [
        if (org != null && orgProminent) ...[org!, const SizedBox(height: AppSpace.md)],
        if (primary != null) ...[primary!, const SizedBox(height: AppSpace.md)],
        if (org != null && !orgProminent) ...[org!, const SizedBox(height: AppSpace.md)],
        open,
        if (footer != null) ...[const SizedBox(height: AppSpace.lg), footer!],
      ]);
    }
    return SdHeroList(hero: hero, width: AppWidth.content, children: [
      if (org != null && orgProminent) ...[org!, const SizedBox(height: AppSpace.md)],
      if (shown.isNotEmpty && !tiles) _ShortcutGrid(items: shown),
      const SizedBox(height: AppSpace.md),
      if (org != null && !orgProminent) ...[org!, const SizedBox(height: AppSpace.md)],
      // as wide as the cards above it, so both edges line up
      AppSettingsCategoryList(
        groups: categories,
        onOpen: onOpenCategory ?? (g) => openSettingsCategory(context, g),
        lead: tiles ? [for (final s in shown) boxOf(s)] : const [],
        exit: tiles ? exitBox : null,
      ),
      // the shelf and the recommendations come after the settings
      ?extra,
      if (exits.isNotEmpty && !(tiles && exitBox != null)) ...[
        const SizedBox(height: AppSpace.lg),
        Wrap(alignment: WrapAlignment.center, spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: exits),
      ],
      if (footer != null) ...[const SizedBox(height: AppSpace.lg), footer!],
    ]);
  }
}

/// The shortcut cards: two per row on a phone, four from 700 px.
class _ShortcutGrid extends StatelessWidget {
  const _ShortcutGrid({required this.items});

  final List<SdShortcut> items;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final cols = box.maxWidth >= Breakpoints.mobile ? 4 : 2;
        const gap = AppSpace.sm;
        final w = (box.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final (i, s) in items.indexed)
            SizedBox(width: w, child: AppDeal(index: i, group: 'profile.shortcuts', child: _ShortcutCard(item: s))),
        ]);
      });
}

class _ShortcutCard extends StatelessWidget {
  const _ShortcutCard({required this.item});

  final SdShortcut item;

  @override
  Widget build(BuildContext context) {
    final tone = context.colors.kit.accent(item.accent);
    return Semantics(
      button: true,
      label: item.meta == null ? item.title : '${item.title}, ${item.meta}',
      // the card's own tap folds into this node: without it a screen reader's (or the web's semantics) tap was lost
      onTap: item.onTap,
      excludeSemantics: true,
      child: AppCard(
        key: ValueKey('profile.shortcut.${item.id}'),
        variant: AppCardVariant.tint,
        tone: tone,
        onTap: item.onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AppIconBox(icon: item.icon, tone: tone, solid: true),
          const SizedBox(height: AppSpace.sm),
          Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
          if (item.meta != null) ...[
            const SizedBox(height: AppSpace.xxs),
            Text(appDigits(item.meta!), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ],
        ]),
      ),
    );
  }
}

/// A card of settings rows parted by hairlines (the rows draw their own padding); rows a kill switch hides leave no
/// line behind because each row is its own widget.
class SdRowsCard extends StatelessWidget {
  const SdRowsCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, w) in children.indexed) _Hairlined(last: i == children.length - 1, child: w),
        ]),
      );
}

/// Draws the design's `.pf-it` line under a row, inset from both edges, only while the row takes room (a row a kill
/// switch hides leaves no line); the last row has none.
class _Hairlined extends SingleChildRenderObjectWidget {
  const _Hairlined({required this.last, required super.child});

  final bool last;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderHairlined(context.colors.kit.line, last);

  @override
  void updateRenderObject(BuildContext context, _RenderHairlined renderObject) =>
      renderObject
        ..color = context.colors.kit.line
        ..last = last;
}

class _RenderHairlined extends RenderProxyBox {
  _RenderHairlined(this._color, this._last);

  Color _color;
  bool _last;

  set color(Color v) {
    if (v == _color) return;
    _color = v;
    markNeedsPaint();
  }

  set last(bool v) {
    if (v == _last) return;
    _last = v;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    if (_last || size.height < 1) return;
    const inset = AppSpace.sm;
    context.canvas.drawRect(
      Rect.fromLTWH(offset.dx + inset, offset.dy + size.height - AppBorder.hairline, size.width - inset * 2, AppBorder.hairline),
      Paint()..color = _color,
    );
  }
}

/// A row tinted in one accent: an [AppSettingsTile] (or a tile that builds one) whose icon well takes the colour.
class SdAccentRow extends StatelessWidget {
  const SdAccentRow({super.key, required this.accent, required this.child});

  final AppAccent accent;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      AppSettingsAccent(color: context.colors.kit.accent(accent).color, child: child);
}

/// One titled card of rows: an accent icon box and a title (a header for a screen reader), a hairline, then the
/// rows. The accent reaches every [AppSettingsTile] inside through [AppSettingsAccent].
class SdMoreGroup extends StatelessWidget {
  const SdMoreGroup({
    super.key,
    required this.id,
    required this.title,
    this.subtitle,
    required this.icon,
    required this.accent,
    required this.rows,
  });

  final String id, title;
  final String? subtitle;
  final IconData icon;
  final AppAccent accent;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    final tone = kit.accent(accent);
    return AppSettingsAccent(
      color: tone.color,
      child: AppCard(
        key: ValueKey('more.group.$id'),
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.sm),
            child: Row(children: [
              AppIconBox(icon: icon, tone: tone),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Semantics(header: true, child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context))),
                  if (subtitle != null) Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                ]),
              ),
            ]),
          ),
          Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: kit.line),
          for (final (i, w) in rows.indexed) _Hairlined(last: i == rows.length - 1, child: w),
        ]),
      ),
    );
  }
}
