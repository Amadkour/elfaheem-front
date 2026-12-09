// lib/features/admin/adm_frame.dart
//
// The wide-screen master-detail frame of the admin and super admin pages (the design's `.ad-md` + `.ad-pane`) and what
// stands in it. Plain values only: the page owns the data and the selection.
//
//   SupPage(ride: true, body: AdmSplit(
//     children: (context, split) => [AdmListCard(children: [toolbar, AdmTable(open: split && _sel != null, …)])],
//     pane: _sel == null ? null : _pane(_sel!),             // beside the list from 880 px, with its own scroll
//   ))
//
// A row's tap: `split ? setState(() => _sel = row) : admPushPane(context, title: …, builder: (_) => _pane(row))`: under
// the split width the same pane opens as a page of its own, with the header's Back.
//
//   AdmSplit       the page's body: the list, and beside it the pane when there is one; each scrolls on its own, so the
//                  pane stays in sight however far down the list its row is
//   AdmPane        the detail card: a tinted head (glyph or avatar, title, line, tag, previous / next / close), optional
//                  underlined tabs, the body, an optional foot
//   admPushPane    the pane as a page (phones, narrow windows)
//   AdmListCard    the list's card (the toolbar, the rows, the pager)
//   AdmToolbar     the search and the filter chips on one wrapping row (`.ad-tb`)
//   AdmTable<T>    the design's table (adm_table.dart, exported)
//   AdmPickRow     one selectable card row (`.aq-it`, `.at-q`) · AdmPickBox  its outlined box alone
//   AdmKeyChip     a technical name on a soft chip (`.cn-key`)
//   AdmFilterTag   an active filter with its x (`.ad-fc`) · AdmCount  the result count (`.ad-cnt`)
//   AdmSquare      the 34 px square icon button in a 48 px target (`.ad-ib`)
//   AdmDecision    the bordered box of the decision buttons (`.at-dec`)
//   AdmBeforeAfter the red "before" and green "after" boxes (`.su-diff`)
//   AdmLink        a card head's small text link
//
// Facts, section names, lines, banners and the danger box come from sup/sup_parts_g.dart (exported here).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/stu_home_tokens.dart' show StuHome;
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'adm_table.dart' show AdmMenuItem, AdmTableMenu;
import 'sup/sup_kit.dart' show SupPage;

export 'adm_table.dart';
export 'sup/sup_parts_g.dart'
    show AdmAvatar, AdmPersonCell, AdmNoticeBanner, AdmFiltersChip, AdmFact, AdmFactGrid, AdmSecHeading, AdmListLine, AdmDangerZone;

/// The body of a list page with a pane (see the file header).
class AdmSplit extends StatelessWidget {
  const AdmSplit({super.key, required this.children, this.pane, this.fill = false, this.paneWidth = AppWidth.strip, this.listWidth, this.controller});

  /// [split]: there is room for a pane beside the list (a row selects; otherwise it opens [admPushPane]).
  final List<Widget> Function(BuildContext context, bool split) children;
  final Widget? pane;

  /// The pane lays itself out over the whole height and scrolls inside (the entity panel).
  final bool fill;
  final double paneWidth;

  /// The list keeps this width and the pane takes the rest (a queue beside what it opens).
  final double? listWidth;
  final ScrollController? controller;

  static const double gap = AppSpace.md + AppSpace.hair;

