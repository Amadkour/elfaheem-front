// The plain admin's export drawer (AdmData 050): the format as three file tiles, the report's design beside a live
// sheet of the first rows, the columns to pick and drag, "Export now" and "Save the design" at the foot.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/app_theme.dart' show AppTheme;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits, appNumber;
import 'package:flutter_education_app/design/app_kit.dart';

import '../../org/org_ui.dart' show hexColor;
import '../adm_frame.dart' show AdmLink, AdmPickBox;
import '../adm_table.dart' show AdmCheckBox;
import '../admin_datacenter_page.dart' show DataExportDesign;
import '../sup/sup_parts_d.dart' show SupBanner;

class AdmExportDesignBody extends StatelessWidget {
  const AdmExportDesignBody({super.key, required this.state, required this.onLogo, required this.onPreview, this.rows = const [], this.cell, this.total = 0});

  final DataExportDesign state;
  final VoidCallback onLogo;

  /// Draws the real first page on the server; its picture then replaces the sheet until something changes.
  final VoidCallback onPreview;

  /// The rows on the page behind the drawer, for the sheet.
  final List<Map<String, dynamic>> rows;
  final String Function(String column, dynamic value)? cell;
  final int total;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: state,
        builder: (context, _) => LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth >= AppWidth.strip + AppWidth.chip;
          final design = _design(context), preview = _preview(context);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            _head(context, 'ad6_exp_format'.tr),
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (i, f) in const ['xlsx', 'docx', 'pdf'].indexed) ...[
                  if (i > 0) AppSpace.gapXs,
                  Expanded(child: _FormatTile(format: f, selected: state.format == f, onTap: () => state.change(() => state.format = f))),
                ],
              ]),
            ),
            AppSpace.gapMd,
            if (wide)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: design), AppSpace.gapMd, Expanded(child: preview)])
            else ...[design, AppSpace.gapMd, preview],
          ]);
        }),
      );

  Widget _head(BuildContext context, String text, {Widget? end}) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.sm),
        child: Row(children: [
          Expanded(child: Text(text, style: AppType.label(context).copyWith(color: context.colors.textDark, fontWeight: FontWeight.w700))),
          ?end,
        ]),
      );

  Map<String, Color> _colors(BuildContext context) {
    final c = context.colors;
    return {
      '#${AppTheme.primaryHex}': c.primary,
      '#2563EB': hexColor('#2563EB', c.charcoal),
      '#7C3AED': c.purple,
      '#C98A3E': c.accent2,
      '#DC2626': c.danger,
      '#1F2430': hexColor('#1F2430', c.textDark),
    };
  }

  Widget _design(BuildContext context) {
    final c = context.colors;
    final s = state;
    final label = AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600);
    Widget field(TextEditingController ctl, String l) => AppField(controller: ctl, label: l, onChanged: (_) => s.change(() => s.preview = null));
    Widget pair(Widget a, Widget b) => LayoutBuilder(
        builder: (context, box) => box.maxWidth < AppWidth.chip * 2
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, b])
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), AppSpace.gapSm, Expanded(child: b)]));
    final turn = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text('ad6_exp_turn'.tr, style: label),
      AppSpace.gapXs,
      AppTabs(
        expand: true,
        items: [AppTabItem('ad6_exp_landscape'.tr), AppTabItem('ad6_exp_portrait'.tr)],
        index: s.orientation == 'portrait' ? 1 : 0,
        onChanged: (i) => s.change(() {
          s.orientation = i == 1 ? 'portrait' : 'landscape';
          s.preview = null;
        }),
      ),
    ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _head(context, 'ad6_exp_design'.tr),
      pair(field(s.title, 'a2f_design_t'.tr), field(s.subtitle, 'ad6_exp_subtitle'.tr)),
      pair(field(s.footer, 'a2f_design_footer'.tr), turn),
      AppSpace.gapXs,
      Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: AppSpace.sm, children: [
        Text('ad6_exp_colour'.tr, style: label),
        Wrap(children: [
          for (final e in _colors(context).entries)
            Semantics(
              button: true,
              selected: s.accent == e.key,
              label: '${'ad6_exp_colour'.tr} ${e.key}',
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => s.change(() {
                  s.accent = e.key;
                  s.preview = null;
                }),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.xxs),
                  child: Container(
                    width: AppSpace.lg + AppSpace.xxs,
                    height: AppSpace.lg + AppSpace.xxs,
                    padding: const EdgeInsets.all(AppSpace.xxs),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: s.accent == e.key ? e.value : c.kit.line, width: AppBorder.line),
                    ),
                    child: DecoratedBox(decoration: BoxDecoration(color: e.value, shape: BoxShape.circle)),
                  ),
                ),
              ),
            ),
        ]),
      ]),
      AppSwitchTile(
        title: 'ad6_exp_logo_date'.tr,
        value: s.showDate,
        onChanged: (v) => s.change(() {
          s.showDate = v;
          s.preview = null;
        }),
      ),
      Wrap(spacing: AppSpace.sm, children: [
        AdmLink(label: s.logo == null ? 'ad6_exp_logo_add'.tr : 'ad6_exp_logo_change'.tr, onTap: onLogo),
        if (s.logo != null)
          AdmLink(
            label: 'ad6_exp_logo_remove'.tr,
            onTap: () {
              s.preview = null;
              s.setLogo(null);
            },
          ),
      ]),
      Divider(height: AppSpace.lg, thickness: AppBorder.hairline, color: c.divider),
      Text.rich(
        TextSpan(children: [
          TextSpan(text: 'a2f_dc_columns'.tr, style: TextStyle(color: c.textDark, fontWeight: FontWeight.w700)),
          TextSpan(text: 'ad6_exp_drag'.tr),
        ]),
        style: AppType.label(context).copyWith(color: c.textMedium),
      ),
      AppSpace.gapSm,
      ReorderableListView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        onReorderItem: (a, b) => s.change(() {
          s.order.insert(b, s.order.removeAt(a));
          s.preview = null;
        }),
        children: [for (final (i, k) in s.order.indexed) _column(context, i, k)],
      ),
    ]);
  }

  Widget _column(BuildContext context, int i, String k) {
    final c = context.colors;
    final on = state.chosen.contains(k);
    return Padding(
      key: ValueKey(k),
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Semantics(
        checked: on,
        child: Material(
          color: c.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.tile),
            side: BorderSide(color: c.divider, width: AppBorder.strong),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => state.change(() {
              on ? state.chosen.remove(k) : state.chosen.add(k);
              state.preview = null;
            }),
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSpace.sm),
              child: Row(children: [
                ReorderableDragStartListener(
                  index: i,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.sm),
                    child: Icon(Icons.drag_indicator_rounded, size: AppIconSize.md, color: c.textLight),
                  ),
                ),
                Expanded(child: Text(state.label(k), style: AppType.row(context).copyWith(color: c.textDark))),
                AppSpace.gapXs,
                AdmCheckBox(value: on),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _preview(BuildContext context) {
    final s = state;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _head(context, 'ad6_exp_preview'.tr, end: s.busy ? null : AdmLink(label: 'ad6_exp_real'.tr, onTap: onPreview)),
      if (s.busy)
        const SizedBox(height: AppWidth.chip, child: AppListSkeleton())
      else if (s.preview != null)
        ClipRRect(borderRadius: BorderRadius.circular(AppRadius.tile), child: Image.memory(s.preview!, fit: BoxFit.contain))
      else
        _Sheet(state: s, accent: _colors(context)[s.accent] ?? context.colors.primary, rows: rows, cell: cell),
      AppSpace.gapSm,
      SupBanner(text: 'ad6_exp_all'.tr.replaceAll('{n}', appNumber(total))),
    ]);
  }
}

