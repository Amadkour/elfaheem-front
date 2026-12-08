// lib/features/admin/adm_table.dart
//
// The design's admin table (`.ad-t`): a header and hairline rows that grow with the page (the page scrolls, not the
// table); the open row is tinted with a bar at its start; a phone wraps each row's cells under its name.
//
//   final _layout = AdmTableLayout('admin_parents');            // what the person hid and the density, on this device
//   AdmTable<Parent>(layout: _layout, rows: …, rowId: (p) => p.id, columns: [AdmCol(id: 'name', …)], onTap: _open,
//       open: pane != null, selected: (p) => p.id == _sel,
//       picked: _picked, onPicked: …,                           // a checkbox on every row and on the header
//       sort: 'students', ascending: false, onSort: …)          // AdmCol(sortable: true)
//   AdmTableMenu(layout: _layout, columns: …, items: […])       // the toolbar's three dots: columns, density, the page's
//                                                               // own extras (share, rows per page …)
//   AdmBulkBar(count:, onClear:, actions: [AdmBulkAction(…)])   // `.ad-bulk`, over the rows while some are ticked
//   AdmPager(page:, pages:, total:, size:, onPage:)             // `.ad-pg`: "1-8 of 86" and numbered buttons
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/stu_home_tokens.dart' show StuHome;
import 'package:flutter_education_app/utils/widget/app_network_image.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One column of an [AdmTable].
class AdmCol<T> {
  const AdmCol({
    required this.label,
    required this.cell,
    this.id,
    this.flex = 2,
    this.width,
    this.whileOpen = true,
    this.phone = true,
    this.beside = false,
    this.sortable = false,
    this.minTable = 0,
  });

  final String label;
  final Widget Function(BuildContext context, T row) cell;

  /// Names the column for the sort and for [AdmTableLayout]; a column without one can't be hidden.
  final String? id;
  final int flex;

  /// A fixed width instead of a share.
  final double? width;

  /// False: the column leaves while a pane is open beside the table (`.ad-oc`).
  final bool whileOpen;

  /// False: not on the phone's wrapped row (`.ad-hm`).
  final bool phone;

  /// On a phone: at the end of the name's line instead of under it.
  final bool beside;
  final bool sortable;

  /// Drawn only from this table width.
  final double minTable;
}

/// What the person changed of a table on this device.
class AdmTableLayout extends ChangeNotifier {
  AdmTableLayout(this.id) {
    SharedPreferences.getInstance().then((p) {
      hidden = {...?p.getStringList('$_key.hidden')};
      compact = p.getBool('$_key.compact') ?? false;
      if (_alive && (hidden.isNotEmpty || compact)) notifyListeners();
    }, onError: (Object _) {});
  }

  final String id;
  Set<String> hidden = {};
  bool compact = false;
  bool _alive = true;

  String get _key => 'adm_table.$id';

  void toggle(String column) {
    hidden = hidden.contains(column) ? ({...hidden}..remove(column)) : {...hidden, column};
    _save();
  }

  void setCompact(bool v) {
    compact = v;
    _save();
  }

  void _save() {
    notifyListeners();
    SharedPreferences.getInstance().then((p) {
      p.setStringList('$_key.hidden', hidden.toList());
      p.setBool('$_key.compact', compact);
    }, onError: (Object _) {});
  }

  @override
  void dispose() {
    _alive = false;
    super.dispose();
  }
}

/// The design's table. The first column is the row's name: on a phone it takes the row's first line.
class AdmTable<T> extends StatelessWidget {
  const AdmTable({
    super.key,
    required this.rows,
    required this.columns,
    this.onTap,
    this.selected,
    this.open = false,
    this.layout,
    this.rowId,
    this.picked,
    this.onPicked,
    this.sort,
    this.ascending = true,
    this.onSort,
    this.onHover,
  });

  final List<T> rows;
  final List<AdmCol<T>> columns;
  final ValueChanged<T>? onTap;
  final bool Function(T row)? selected;

  /// A pane is open beside the table.
  final bool open;
  final AdmTableLayout? layout;
  final Object Function(T row)? rowId;

  /// The ticked rows ([rowId]); null: no checkboxes.
  final Set<Object>? picked;
  final ValueChanged<Set<Object>>? onPicked;
  final String? sort;
  final bool ascending;
  final void Function(String id, bool ascending)? onSort;
  final ValueChanged<T>? onHover;