  /// The body width from which the pane stands beside the list.
  static const double minWidth = AppWidth.strip * 2;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final pad = SupPage.bodyPadding(context).resolve(Directionality.of(context));
        final split = box.maxWidth - pad.horizontal >= minWidth;
        final p = split ? pane : null;
        final items = children(context, split);
        final rtl = Directionality.of(context) == TextDirection.rtl;
        final end = rtl ? pad.left : pad.right;
        final start = rtl ? pad.right : pad.left;
        final narrow = p == null ? null : listWidth;
        Widget room({double? width, required Widget child}) => width == null ? Expanded(child: child) : SizedBox(width: width, child: child);
        return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          room(
            width: narrow == null ? null : narrow + start,
            child: ListView(
              controller: controller,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: p == null ? pad : (rtl ? pad.copyWith(left: 0) : pad.copyWith(right: 0)),
              children: [
                for (var i = 0; i < items.length; i++) ...[if (i > 0) const SizedBox(height: gap), items[i]],
              ],
            ),
          ),
          if (p != null) ...[
            const SizedBox(width: gap),
            // its scroll is its own: neither the page's hero nor the strip behind the first card follows it
            room(
              width: narrow == null ? paneWidth + end : null,
              child: NotificationListener<ScrollNotification>(
                onNotification: (_) => true,
                child: PrimaryScrollController.none(
                  child: fill
                      ? Padding(padding: EdgeInsetsDirectional.only(top: pad.top, end: end, bottom: AppSpace.md), child: p)
                      : SingleChildScrollView(
                          key: p.key == null ? null : ValueKey(p.key), // another row opens from its top (ValueKey: equal keys, not the same instance, so a rebuild keeps the pane)
                          padding: EdgeInsetsDirectional.only(top: pad.top, end: end, bottom: pad.bottom),
                          child: p,
                        ),
                ),
              ),
            ),
          ],
        ]);
      });
}

/// Opens [builder]'s pane as a page with [title] in its header. The pane should come without `onClose`.
Future<T?> admPushPane<T>(BuildContext context, {required String title, required WidgetBuilder builder}) {
  final role = AppAreaScope.roleOf(context) ?? AppRoleAccent.admin;
  return Navigator.of(context).push<T>(MaterialPageRoute(
    builder: (_) => AppAreaScope.role(
      role: role,
      child: BasePage(
        appBar: AppHeader(title: title, showBack: true),
        child: Builder(
          builder: (context) => ListView(
            padding: EdgeInsets.all(AppSpace.gutter(MediaQuery.sizeOf(context).width)),
            children: [
              Center(
                child: ConstrainedBox(constraints: BoxConstraints(maxWidth: AppWidth.form.max), child: builder(context)),
              ),
            ],
          ),
        ),
      ),
    ),
  ));
}

/// The detail card beside a list (see the file header).
class AdmPane extends StatelessWidget {
  const AdmPane({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.subtitleLtr = false,
    this.leading,
    this.tag,
    this.onClose,
    this.onPrevious,
    this.onNext,
    this.tabs,
    this.tab = 0,
    this.onTab,
    this.foot,
  });

  final String title;
  final String? subtitle;
  final bool subtitleLtr;

  /// An avatar, a cover or an [AdmGlyph].
  final Widget? leading;
  final Widget? tag;

  /// Null: no close button (the pane is a page of its own, or it always stays open).
  final VoidCallback? onClose;

  /// Both null: no arrows. A null one of the two is drawn disabled (the list's end).
  final VoidCallback? onPrevious, onNext;
  final List<AppTabItem>? tabs;
  final int tab;
  final ValueChanged<int>? onTab;
  final List<Widget> children;

  /// Under the body, above a hairline (a form's buttons).
  final Widget? foot;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = tabs;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: title,
      child: AppCard(
        padding: EdgeInsets.zero,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.cardFor(MediaQuery.sizeOf(context).width)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            AdmPaneHead(
              title: title,
              subtitle: subtitle,
              subtitleLtr: subtitleLtr,
              leading: leading,
              tag: tag,
              onPrevious: onPrevious,
              onNext: onNext,
              onClose: onClose,
            ),
            if (t != null && t.length > 1)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                child: AppUnderlineTabs(items: t, index: tab.clamp(0, t.length - 1), onChanged: (i) => onTab?.call(i)),
              ),
            Padding(
              padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < AppWidth.phoneMax ? AppSpace.md : AppSpace.ml),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: StuHome.cardInnerGap), children[i]],
              ]),
            ),
            if (foot != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.ml, vertical: StuHome.cardInnerGap),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: c.divider, width: AppBorder.hairline))),
                child: foot,
              ),
          ]),
        ),
      ),
    );
  }
}

