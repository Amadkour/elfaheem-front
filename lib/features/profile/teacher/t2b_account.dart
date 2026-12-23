// lib/features/profile/teacher/t2b_account.dart
//
// The teacher's "حسابي" (redesign T2b, Tea2Account `screen=account`): the identity hero (the avatar with its verified
// mark, the name, the chips, Edit account, Share on wide screens, the figures), four shortcut cards riding up over
// its lower edge, then the category rows (one list at reading width; a row opens its rows on a page of its own, D-2220), the exits and the version line. Plain
// values only: ProfileScreen builds every row (with its kill switch) and hands them in.
//
//   T2bAccountPage(hero: T2bAccountHero(...), shortcuts: [T2bShortcut(...)], categories: [AppSettingsGroup(id:, section:, …)],
//                  exits: T2bAccountExits(onLogout:, onDelete:), footer: const AppVersionLine())
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/listenable_selector.dart';
import 'package:flutter_education_app/design/app_icons.dart' show DirIcons;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/kit_line_icons.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show AppWidthBox, Breakpoints;
import 'package:flutter_education_app/design/app_settings_drill.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';
import 'package:flutter_education_app/features/profile/teacher/t2b_parts.dart';
import 'package:flutter_education_app/utils/widget/app_network_image.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';

export 'package:flutter_education_app/design/app_kit.dart' show AppAccent, AppHeroStat;

/// One shortcut card under the hero.
class T2bShortcut {
  const T2bShortcut({
    required this.id,
    required this.accent,
    required this.icon,
    required this.title,
    required this.onTap,
    this.meta,
    this.badge,
    this.badgeTab,
    this.featureKey,
  });

  final String id;
  final AppAccent accent;
  final IconData icon;
  final String title;
  final String? meta;

  /// A small pill on the card's end corner ("3 requests"); null for none.
  final String? badge;

  /// An attention tab whose live count becomes the pill when it is above zero (AttentionService).
  final String? badgeTab;
  final VoidCallback onTap;

  /// The kill switch; a switched-off card leaves no hole.
  final String? featureKey;
}

/// The identity band: avatar, name, chips, the actions and the figures.
class T2bAccountHero extends StatelessWidget {
  const T2bAccountHero({
    super.key,
    required this.name,
    this.imageUrl = '',
    this.verified = false,
    this.chips = const [],
    this.stats = const [],
    this.onEdit,
    this.onShare,
    this.onRefresh,
  });

  final String name, imageUrl;
  final bool verified;

  /// Short facts beside the name: (icon, text, left-to-right). The first is the strongest.
  final List<(IconData?, String, bool)> chips;
  final List<AppHeroStat> stats;
  final VoidCallback? onEdit, onShare;

  /// The page's reload, on the phone head (a wide page's header has it, D-2862).
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final ride = AppHeroOverlap.defaultOverlap(context);
    final avatar = _T2bAvatar(name: name, imageUrl: imageUrl, verified: verified, size: AppHero.leadingSize(wide));
    final chipRow = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
      for (final (icon, text, ltr) in chips) _HeroChip(icon: icon, text: text, ltr: ltr),
    ]);
    final edit = onEdit == null
        ? null
        : AppButton.primary(
            key: const ValueKey('profile.edit'), label: 'update_account'.tr, glyph: 'edit', onPressed: onEdit);
    final share = onShare == null
        ? null
        : T2bHeroButton(key: const ValueKey('profile.share'), label: 'profile_share'.tr, icon: Icons.share_outlined, onTap: onShare);
    final buttons = Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: [?edit, ?share]);
    final title = Semantics(
      header: true,
      child: Text(name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: (wide ? AppType.display(context) : AppType.headline(context)).copyWith(color: c.onHero)),
    );
    final head = Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      avatar,
      SizedBox(width: wide ? AppSpace.md : AppSpace.sm),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          title,
          if (chips.isNotEmpty) ...[const SizedBox(height: AppSpace.xs), chipRow],
        ]),
      ),
      if (wide && (edit != null || share != null)) ...[const SizedBox(width: AppSpace.md), buttons],
      if (!wide && onRefresh != null) AppRefreshAction(onRefresh: onRefresh!, color: refreshInk(context, onHero: true)),
    ]);
    // D-1900: the field with the carved S bottom, like AppHero
    return AppCarvedHead(wide: wide, child: AppHeroSurface(
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          wide ? AppSpace.lg : AppSpace.md,
          wide ? AppHeroMetrics.padTopWide : AppHeroMetrics.padTopPhone + AppSpace.xs,
          wide ? AppSpace.lg : AppSpace.md,
          AppHeroMetrics.padBottom(ride) + AppCarvedHead.roomOf(context, wide: wide),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          head,
          if (!wide && edit != null) ...[
            const SizedBox(height: AppSpace.md),
            Align(alignment: AlignmentDirectional.centerStart, child: buttons),
          ],
          if (stats.isNotEmpty) ...[
            const SizedBox(height: AppSpace.md),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(widthFactor: wide ? .6 : 1, child: T2bHeroFigures(stats: stats)),
            ),
          ],
        ]),
      ),
    ));
  }
}