  @override
  Widget build(BuildContext context) {
    final l = layout;
    if (l == null) return _table(context);
    return ListenableBuilder(listenable: l, builder: (context, _) => _table(context));
  }

  Widget _check(BuildContext context, {required bool? value, required String label, required VoidCallback onTap}) => Semantics(
        checked: value ?? false,
        mixed: value == null,
        label: label,
        onTap: onTap,
        excludeSemantics: true,
        child: InkResponse(
          onTap: onTap,
          radius: AppIconSize.lg,
          child: SizedBox(width: AppTouch.min, height: AppTouch.min, child: Center(child: AdmCheckBox(value: value))),
        ),
      );

  Widget _table(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final hidden = layout?.hidden ?? const <String>{};
    final compact = layout?.compact ?? false;
    final ticks = picked;
    return LayoutBuilder(builder: (context, box) {
      final phone = box.maxWidth < AppWidth.strip;
      final cols = [
        for (final x in columns)
          if ((!open || x.whileOpen) && (!phone || x.phone) && (phone || box.maxWidth >= x.minTable) && !hidden.contains(x.id)) x,
      ];
      Widget place(AdmCol<T> x, Widget child) {
        final padded = Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
          child: Align(alignment: AlignmentDirectional.centerStart, child: child),
        );
        return x.width != null ? SizedBox(width: x.width, child: padded) : Expanded(flex: x.flex, child: padded);
      }

      Widget headCell(AdmCol<T> x) {
        final on = x.id != null && x.id == sort;
        final text = Text(x.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.meta(context).copyWith(fontWeight: FontWeight.w700, color: on ? c.textDark : null));
        if (!x.sortable || onSort == null || x.id == null) return Semantics(header: true, child: text);
        return Semantics(
          button: true,
          label: '${x.label}, ${on ? (ascending ? 'ad6_sorted_up' : 'ad6_sorted_down').tr : 'ad6_sort'.tr}',
          excludeSemantics: true,
          child: InkWell(
            onTap: () => onSort!(x.id!, !on || !ascending),
            borderRadius: BorderRadius.circular(AppRadius.chip),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(child: text),
                if (on) Icon(ascending ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded, size: AppIconSize.xs, color: c.textDark),
              ]),
            ),
          ),
        );
      }

      final ids = [for (final r in rows) rowId?.call(r) ?? r as Object];
      final all = ticks != null && ids.isNotEmpty && ids.every(ticks.contains);
      final some = ticks != null && ids.any(ticks.contains);

      Widget phoneRow(T row) {
        final beside = [for (final x in cols.skip(1)) if (x.beside) x];
        final under = [for (final x in cols.skip(1)) if (!x.beside) x];
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (cols.isNotEmpty)
              Row(children: [
                Expanded(child: cols.first.cell(context, row)),
                for (final x in beside) ...[
                  AppSpace.gapXs,
                  ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth * .34), child: x.cell(context, row)),
                ],
              ]),
            if (under.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xs),
              Wrap(
                spacing: AppSpace.sm,
                runSpacing: AppSpace.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [for (final x in under) x.cell(context, row)],
              ),
            ],
          ]),
        );
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (!phone)
          Container(
            constraints: const BoxConstraints(minHeight: AppSpace.xxl),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.kit.line, width: AppBorder.hairline))),
            child: Row(children: [
              if (ticks != null)
                _check(context,
                    value: all ? true : (some ? null : false),
                    label: 'ad6_pick_all'.tr,
                    onTap: () => onPicked?.call(all ? ({...ticks}..removeAll(ids)) : {...ticks, ...ids})),
              for (final x in cols) place(x, headCell(x)),
            ]),
          ),
        for (var i = 0; i < rows.length; i++)
          Builder(builder: (context) {
            final row = rows[i];
            final on = selected?.call(row) ?? false;
            final ticked = ticks?.contains(ids[i]) ?? false;
            return Semantics(
              selected: on,
              button: onTap != null,
              child: Material(
                color: on ? Color.alphaBlend(set.tint.withValues(alpha: .6), c.cardBg) : c.cardBg,
                child: InkWell(
                  key: AppDataTable.rowKey(ids[i]),
                  onTap: onTap == null ? null : () => onTap!(row),
                  onHover: onHover == null ? null : (h) => h ? onHover!(row) : null,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: AppTouch.min),
                    padding: EdgeInsets.symmetric(vertical: compact ? AppSpace.xxs : (ticks != null && !phone ? AppSpace.xs + AppSpace.hair : AppSpace.sm)),
                    decoration: BoxDecoration(
                      border: BorderDirectional(
                        bottom: i == rows.length - 1 ? BorderSide.none : BorderSide(color: c.divider, width: AppBorder.hairline),
                        start: on ? BorderSide(color: set.mark, width: AppSpace.xxs) : BorderSide.none,
                      ),
                    ),
                    child: Row(children: [
                      if (ticks != null)
                        _check(context,
                            value: ticked,
                            label: 'ad6_pick'.tr,
                            onTap: () => onPicked?.call(ticked ? ({...ticks}..remove(ids[i])) : {...ticks, ids[i]})),
                      if (phone) Expanded(child: phoneRow(row)) else for (final x in cols) place(x, x.cell(context, row)),
                    ]),
                  ),
                ),
              ),
            );
          }),
      ]);
    });
  }
}