/// A pane's tinted head: the mark, the title over a line, previous / next and close.
class AdmPaneHead extends StatelessWidget {
  const AdmPaneHead({
    super.key,
    required this.title,
    this.subtitle,
    this.subtitleLtr = false,
    this.leading,
    this.tag,
    this.onPrevious,
    this.onNext,
    this.onClose,
    this.closeKey,
  });

  final String title;
  final String? subtitle;
  final bool subtitleLtr;
  final Widget? leading, tag;
  final VoidCallback? onPrevious, onNext, onClose;
  final Key? closeKey;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final sub = subtitle;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.ml, AppSpace.md, AppSpace.sm, AppSpace.md),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.alphaBlend(set.tint.withValues(alpha: .5), c.cardBg), c.cardBg],
        ),
        border: Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline)),
      ),
      child: Row(children: [
        if (leading != null) ...[leading!, AppSpace.gapSm],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Semantics(header: true, child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context))),
            if (sub != null && sub.isNotEmpty)
              Text(sub,
                  maxLines: 2, overflow: TextOverflow.ellipsis, textDirection: subtitleLtr ? TextDirection.ltr : null, style: AppType.meta(context)),
          ]),
        ),
        if (tag != null) ...[AppSpace.gapXs, tag!],
        if (onPrevious != null || onNext != null) ...[
          AdmSquare(icon: Icons.keyboard_arrow_up_rounded, label: 'ad6_prev'.tr, onTap: onPrevious),
          AdmSquare(icon: Icons.keyboard_arrow_down_rounded, label: 'ad6_next'.tr, onTap: onNext),
        ],
        if (onClose != null) AdmSquare(key: closeKey, icon: Icons.close_rounded, label: 'ad6_close'.tr, onTap: onClose) else AppSpace.gapXs,
      ]),
    );
  }
}

/// The tinted glyph box of a row or a pane's head.
class AdmGlyph extends StatelessWidget {
  const AdmGlyph(this.icon, this.tone, {super.key, this.size = AppDashSize.glyph});

  final IconData icon;
  final KitTone tone;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(size < AppDashSize.glyph ? AppRadius.chip : AppRadius.glyph)),
          child: Icon(icon, size: size < AppDashSize.glyph ? AppIconSize.sm : AppIconSize.md, color: tone.ink),
        ),
      );
}

/// A card's head action at the card's very end (the kit gives it half the row and starts it there).
Widget admEnd(Widget child) => Align(alignment: AlignmentDirectional.centerEnd, heightFactor: 1, child: child);

/// The list's card: [children] in the card's rhythm.
class AdmListCard extends StatelessWidget {
  const AdmListCard({super.key, required this.children, this.title, this.action});

  final List<Widget> children;
  final String? title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => AppCard(
        title: title,
        action: action == null ? null : admEnd(action!),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: StuHome.cardInnerGap), children[i]],
        ]),
      );
}

/// The search (it takes the room left) and the chips at its end; on a narrow card the chips go under it.
class AdmToolbar extends StatelessWidget {
  const AdmToolbar({super.key, required this.search, this.trailing = const [], this.menu});

  final Widget search;
  final List<Widget> trailing;

  /// The three dots: last on a wide line, beside the search on a phone.
  final Widget? menu;

  @override
  Widget build(BuildContext context) {
    final m = menu;
    if (trailing.isEmpty) return m == null ? search : Row(children: [Expanded(child: search), AppSpace.gapXs, m]);
    return LayoutBuilder(builder: (context, box) {
      final chips = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: trailing);
      if (box.maxWidth < AppWidth.strip) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          if (m == null) search else Row(children: [Expanded(child: search), AppSpace.gapXs, m]),
          AppSpace.gapXs,
          chips,
        ]);
      }
      return Row(children: [
        Expanded(child: search),
        AppSpace.gapSm,
        ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth * .6), child: chips),
        if (m != null) ...[AppSpace.gapXs, m],
      ]);
    });
  }
}