/// The avatar in a rounded square on a glass ring, the verified mark at its bottom corner.
class _T2bAvatar extends StatelessWidget {
  const _T2bAvatar({required this.name, required this.imageUrl, required this.verified, required this.size});

  final String name, imageUrl;
  final bool verified;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final initial = name.trim().isEmpty ? '' : name.withoutTitle.characters.first;
    final radius = BorderRadius.circular(AppRadius.tile);
    final face = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [set.a, set.b]),
        borderRadius: radius,
        border: Border.all(color: c.heroGlassBorder, width: AppBorder.focus),
      ),
      clipBehavior: Clip.antiAlias,
      child: imageUrl.isNotEmpty
          ? SizedBox.expand(child: AppNetworkImage(url: imageUrl))
          : Text(initial, style: AppType.headline(context).copyWith(color: c.onHero)),
    );
    return Semantics(
      image: true,
      label: verified ? '$name, ${'t2_acc_verified'.tr}' : name,
      excludeSemantics: true,
      child: Stack(clipBehavior: Clip.none, children: [
        face,
        if (verified)
          PositionedDirectional(
            start: -AppSpace.xxs,
            bottom: -AppSpace.xxs,
            child: Container(
              width: AppSpace.lg,
              height: AppSpace.lg,
              decoration: BoxDecoration(
                color: c.success,
                shape: BoxShape.circle,
                border: Border.all(color: c.kit.deep, width: AppBorder.focus),
              ),
              child: Icon(Icons.check_rounded, size: AppIconSize.xs, color: appInkOnFill(context, c.success)),
            ),
          ),
      ]),
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.text, this.icon, this.ltr = false});

  final IconData? icon;
  final String text;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
      decoration: BoxDecoration(
        color: c.heroGlass,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          kitIcon(icon!, size: AppIconSize.xs, color: c.onHero),
          const SizedBox(width: AppSpace.xxs),
        ],
        Flexible(
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textDirection: ltr ? TextDirection.ltr : null,
              style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}

/// A saturated shortcut card (Tea2Account): the accent's gradient, a soft disc at the bottom corner, a glass icon
/// well, the title, one line, and an optional white pill on the top-end corner.
class T2bShortcutCard extends StatelessWidget {
  const T2bShortcutCard({super.key, required this.item});

  final T2bShortcut item;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fill = c.kit.accent(item.accent).color;
    final ink = appInkOnFill(context, fill);
    final radius = BorderRadius.circular(AppRadius.cardFor(MediaQuery.sizeOf(context).width));
    Widget card = Semantics(
      button: true,
      label: [item.title, ?item.meta, ?item.badge].join(', '),
      excludeSemantics: true,
      child: Material(
        key: ValueKey('profile.shortcut.${item.id}'),
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: [fill, Color.lerp(fill, c.kit.deep, .25)!],
            ),
          ),
          child: InkWell(
            onTap: item.onTap,
            child: Stack(children: [
              PositionedDirectional(
                start: -AppSpace.xl,
                bottom: -AppSpace.xl,
                child: ExcludeSemantics(
                  child: Container(
                    width: AppSpace.xxxl * 2,
                    height: AppSpace.xxxl * 2,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: ink.withValues(alpha: .1)),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpace.md),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      width: AppTouch.min,
                      height: AppTouch.min,
                      decoration: BoxDecoration(color: ink.withValues(alpha: .2), borderRadius: BorderRadius.circular(AppRadius.tile)),
                      child: kitIcon(item.icon, size: AppIconSize.md, color: ink),
                    ),
                    const Spacer(),
                    if (item.badge != null || item.badgeTab != null)
                      Flexible(
                        child: _TilePill(tab: item.badgeTab, fallback: item.badge),
                      ),
                  ]),
                  const SizedBox(height: AppSpace.sm),
                  Text(item.title,
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: ink, fontWeight: FontWeight.w700)),
                  if (item.meta != null) ...[
                    const SizedBox(height: AppSpace.xxs),
                    Text(appDigits(item.meta!),
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: ink.withValues(alpha: .85))),
                  ],
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
    if (item.featureKey != null) card = ParentComponent(featureKey: item.featureKey!, child: card);
    return card;
  }
}

/// The account's exits at the page's end: Log out and Delete account (each caller confirms first).
class T2bAccountExits extends StatelessWidget {
  const T2bAccountExits({super.key, this.onLogout, this.onDelete});

  final VoidCallback? onLogout, onDelete;

  @override
  Widget build(BuildContext context) {
    if (onLogout == null && onDelete == null) return const SizedBox.shrink();
    return Wrap(alignment: WrapAlignment.center, spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: [
      if (onLogout != null)
        AppButton.danger(
            key: const ValueKey('profile.hero.logout'),
            label: 'logout'.tr,
            icon: DirIcons.logout,
            dangerOutline: true,
            onPressed: onLogout),
      if (onDelete != null)
        AppButton.ghost(
            key: const ValueKey('profile.hero.delete'),
            label: 'delete_account_title'.tr,
            icon: Icons.delete_forever_outlined,
            onPressed: onDelete),
    ]);
  }
}