/// The design's 20 px checkbox; null = some of them. [onDark]: on the bulk bar.
class AdmCheckBox extends StatelessWidget {
  const AdmCheckBox({super.key, required this.value, this.onDark = false});

  final bool? value;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final on = value ?? true;
    final fill = AppAreaScope.of(context).mark;
    return Container(
      width: AppSpace.ml,
      height: AppSpace.ml,
      decoration: BoxDecoration(
        color: on ? fill : c.cardBg,
        borderRadius: BorderRadius.circular(AppSpace.xxs + AppSpace.hair),
        border: Border.all(color: onDark ? c.onHero : (on ? fill : c.kit.line), width: AppBorder.focus),
      ),
      child: on ? Icon(value == null ? Icons.remove_rounded : Icons.check_rounded, size: AppIconSize.xs, color: c.onHero) : null,
    );
  }
}

/// One more entry of [AdmTableMenu].
class AdmMenuItem {
  const AdmMenuItem({required this.icon, required this.label, required this.onTap, this.checked});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool? checked;
}

/// The toolbar's three dots: the page's extras, then (with a [layout]) the columns and the density.
class AdmTableMenu extends StatelessWidget {
  const AdmTableMenu({super.key, this.layout, this.columns = const [], this.items = const [], this.onHero = false});

  /// On the hero: glass instead of a card.
  final bool onHero;

  final AdmTableLayout? layout;

  /// (id, label) of the columns that may be hidden.
  final List<(String, String)> columns;
  final List<AdmMenuItem> items;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = layout;
    PopupMenuItem<VoidCallback> entry(AdmMenuItem i) => PopupMenuItem<VoidCallback>(
          value: i.onTap,
          enabled: i.onTap != null,
          child: Row(children: [
            Icon(i.checked == null ? i.icon : (i.checked! ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded),
                size: AppIconSize.md, color: i.checked == true ? AppAreaScope.of(context).mark : c.textMedium),
            AppSpace.gapSm,
            Flexible(child: Text(i.label, style: AppType.row(context))),
          ]),
        );
    return PopupMenuButton<VoidCallback>(
      tooltip: 'ad6_more'.tr,
      onSelected: (f) => f(),
      position: PopupMenuPosition.under,
      color: c.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.tile)),
      itemBuilder: (_) => [
        for (final i in items) entry(i),
        if (l != null) ...[
          if (items.isNotEmpty) const PopupMenuDivider(),
          entry(AdmMenuItem(icon: Icons.density_small_rounded, label: 'ad6_compact'.tr, checked: l.compact, onTap: () => l.setCompact(!l.compact))),
          for (final (id, label) in columns)
            entry(AdmMenuItem(
                icon: Icons.view_column_outlined,
                label: '${'ad6_column'.tr} $label',
                checked: !l.hidden.contains(id),
                onTap: () => l.toggle(id))),
        ],
      ],
      child: SizedBox(
        width: AppTouch.min,
        height: AppTouch.min,
        child: Center(
          child: Container(
            width: AppDashSize.glyph,
            height: AppDashSize.glyph,
            decoration: BoxDecoration(
              color: onHero ? c.heroGlass : c.cardBg,
              shape: BoxShape.circle,
              border: Border.all(color: onHero ? c.onHero.withValues(alpha: .24) : c.kit.line, width: AppBorder.strong),
            ),
            child: Icon(Icons.more_vert_rounded, size: AppIconSize.md, color: onHero ? c.onHero : c.textMedium),
          ),
        ),
      ),
    );
  }
}

