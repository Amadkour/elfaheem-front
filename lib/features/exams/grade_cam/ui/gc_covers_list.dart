// Grade Cam: every scanned cover, and one cover opened. The list has filter chips by status (with counts) and rows
// that show seq, seat, the three marks and a status chip; it is a lazy list, so 500 covers cost nothing. The detail
// shows the photo, every cell (tap one to type the right value on the keypad), the status and the audit trail.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

import '../grade_cam_rules.dart';
import '../grade_cam_session.dart' show GcAuditEntry, GcCoverStatus;
import 'gc_common.dart';
import 'gc_problem_dialogs.dart';

/// One row of the list.
class GcCoverItem {
  const GcCoverItem({required this.id, required this.seq, this.seat, this.written, this.coursework, this.total, required this.status});
  final String id;
  final int seq;
  final String? seat;
  final num? written, coursework, total;
  final GcCoverStatus status;
}

class GcCoversListBody extends StatefulWidget {
  const GcCoversListBody({super.key, required this.covers, required this.onOpen, this.initialFilter});
  final List<GcCoverItem> covers;
  final ValueChanged<GcCoverItem> onOpen;
  final GcCoverStatus? initialFilter;

  @override
  State<GcCoversListBody> createState() => _GcCoversListBodyState();
}

class _GcCoversListBodyState extends State<GcCoversListBody> {
  late GcCoverStatus? _filter = widget.initialFilter;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final counts = <GcCoverStatus, int>{};
    for (final x in widget.covers) {
      counts[x.status] = (counts[x.status] ?? 0) + 1;
    }
    final shown = _filter == null ? widget.covers : [for (final x in widget.covers) if (x.status == _filter) x];
    if (widget.covers.isEmpty) {
      return AppEmpty(icon: Icons.document_scanner_outlined, title: t('لا أوراق بعد', 'No covers yet'), message: t('صوّر أول غلاف وسيظهر هنا.', 'Photograph the first cover and it appears here.'));
    }
    return AppWidthBox(
      width: AppWidth.content,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              AppChip(key: const ValueKey('gc.filter.all'), label: t('الكل', 'All'), count: widget.covers.length, selected: _filter == null, onTap: () => setState(() => _filter = null)),
              for (final s in GcCoverStatus.values)
                if ((counts[s] ?? 0) > 0) ...[
                  AppSpace.gapXs,
                  AppChip(key: ValueKey('gc.filter.${s.name}'), label: gcStatusLabel(s), count: counts[s], selected: _filter == s, onTap: () => setState(() => _filter = s)),
                ],
            ]),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: shown.length,
            itemBuilder: (context, i) {
              final x = shown[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: AppCard(
                  key: ValueKey('gc.cover.${x.id}'),
                  onTap: () => widget.onOpen(x),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Expanded(
                        child: Text(
                          '${appNumber(x.seq)}${t('، ', ', ')}${t('جلوس', 'Seat')} ${x.seat == null ? '—' : appDigits(x.seat!)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.row(context).copyWith(color: c.textDark),
                        ),
                      ),
                      GcStatusChip(x.status),
                    ]),
                    AppSpace.gapXs,
                    Text(
                      '${t('تحريري', 'Written')} ${gcMark(x.written)}${t('، ', ', ')}${t('أعمال', 'Work')} ${gcMark(x.coursework)}${t('، ', ', ')}${t('مجموع', 'Total')} ${gcMark(x.total)}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.meta(context).copyWith(color: c.textMedium),
                    ),
                  ]),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}

/// The words of an audit line: "who did what".
String gcAuditText(GcAuditEntry e) {
  final what = switch (e.action) {
    'scan' => t('صوّر الورقة', 'scanned the cover'),
    'edit_cell' => t('عدّل ${gcFieldName(e.field ?? '')} من ${gcValueText(e.oldValue)} إلى ${gcValueText(e.newValue)}', 'changed ${gcFieldName(e.field ?? '')} from ${gcValueText(e.oldValue)} to ${gcValueText(e.newValue)}'),
    'set_status' => t('غيّر الحالة إلى ${e.newValue ?? ''}', 'set the status to ${e.newValue ?? ''}'),
    'set_seat' => t('عدّل رقم الجلوس من ${gcValueText(e.oldValue)} إلى ${gcValueText(e.newValue)}', 'changed the seat from ${gcValueText(e.oldValue)} to ${gcValueText(e.newValue)}'),
    'add_to_sheet' => t('أضافها إلى الشيت', 'added it to the sheet'),
    'apply_sheet_value' => t('اعتمد قيمة الشيت', 'kept the sheet value'),
    'ignore' => t('تجاهلها', 'ignored it'),
    'undo' => t('تراجع', 'undid the last action'),
    _ => e.action,
  };
  return '${e.by.name} $what';
}