/// The page: the hero, the shortcut cards over its edge, the sections (two balanced columns from 900 px), the exits.
class T2bAccountPage extends StatelessWidget {
  const T2bAccountPage({
    super.key,
    required this.hero,
    required this.shortcuts,
    required this.categories,
    this.onOpenCategory,
    this.exits,
    this.footer,
    this.title,
    this.onRefresh,
    this.exitBox,
    this.primary,
    this.sections,
  });

  final Widget hero;
  final List<T2bShortcut> shortcuts;

  /// The category rows in page order (`AppSettingsGroup.id` / `section` / `featureKey`).
  final List<AppSettingsGroup> categories;

  /// Opens a category; null = [openSettingsCategory] (pushes `/more/<id>` in the current tab).
  final void Function(AppSettingsGroup)? onOpenCategory;
  final Widget? exits, footer;
  final String? title;
  final Future<void> Function()? onRefresh;

  /// D-2326, while `moreTilesOn`: Sign out as the grid's last box (the old [exits] row is not drawn then).
  final AppMoreBox? exitBox;

  /// PK, while `moreTilesOn` and [sections] is set: the wide primary card under the hero, then [sections] (the open
  /// sections of the More page) instead of the shortcut tiles and the category boxes; the exits are inside them.
  final Widget? primary, sections;

  /// A shortcut as a box of the More grid's «الأكثر استخدامًا» part (the same id, icon, title, meta, badge and kill
  /// switches; drawn as paper like every box, R2-E).
  static AppMoreBox boxOf(T2bShortcut s) => AppMoreBox(
        id: s.id,
        icon: s.icon,
        title: s.title,
        meta: s.meta,
        // the grid's colours never use grape (D-2327)
        accent: s.accent == AppAccent.grape ? AppAccent.sky : s.accent,
        badgeText: s.badge,
        badgeTab: s.badgeTab,
        featureKeys: [?s.featureKey, 'profile.account'],
        filled: true,
        onTap: s.onTap,
      );

  static const double _wideFrom = 900;

  @override
  Widget build(BuildContext context) {
    final cards = LayoutBuilder(builder: (context, box) {
      final perRow = box.maxWidth >= _wideFrom ? 4 : 2;
      final items = [for (final s in shortcuts) T2bShortcutCard(item: s)];
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var r = 0; r < items.length; r += perRow) ...[
          if (r > 0) const SizedBox(height: AppSpace.sm),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = r; i < r + perRow; i++) ...[
                if (i > r) const SizedBox(width: AppSpace.sm),
                Expanded(child: i < items.length ? items[i] : const SizedBox.shrink()),
              ],
            ]),
          ),
        ],
      ]);
    });
    final tiles = moreTilesOn;
    final open = tiles ? sections : null;
    final body = open ?? Builder(
      builder: (context) => AppSettingsCategoryList(
        groups: categories,
        onOpen: onOpenCategory ?? (g) => openSettingsCategory(context, g),
        lead: tiles ? [for (final s in shortcuts) boxOf(s)] : const [],
        exit: tiles ? exitBox : null,
        // the grid is the first thing riding over the hero: its «الأكثر استخدامًا» title sits on the hero's foot
        leadOnHero: tiles && shortcuts.isNotEmpty,
      ),
    );
    return T2HeroPage(
      pageKey: const ValueKey('profile'),
      title: title,
      onRefresh: onRefresh,
      hero: hero,
      children: [
        if (open != null)
          AppWidthBox(
            width: AppWidth.content,
            gutters: false,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (primary != null) ...[primary!, const SizedBox(height: AppSpace.md)],
              open,
            ]),
          )
        else ...[
          if (shortcuts.isNotEmpty && !tiles) cards,
          body,
        ],
        if (open == null && (!tiles || exitBox == null)) ?exits,
        ?footer,
      ],
    );
  }
}

/// The white pill on a shortcut card: the live attention count of [tab] when above zero, else [fallback].
class _TilePill extends StatelessWidget {
  const _TilePill({this.tab, this.fallback});

  final String? tab;
  final String? fallback;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget pill(String text) => Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
          decoration: BoxDecoration(color: c.cardBg, borderRadius: BorderRadius.circular(AppRadius.pill)),
          child: Text(appDigits(text),
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
        );
    final t = tab;
    if (t == null) return fallback == null ? const SizedBox.shrink() : pill(fallback!);
    final svc = AttentionService.instance;
    return ListenableSelector<int>(
      listenable: svc,
      select: () => svc.count(t),
      builder: (context, n) => n > 0 ? pill(appNumber(n)) : (fallback == null ? const SizedBox.shrink() : pill(fallback!)),
    );
  }
}