/// One button of [AdmBulkBar]; [strong]: the white one.
class AdmBulkAction {
  const AdmBulkAction({required this.label, required this.icon, required this.onTap, this.strong = false});

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool strong;
}

/// What to do with the ticked rows: the dark band over the table.
class AdmBulkBar extends StatelessWidget {
  const AdmBulkBar({super.key, required this.count, required this.onClear, required this.actions});

  final int count;
  final VoidCallback onClear;
  final List<AdmBulkAction> actions;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget button(AdmBulkAction a) {
      final radius = BorderRadius.circular(AppRadius.pill);
      final ink = a.strong ? AppAreaScope.of(context).ink : c.onHero;
      return Semantics(
        button: true,
        child: Material(
          color: a.strong ? c.cardBg : c.heroGlass,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: a.strong ? BorderSide.none : BorderSide(color: c.onHero.withValues(alpha: .24), width: AppBorder.hairline),
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: a.onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.sm),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: StuHome.cardInnerGap),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(a.icon, size: AppIconSize.sm, color: ink),
                  AppSpace.gapXs,
                  Flexible(child: Text(a.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w700))),
                ]),
              ),
            ),
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.tile),
      child: AppHeroSurface(
        shapes: false,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: StuHome.cardInnerGap, vertical: AppSpace.xs),
          child: Wrap(
            spacing: AppSpace.xs,
            runSpacing: AppSpace.xs,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                button: true,
                label: 'ad6_unpick'.tr,
                child: InkWell(
                  onTap: onClear,
                  borderRadius: BorderRadius.circular(AppRadius.chip),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.sm),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const AdmCheckBox(value: true, onDark: true),
                      AppSpace.gapSm,
                      Text('ad6_picked'.tr.replaceAll('{n}', appNumber(count)), style: AppType.bodyStrong(context).copyWith(color: c.onHero)),
                    ]),
                  ),
                ),
              ),
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [for (final a in actions) button(a)]),
            ],
          ),
        ),
      ),
    );
  }
}

/// The list's pages: what is shown of how many, and numbered buttons.
class AdmPager extends StatelessWidget {
  const AdmPager({super.key, required this.page, required this.pages, required this.total, required this.size, required this.onPage});

  /// 1-based.
  final int page, pages;
  final int total, size;
  final ValueChanged<int> onPage;

  /// The pages drawn: the first ones around [page], the last one, 0 for the dots between them.
  static List<int> numbers(int page, int pages, {int around = 3}) {
    if (pages <= around + 2) return [for (var i = 1; i <= pages; i++) i];
    final start = (page - 1).clamp(1, pages - around);
    final near = [for (var i = start; i < start + around; i++) i];
    return [if (near.first > 1) ...[1, if (near.first > 2) 0], ...near, if (near.last < pages) ...[if (near.last < pages - 1) 0, pages]];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final from = total == 0 ? 0 : (page - 1) * size + 1;
    final to = (page * size).clamp(0, total);
    final phone = MediaQuery.sizeOf(context).width < AppWidth.strip;
    Widget box({required Widget child, required String label, VoidCallback? onTap, bool on = false}) => Semantics(
          button: true,
          selected: on,
          enabled: onTap != null || on,
          label: label,
          excludeSemantics: true,
          onTap: onTap,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.chip),
            child: SizedBox(
              width: AppTouch.min,
              height: AppTouch.min,
              child: Center(
                child: Container(
                  width: AppSpace.xl + AppSpace.hair,
                  height: AppSpace.xl + AppSpace.hair,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: on ? AppAreaScope.of(context).mark : c.cardBg,
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                    border: on ? null : Border.all(color: c.kit.line, width: AppBorder.strong),
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        );
    final summary = AdmCount('ad6_showing'.tr.replaceAll('{a}', '$from').replaceAll('{b}', '$to').replaceAll('{n}', appNumber(total)));
    if (pages <= 1) return Padding(padding: const EdgeInsets.only(top: AppSpace.xs), child: summary);
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpace.sm,
      children: [
        summary,
        Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
          box(
            label: 'ad6_prev'.tr,
            onTap: page > 1 ? () => onPage(page - 1) : null,
            child: Icon(Icons.chevron_left_rounded, size: AppIconSize.sm, color: page > 1 ? c.textDark : c.textLight),
          ),
          for (final n in numbers(page, pages, around: phone ? 1 : 3))
            if (n == 0)
              ExcludeSemantics(child: Text('…', style: AppType.label(context)))
            else
              box(
                label: '${'ad6_page'.tr} $n',
                on: n == page,
                onTap: n == page ? null : () => onPage(n),
                child: Text(appNumber(n),
                    style: AppType.label(context).copyWith(color: n == page ? c.onHero : c.textDark, fontWeight: FontWeight.w700)),
              ),
          box(
            label: 'ad6_next'.tr,
            onTap: page < pages ? () => onPage(page + 1) : null,
            child: Icon(Icons.chevron_right_rounded, size: AppIconSize.sm, color: page < pages ? c.textDark : c.textLight),
          ),
        ]),
      ],
    );
  }
}