/// A table cell of a title and a small line under it, with an optional mark before them.
class AdmTwoLines extends StatelessWidget {
  const AdmTwoLines({super.key, required this.title, this.line, this.leading, this.lineLtr = false});

  final String title;
  final String? line;
  final Widget? leading;
  final bool lineLtr;

  @override
  Widget build(BuildContext context) {
    final l = line;
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
      if (l != null && l.isNotEmpty)
        Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: lineLtr ? TextDirection.ltr : null, style: AppType.meta(context)),
    ]);
    if (leading == null) return text;
    return Row(children: [leading!, AppSpace.gapSm, Expanded(child: text)]);
  }
}

/// One selectable card row: a mark, the title with small tags beside it, a line, something at the end.
class AdmPickRow extends StatelessWidget {
  const AdmPickRow({
    super.key,
    required this.leading,
    required this.title,
    this.tags = const [],
    this.line,
    this.end,
    this.selected = false,
    this.onTap,
  });

  final Widget leading;
  final String title;
  final List<Widget> tags;
  final String? line;
  final Widget? end;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = line;
    return AdmPickBox(
      selected: selected,
      onTap: onTap,
      child: Row(children: [
        leading,
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Wrap(
              spacing: AppSpace.xxs + AppSpace.hair,
              runSpacing: AppSpace.xxs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)), ...tags],
            ),
            if (l != null && l.isNotEmpty) ...[
              const SizedBox(height: AppSpace.hair),
              Text(l, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ],
          ]),
        ),
        if (end != null) ...[
          AppSpace.gapXs,
          ConstrainedBox(constraints: const BoxConstraints(maxWidth: AppWidth.chip), child: end!),
        ],
      ]),
    );
  }
}

/// The outlined box of a selectable row: the selected one is tinted with a bar at its start.
class AdmPickBox extends StatelessWidget {
  const AdmPickBox({super.key, required this.child, this.selected = false, this.bar = true, this.onTap, this.padding = const EdgeInsets.all(AppSpace.sm)});

  final Widget child;
  final bool selected;

  /// The chosen one also wears a bar at its start (a queue's row).
  final bool bar;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: Material(
        color: selected ? Color.alphaBlend(set.tint.withValues(alpha: .4), c.cardBg) : c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.tile),
          side: BorderSide(color: selected ? set.mark : c.kit.line, width: AppBorder.strong),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: AppTouch.primary),
            decoration: selected && bar
                ? BoxDecoration(border: BorderDirectional(start: BorderSide(color: set.mark, width: AppSpace.xxs)))
                : null,
            padding: padding,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// A technical name on a soft chip (`.cn-key`), always left to right.
class AdmKeyChip extends StatelessWidget {
  const AdmKeyChip(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.hair),
      decoration: BoxDecoration(color: c.kit.line.withValues(alpha: .6), borderRadius: BorderRadius.circular(AppRadius.chip)),
      child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: AppType.meta(context).copyWith(color: c.textMedium)),
    );
  }
}

/// An active filter: its text and an x that clears it.
class AdmFilterTag extends StatelessWidget {
  const AdmFilterTag({super.key, required this.label, required this.onClear});