class _FormatTile extends StatelessWidget {
  const _FormatTile({required this.format, required this.selected, required this.onTap});

  final String format;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (mark, name, color) = switch (format) {
      'xlsx' => ('XLS', 'Excel', c.kit.ok.color),
      'docx' => ('DOC', 'Word', c.kit.accent(AppAccent.sky).color),
      _ => ('PDF', 'PDF', c.kit.error.color),
    };
    return Semantics(
      selected: selected,
      button: true,
      child: AdmPickBox(
        selected: selected,
        bar: false,
        onTap: onTap,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ExcludeSemantics(
            child: Container(
              width: AppTouch.min - AppSpace.xxs,
              height: AppTouch.min + AppSpace.xxs,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppSpace.xs)),
              child: FittedBox(child: Text(mark, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700))),
            ),
          ),
          AppSpace.gapXs,
          Text(name, maxLines: 1, style: AppType.bodyStrong(context)),
        ]),
      ),
    );
  }
}

/// The report's first page as it will look: its head in the chosen colour, the first columns and rows, the footer.
class _Sheet extends StatelessWidget {
  const _Sheet({required this.state, required this.accent, required this.rows, required this.cell});

  final DataExportDesign state;
  final Color accent;
  final List<Map<String, dynamic>> rows;
  final String Function(String, dynamic)? cell;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cols = [for (final k in state.order) if (state.chosen.contains(k)) k].take(3).toList();
    final sub = [state.subtitle.text.trim(), if (state.showDate) AppTime.date(DateTime.now().toUtc())].where((e) => e.isNotEmpty).join('، ');
    Widget line(List<String> cells, {bool head = false}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xs),
          decoration: BoxDecoration(
            color: head ? c.kit.well : null,
            border: head ? null : Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline)),
          ),
          child: Row(children: [
            for (final (i, t) in cells.indexed) ...[
              if (i > 0) AppSpace.gapXs,
              Expanded(
                child: Text(t,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.overline(context).copyWith(color: c.textDark, fontWeight: head ? FontWeight.w700 : FontWeight.w400)),
              ),
            ],
          ]),
        );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: c.cardBg, borderRadius: BorderRadius.circular(AppRadius.chip), boxShadow: AppElevation.of(context, 2)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Container(
          color: accent,
          padding: const EdgeInsets.all(AppSpace.sm),
          child: Row(children: [
            if (state.logo != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(AppSpace.xxs),
                child: Image.network(state.logo!,
                    width: AppSpace.lg, height: AppSpace.lg, fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox.shrink()),
              ),
              AppSpace.gapXs,
            ],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(state.title.text.trim().isEmpty ? '—' : state.title.text.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
                if (sub.isNotEmpty)
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.overline(context).copyWith(color: c.onHero)),
              ]),
            ),
          ]),
        ),
        line([for (final k in cols) state.label(k)], head: true),
        for (final r in rows.take(4)) line([for (final k in cols) appDigits(cell?.call(k, r[k]) ?? '${r[k] ?? ''}')]),
        Padding(
          padding: const EdgeInsets.all(AppSpace.sm),
          child: Row(children: [
            Expanded(
              child: Text(state.footer.text.trim(),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.overline(context).copyWith(color: c.textLight)),
            ),
            Text(appDigits('1'), style: AppType.overline(context).copyWith(color: c.textLight)),
          ]),
        ),
      ]),
    );
  }
}