/// The active filters and the result count under the toolbar (`.ad-fcs`); a phone puts the count under the chips.
class AdmFilterLine extends StatelessWidget {
  const AdmFilterLine({super.key, required this.chips, required this.count, this.tooltip});

  final Widget chips;
  final String count;

  /// A second figure of the same list, on the count's hover (long press on a phone).
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    Widget n = AdmCount(count);
    if (tooltip != null) n = Tooltip(message: appDigits(tooltip!), child: n);
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth < AppWidth.strip
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [chips, n])
          : Row(children: [Expanded(child: chips), AppSpace.gapXs, n]),
    );
  }
}

/// A course's book cover (`.ac-cv`): its picture, or a gradient of its own with a darker spine.
class AdmBook extends StatelessWidget {
  const AdmBook({super.key, required this.seed, this.url, this.height = AppTouch.min - AppSpace.xxs});

  final int seed;
  final String? url;
  final double height;

  static (Color, Color) colorsOf(BuildContext context, int seed) {
    final kit = context.colors.kit;
    final tones = [kit.hotTone, kit.accent(AppAccent.grape), kit.accent(AppAccent.sky), kit.ok, kit.primaryTone, kit.accent(AppAccent.sun), kit.accent(AppAccent.mint), kit.error];
    final t = tones[seed.abs() % tones.length];
    return (Color.alphaBlend(context.colors.onHero.withValues(alpha: .22), t.color), t.color);
  }

  @override
  Widget build(BuildContext context) {
    final (from, to) = colorsOf(context, seed);
    final fore = height / 5;
    final spine = BorderRadiusDirectional.horizontal(start: Radius.circular(fore), end: const Radius.circular(AppSpace.xxs));
    final u = url;
    return ExcludeSemantics(
      child: Container(
        width: height * 36 / 44,
        height: height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [from, to]),
          borderRadius: spine.resolve(Directionality.of(context)),
          boxShadow: AppElevation.of(context, 1),
        ),
        child: Stack(fit: StackFit.expand, children: [
          if (u != null && u.isNotEmpty) AppNetworkImage(url: u, fit: BoxFit.cover),
          PositionedDirectional(
            start: 0,
            top: 0,
            bottom: 0,
            width: AppSpace.xxs + AppSpace.hair,
            child: ColoredBox(color: Theme.of(context).colorScheme.scrim.withValues(alpha: .2)),
          ),
        ]),
      ),
    );
  }
}

/// A row's three dots.
class AdmRowMenu extends StatelessWidget {
  const AdmRowMenu({super.key, required this.items});

  final List<AdmMenuItem> items;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PopupMenuButton<VoidCallback>(
      tooltip: 'ad6_more'.tr,
      onSelected: (f) => f(),
      color: c.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.tile)),
      icon: Icon(Icons.more_vert_rounded, size: AppIconSize.md, color: c.textMedium),
      itemBuilder: (_) => [
        for (final i in items)
          PopupMenuItem<VoidCallback>(
            value: i.onTap,
            enabled: i.onTap != null,
            child: Row(children: [
              Icon(i.icon, size: AppIconSize.md, color: c.textMedium),
              AppSpace.gapSm,
              Flexible(child: Text(i.label, style: AppType.row(context))),
            ]),
          ),
      ],
    );
  }
}

/// The result count of a list.
class AdmCount extends StatelessWidget {
  const AdmCount(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(appDigits(text), style: AppType.label(context).copyWith(color: context.colors.textMedium, fontWeight: FontWeight.w600));
}
