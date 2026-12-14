// Grade Cam: every scanned cover, and one cover opened. The list has filter chips by status (with counts) and rows
// that show seq, seat, the three marks and a status chip; it is a lazy list, so 500 covers cost nothing. The detail
// shows the photo, every cell (tap one to type the right value on the keypad), the status and the audit trail.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';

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
      return AppEmpty(icon: Icons.document_scanner_outlined, title: 'gc_covers_list_no_covers_yet'.tr, message: 'gc_covers_list_photograph_the_first_cover_and'.tr);
    }
    return AppWidthBox(
      width: AppWidth.content,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              AppChip(key: const ValueKey('gc.filter.all'), label: 'gc_covers_list_all'.tr, count: widget.covers.length, selected: _filter == null, onTap: () => setState(() => _filter = null)),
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
                          '${appNumber(x.seq)}${'gc_camera_chrome_text'.tr}${'gc_camera_chrome_seat'.tr} ${x.seat == null ? '—' : appDigits(x.seat!)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.row(context).copyWith(color: c.textDark),
                        ),
                      ),
                      GcStatusChip(x.status),
                    ]),
                    AppSpace.gapXs,
                    Text(
                      '${'gc_covers_list_written'.tr} ${gcMark(x.written)}${'gc_camera_chrome_text'.tr}${'gc_covers_list_work'.tr} ${gcMark(x.coursework)}${'gc_camera_chrome_text'.tr}${'gc_covers_list_total'.tr} ${gcMark(x.total)}',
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
    'scan' => 'gc_covers_list_scanned_the_cover'.tr,
    'edit_cell' => 'gc_covers_list_changed_field_from_oldvalue_to'.tr.replaceAll('{field}', '${gcFieldName(e.field ?? '')}').replaceAll('{oldValue}', '${gcValueText(e.oldValue)}').replaceAll('{newValue}', '${gcValueText(e.newValue)}'),
    'set_status' => 'gc_covers_list_set_the_status_to_newvalue'.tr.replaceAll('{newValue}', '${e.newValue ?? ''}'),
    'set_seat' => 'gc_covers_list_changed_the_seat_from_oldvalue'.tr.replaceAll('{oldValue}', '${gcValueText(e.oldValue)}').replaceAll('{newValue}', '${gcValueText(e.newValue)}'),
    'add_to_sheet' => 'gc_covers_list_added_it_to_the_sheet'.tr,
    'apply_sheet_value' => 'gc_covers_list_kept_the_sheet_value'.tr,
    'ignore' => 'gc_covers_list_ignored_it'.tr,
    'undo' => 'gc_covers_list_undid_the_last_action'.tr,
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
              Expanded(child: Text('${'gc_screens_cover'.tr} ${appNumber(cover.seq)}${'gc_camera_chrome_text'.tr}${'gc_camera_chrome_seat'.tr} ${cover.seat == null ? '—' : appDigits(cover.seat!)}', style: AppType.headline(context).copyWith(color: c.textDark))),
              GcStatusChip(cover.status),
            ]),
            AppSpace.gapSm,
            GcCrop(photo, label: 'gc_covers_list_cover_photo'.tr),
            AppSpace.gapMd,
            Text('gc_covers_list_marks_tap_one_to_fix'.tr, style: AppType.section(context).copyWith(color: c.textDark)),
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
              decoration: InputDecoration(labelText: 'gc_covers_list_status'.tr),
              hint: Text(gcStatusLabel(cover.status)),
              items: [for (final s in _settable) DropdownMenuItem(value: s, child: Text(gcStatusLabel(s)))],
              onChanged: (s) {
                if (s != null) onSetStatus(s);
              },
            ),
            AppSpace.gapMd,
            Text('gc_covers_list_history'.tr, style: AppType.section(context).copyWith(color: c.textDark)),
            AppSpace.gapXs,
            if (audit.isEmpty)
              Text('gc_covers_list_no_changes'.tr, style: AppType.meta(context).copyWith(color: c.textMedium))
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