  final String label;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = c.kit.accent(AppAccent.sky);
    final radius = BorderRadius.circular(AppRadius.pill);
    return Semantics(
      button: true,
      label: '${'ad6_clear_filter'.tr}: $label',
      excludeSemantics: true,
      onTap: onClear,
      child: Material(
        color: t.tint,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onClear,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.sm, AppSpace.xxs + AppSpace.hair, AppSpace.xxs + AppSpace.hair, AppSpace.xxs + AppSpace.hair),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.meta(context).copyWith(color: t.ink, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: AppSpace.xxs + AppSpace.hair),
              Container(
                width: AppRadius.tile,
                height: AppRadius.tile,
                decoration: BoxDecoration(color: c.cardBg, shape: BoxShape.circle),
                child: Icon(Icons.close_rounded, size: AppSpace.sm, color: t.ink),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The small square icon button; [onTap] null draws it disabled.
class AdmSquare extends StatelessWidget {
  const AdmSquare({super.key, required this.icon, required this.label, required this.onTap, this.danger = false});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool danger;

  static const double side = 34;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = danger ? c.kit.error.ink : c.textMedium;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.control),
          child: SizedBox(
            width: AppTouch.min,
            height: AppTouch.min,
            child: Center(
              child: Opacity(
                opacity: onTap == null ? .4 : 1,
                child: Container(
                  width: side,
                  height: side,
                  decoration: BoxDecoration(
                    color: c.cardBg,
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                    border: Border.all(color: danger ? c.kit.error.color.withValues(alpha: .35) : c.kit.line, width: AppBorder.strong),
                  ),
                  child: Icon(icon, size: AppIconSize.sm, color: ink),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The decision's box: the buttons, with a reason field above them when there is one.
class AdmDecision extends StatelessWidget {
  const AdmDecision({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(StuHome.cardInnerGap),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppSpace.ml),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
        boxShadow: AppElevation.of(context, 1),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.xs + AppSpace.hair), children[i]],
      ]),
    );
  }
}

/// What a change replaced and what it left; a null [before] draws the new value alone.
class AdmBeforeAfter extends StatelessWidget {
  const AdmBeforeAfter({super.key, this.before, required this.after});

  final String? before;
  final String after;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    Widget box(String head, String text, KitTone t) => Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs + AppSpace.hair),
          decoration: BoxDecoration(
            color: t.tint,
            borderRadius: BorderRadius.circular(AppRadius.control),
            border: Border.all(color: t.color.withValues(alpha: .35), width: AppBorder.hairline),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(head, style: AppType.meta(context).copyWith(color: t.ink, fontWeight: FontWeight.w700)),
            Text(text.isEmpty ? '—' : text, style: AppType.label(context).copyWith(color: context.colors.textDark, fontWeight: FontWeight.w400)),
          ]),
        );
    final b = before;
    if (b == null) return box('ad6_after'.tr, after, kit.ok);
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: box('ad6_before'.tr, b, kit.error)),
        AppSpace.gapXs,
        Expanded(child: box('ad6_after'.tr, after, kit.ok)),
      ]),
    );
  }
}

/// A pane's action buttons on one row (`.as-act`), each as wide as its share; two and then the rest on a phone.
class AdmActions extends StatelessWidget {
  const AdmActions({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final per = box.maxWidth < AppWidth.chip * children.length * .75 ? 2 : children.length;
        return Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < children.length; i += per)
            Row(children: [
              for (var j = i; j < i + per && j < children.length; j++) ...[if (j > i) AppSpace.gapXs, Expanded(child: children[j])],
            ]),
        ]);
      });
}

/// A card head's small text link.
class AdmLink extends StatelessWidget {
  const AdmLink({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.chip),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs, vertical: AppSpace.sm),
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.label(context).copyWith(color: AppAreaScope.of(context).ink, fontWeight: FontWeight.w700)),
          ),
        ),
      );
}

/// The other states of a queue page (decided, rejected, …) behind the hero's three dots: the design shows only what
/// waits. [AdmStatusTag] names the open state over the list while it is not the first one.
class AdmStatusMenu extends StatelessWidget {
  const AdmStatusMenu({super.key, required this.labels, required this.index, required this.onChanged});

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => AdmTableMenu(onHero: true, items: [
        for (var i = 0; i < labels.length; i++)
          AdmMenuItem(icon: Icons.filter_alt_outlined, label: labels[i], checked: i == index, onTap: () => onChanged(i)),
      ]);
}

/// The state chosen in an [AdmStatusMenu], with its own way back to what waits.
class AdmStatusTag extends StatelessWidget {
  const AdmStatusTag({super.key, required this.label, required this.onClear});

  final String label;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) =>
      Align(alignment: AlignmentDirectional.centerStart, child: AdmFilterTag(label: label, onClear: onClear));
}