/// A panel's two buttons at its foot: [main] takes the rest of the row; one under the other on a narrow one.
class AdmFootRow extends StatelessWidget {
  const AdmFootRow({super.key, required this.main, required this.other});

  final Widget main;
  final Widget Function(bool wide) other;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= MediaQuery.textScalerOf(context).scale(AppWidth.chip * 2);
        return wide
            ? Row(children: [Expanded(child: main), AppSpace.gapSm, other(true)])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [main, AppSpace.gapXs, other(false)]);
      });
}

/// The export drawer's foot: "Export now" and "Save the design".
class AdmExportFoot extends StatelessWidget {
  const AdmExportFoot({super.key, this.exporting = false, this.saving = false, required this.onExport, required this.onSave});

  final bool exporting, saving;
  final VoidCallback onExport, onSave;

  @override
  Widget build(BuildContext context) => AdmFootRow(
        main: AppButton.primary(
          label: 'ad6_exp_now'.tr,
          icon: Icons.file_download_outlined,
          expand: true,
          busy: exporting,
          onPressed: exporting || saving ? null : onExport,
        ),
        other: (wide) => AppButton.secondary(
          label: 'ad6_exp_save'.tr,
          expand: !wide,
          busy: saving,
          onPressed: exporting || saving ? null : onSave,
        ),
      );
}

/// A code to copy (a first password) in a dashed box.
class AdmCodeBox extends StatelessWidget {
  const AdmCodeBox({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return CustomPaint(
      foregroundPainter: _Dashes(c.kit.line),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
        decoration: BoxDecoration(color: c.kit.well, borderRadius: BorderRadius.circular(AppSpace.xs)),
        child: child,
      ),
    );
  }
}

class _Dashes extends CustomPainter {
  const _Dashes(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppBorder.hairline;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(AppSpace.xs)).deflate(AppBorder.hairline / 2));
    for (final m in path.computeMetrics()) {
      for (var at = 0.0; at < m.length; at += AppSpace.xs) {
        canvas.drawPath(m.extractPath(at, at + AppSpace.xxs), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.color != color;
}