/// A cover opened: [values] by cell, the [setup] it was scanned with, the photo and crops (null = not kept).
class GcCoverDetailBody extends StatelessWidget {
  const GcCoverDetailBody({
    super.key,
    required this.cover,
    required this.setup,
    this.values,
    this.photo,
    this.crops = const {},
    this.audit = const [],
    required this.onEditCell,
    required this.onSetStatus,
  });

  final GcCoverItem cover;
  final GcSetup setup;
  final GcValues? values;
  final Uint8List? photo;

  /// Crop image by cell key (`q1`, `written`, …).
  final Map<String, Uint8List> crops;
  final List<GcAuditEntry> audit;
  final void Function(GcCell cell, num? value) onEditCell;
  final ValueChanged<GcCoverStatus> onSetStatus;

  static const _settable = [GcCoverStatus.clean, GcCoverStatus.corrected, GcCoverStatus.needsCorrection, GcCoverStatus.coverError, GcCoverStatus.ignored];

  Future<void> _edit(BuildContext context, GcCell cell) async {
    final cur = values?.valueOf(cell);
    num max() => switch (cell.field) {
          GcField.question => setup.maxOfQuestion(cell.index),
          GcField.written => setup.writtenMax,
          GcField.coursework => setup.courseworkMax,
          GcField.practical => setup.practicalMax,
          _ => setup.totalMax,
        };
    await showAppSheet<void>(
      context,
      (ctx) => AppSheetContent(
        title: gcCellLabel(cell),
        children: [
          GcCellEditor(
            label: gcCellLabel(cell),
            crop: crops[cell.key],
            initial: cur,
            halfMarks: setup.halfMarks,
            maxValue: max(),
            allowEmpty: true,
            onSubmit: (v) {
              Navigator.pop(ctx);
              onEditCell(cell, v);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final status = _settable.contains(cover.status) ? cover.status : null;
    return SingleChildScrollView(
      child: AppWidthBox(
        width: AppWidth.form,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text('${t('الورقة', 'Cover')} ${appNumber(cover.seq)}${t('، ', ', ')}${t('جلوس', 'Seat')} ${cover.seat == null ? '—' : appDigits(cover.seat!)}', style: AppType.headline(context).copyWith(color: c.textDark))),
              GcStatusChip(cover.status),
            ]),
            AppSpace.gapSm,
            GcCrop(photo, label: t('صورة الورقة', 'Cover photo')),
            AppSpace.gapMd,
            Text(t('الدرجات — اضغط خانة لتصحيحها', 'Marks — tap one to fix it'), style: AppType.section(context).copyWith(color: c.textDark)),
            AppSpace.gapXs,
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              for (final cell in gcCells(setup))
                SizedBox(
                  width: AppSpace.xxl * 3,
                  child: AppCard(
                    key: ValueKey('gc.cell.${cell.key}'),
                    onTap: () => _edit(context, cell),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(gcCellLabel(cell), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
                      Text(gcMark(values?.valueOf(cell)), style: AppType.figure(context).copyWith(color: c.textDark)),
                    ]),
                  ),
                ),
            ]),
            AppSpace.gapMd,
            AppDropdown<GcCoverStatus>(
              key: const ValueKey('gc.detail.status'),
              value: status,
              decoration: InputDecoration(labelText: t('الحالة', 'Status')),
              hint: Text(gcStatusLabel(cover.status)),
              items: [for (final s in _settable) DropdownMenuItem(value: s, child: Text(gcStatusLabel(s)))],
              onChanged: (s) {
                if (s != null) onSetStatus(s);
              },
            ),
            AppSpace.gapMd,
            Text(t('سجل التغييرات', 'History'), style: AppType.section(context).copyWith(color: c.textDark)),
            AppSpace.gapXs,
            if (audit.isEmpty)
              Text(t('لا تغييرات', 'No changes'), style: AppType.meta(context).copyWith(color: c.textMedium))
            else
              for (final a in audit)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.xs),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(gcAuditText(a), style: AppType.body(context).copyWith(color: c.textDark)),
                    Text(gcDateTime(a.at), style: AppType.meta(context).copyWith(color: c.textMedium)),
                  ]),
                ),
          ]),
        ),
      ),
    );
  }
}
