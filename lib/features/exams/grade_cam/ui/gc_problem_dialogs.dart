// Grade Cam: the sheets that ask a person one thing at a time. Each is a plain-value body (callbacks out, nothing
// else) plus a `showGc…` function that opens it with the kit's showAppSheet and returns the person's choice.
//   a  GcNeedsLookBody       the cropped cell(s), what was read as chips, the big keypad, Confirm
//   b  GcArithErrorBody      "the questions add up to 41 but the written box says 40" → misread / error on the cover
//   c  GcMismatchBody        review: the cover and the sheet disagree → use the sheet / use the cover / misread
//   d  GcCodeNotFoundBody    review: the seat number is not in the sheet → a suggestion, Add, Ignore
//   e  GcDuplicateBody       this cover was already scanned → open the earlier one / ignore / replace
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../grade_cam_rules.dart';
import 'gc_common.dart';

// ── the cell editor: crop, chips, keypad ────────────────────────────────────────────────────────────────────────

/// One cell to correct: its crop, the candidates the reader gave and the best guess to start from.
class GcCellEditor extends StatefulWidget {
  const GcCellEditor({
    super.key,
    required this.label,
    this.crop,
    this.cands = const [],
    this.initial,
    this.halfMarks = false,
    this.maxValue,
    this.allowEmpty = false,
    required this.onSubmit,
    this.submitLabel,
  });

  final String label;
  final Uint8List? crop;
  final List<GcCand> cands;
  final num? initial;
  final bool halfMarks;

  /// The cell's largest possible value; a bigger one cannot be confirmed.
  final num? maxValue;

  /// Offers "the cell is empty" (null).
  final bool allowEmpty;
  final ValueChanged<num?> onSubmit;
  final String? submitLabel;

  @override
  State<GcCellEditor> createState() => _GcCellEditorState();
}

class _GcCellEditorState extends State<GcCellEditor> {
  late String _text = widget.initial == null ? '' : _plain(widget.initial!);

  static String _plain(num v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';

  num? get _value => _text.isEmpty || _text.endsWith('.') ? null : num.tryParse(_text);

  /// The reason the typed value cannot be used, or null.
  String? get _problem {
    final v = _value;
    if (v == null) return null;
    final u = gcUnits(v);
    if (u == null || (!widget.halfMarks && u.isOdd)) return 'gc_problem_dialogs_whole_marks_only'.tr;
    final max = widget.maxValue;
    if (max != null && v > max + 1e-9) return 'gc_problem_dialogs_above_the_maximum_max'.tr.replaceAll('{max}', '${gcMark(max)}');
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final problem = _problem;
    final ok = _value != null && problem == null;
    final shown = _text.isEmpty ? '—' : appDigits(_text.replaceAll('.', (AppConfig.lang == 'ar') ? '٫' : '.'));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(widget.label, style: AppType.section(context).copyWith(color: c.textDark)),
      AppSpace.gapXs,
      GcCrop(widget.crop, label: widget.label),
      if (widget.cands.where((k) => k.value != null).isNotEmpty) ...[
        AppSpace.gapSm,
        Text('gc_problem_dialogs_read_as'.tr, style: AppType.meta(context).copyWith(color: c.textMedium)),
        AppSpace.gapXs,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final k in widget.cands.where((k) => k.value != null))
            AppChip(
              key: ValueKey('gc.cand.${gcMark(k.value)}'),
              label: gcMark(k.value),
              selected: _value != null && gcUnits(_value!) == gcUnits(k.value!),
              onTap: () => setState(() => _text = _plain(k.value!)),
            ),
        ]),
      ],
      AppSpace.gapSm,
      Container(
        key: const ValueKey('gc.entry'),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        decoration: BoxDecoration(
          color: c.cardBg,
          borderRadius: BorderRadius.circular(AppRadius.control),
          border: Border.all(color: problem == null ? c.fieldEdge : c.danger, width: AppBorder.strong),
        ),
        child: Text(shown, style: AppType.display(context).copyWith(color: c.textDark)),
      ),
      if (problem != null) ...[
        AppSpace.gapXs,
        Text(problem, key: const ValueKey('gc.problem'), style: AppType.meta(context).copyWith(color: c.danger)),
      ],
      AppSpace.gapSm,
      GcKeypad(text: _text, allowDot: widget.halfMarks, onChanged: (s) => setState(() => _text = s)),
      AppSpace.gapXs,
      AppButton.primary(
        key: const ValueKey('gc.confirm'),
        label: widget.submitLabel ?? 'gc_screens_confirm'.tr,
        size: AppButtonSize.lg,
        expand: true,
        onPressed: ok ? () => widget.onSubmit(_value) : null,
      ),
      if (widget.allowEmpty) ...[
        AppSpace.gapXs,
        AppButton.ghost(key: const ValueKey('gc.empty'), label: 'gc_problem_dialogs_the_cell_is_empty'.tr, expand: true, onPressed: () => widget.onSubmit(null)),
      ],
    ]);
  }
}


// ── a. needs a look ─────────────────────────────────────────────────────────────────────────────────────────────

/// One cell that needs a look.
class GcLookItem {
  const GcLookItem({required this.cell, this.crop, this.cands = const [], this.initial, this.maxValue});
  final GcCell cell;
  final Uint8List? crop;
  final List<GcCand> cands;
  final num? initial;
  final num? maxValue;
}

/// Every cell of a cover that needs a look, one after the other ("2 of 3"); at the last one [onDone] gets the
/// typed values by cell.
class GcNeedsLookBody extends StatefulWidget {
  const GcNeedsLookBody({super.key, required this.items, required this.halfMarks, required this.onDone});
  final List<GcLookItem> items;
  final bool halfMarks;
  final ValueChanged<Map<GcCell, num?>> onDone;

  @override
  State<GcNeedsLookBody> createState() => _GcNeedsLookBodyState();
}

class _GcNeedsLookBodyState extends State<GcNeedsLookBody> {
  final Map<GcCell, num?> _done = {};
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (items.isEmpty) return const SizedBox.shrink();
    final it = items[_i];
    final last = _i == items.length - 1;
    return AppSheetContent(
      title: 'gc_problem_dialogs_check_this_cell'.tr,
      subtitle: items.length > 1 ? 'gc_problem_dialogs_i_of_items'.tr.replaceAll('{i}', '${appNumber(_i + 1)}').replaceAll('{items}', '${appNumber(items.length)}') : null,
      tone: AppTone.warning,
      icon: Icons.visibility_outlined,
      children: [
        GcCellEditor(
          key: ValueKey('gc.look.${it.cell.key}'),
          label: gcCellLabel(it.cell),
          crop: it.crop,
          cands: it.cands,
          initial: it.initial ?? it.cands.where((k) => k.value != null).firstOrNull?.value,
          halfMarks: widget.halfMarks,
          maxValue: it.maxValue,
          allowEmpty: it.cell.field == GcField.question || it.cell.field == GcField.totalBox,
          submitLabel: last ? 'gc_screens_confirm'.tr : 'gc_problem_dialogs_next'.tr,
          onSubmit: (v) {
            _done[it.cell] = v;
            if (last) {
              widget.onDone(Map.of(_done));
            } else {
              setState(() => _i++);
            }
          },
        ),
      ],
    );
  }
}

/// Opens [GcNeedsLookBody]; null when the person closed it.
Future<Map<GcCell, num?>?> showGcNeedsLook(BuildContext context, {required List<GcLookItem> items, required bool halfMarks, GcDiscardRequest? discard}) =>
    showAppSheet<Map<GcCell, num?>>(context, (ctx) => gcDiscardable(ctx, GcNeedsLookBody(items: items, halfMarks: halfMarks, onDone: (m) => Navigator.pop(ctx, m)), discard));

// ── b. arithmetic error ─────────────────────────────────────────────────────────────────────────────────────────

enum GcArithChoice { misread, coverError }

/// The sentence of a failed check: "the questions add up to 41 but the written box says 40".
String gcArithText(GcArithIssue i) {
  final comp = gcMark(i.computed), wr = i.written == -1 ? 'gc_problem_dialogs_empty'.tr : gcMark(i.written);
  return switch (i.check) {
    GcCheck.sumQuestions => 'gc_problem_dialogs_the_questions_add_up_to'.tr.replaceAll('{comp}', '$comp').replaceAll('{wr}', '$wr'),
    GcCheck.total => 'gc_problem_dialogs_written_coursework_comp_but_the'.tr.replaceAll('{comp}', '$comp').replaceAll('{wr}', '$wr'),
    GcCheck.boxTotal => 'gc_problem_dialogs_the_table_total_is_comp'.tr.replaceAll('{comp}', '$comp').replaceAll('{wr}', '$wr'),
    GcCheck.overMax => 'gc_problem_dialogs_the_value_wr_is_above'.tr.replaceAll('{wr}', '$wr').replaceAll('{comp}', '$comp'),
  };
}

class GcArithErrorBody extends StatelessWidget {
  const GcArithErrorBody({super.key, required this.issues, this.crops = const [], required this.onMisread, required this.onCoverError});

  final List<GcArithIssue> issues;
  final List<Uint8List> crops;

  /// "القراءة غلط": the person corrects the reading.
  final VoidCallback onMisread;

  /// "خطأ في الورقة": the cover is wrong; it goes to the errors list.
  final VoidCallback onCoverError;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppSheetContent(
      title: 'gc_problem_dialogs_the_arithmetic_does_not_match'.tr,
      tone: AppTone.danger,
      icon: Icons.calculate_outlined,
      children: [
        for (final i in issues) Padding(padding: const EdgeInsets.only(bottom: AppSpace.xs), child: Text(gcArithText(i), style: AppType.body(context).copyWith(color: c.textDark))),
        for (final b in crops) Padding(padding: const EdgeInsets.only(bottom: AppSpace.xs), child: GcCrop(b)),
        AppSpace.gapSm,
        AppButton.primary(key: const ValueKey('gc.arith.misread'), label: 'gc_problem_dialogs_the_reading_is_wrong'.tr, size: AppButtonSize.lg, expand: true, onPressed: onMisread),
        AppSpace.gapXs,
        AppButton.secondary(key: const ValueKey('gc.arith.cover'), label: 'gc_problem_dialogs_error_on_the_cover'.tr, size: AppButtonSize.lg, expand: true, onPressed: onCoverError),
      ],
    );
  }
}

Future<GcArithChoice?> showGcArithError(BuildContext context, {required List<GcArithIssue> issues, List<Uint8List> crops = const [], GcDiscardRequest? discard}) =>
    showAppSheet<GcArithChoice>(
        context,
        (ctx) => gcDiscardable(
            ctx, GcArithErrorBody(issues: issues, crops: crops, onMisread: () => Navigator.pop(ctx, GcArithChoice.misread), onCoverError: () => Navigator.pop(ctx, GcArithChoice.coverError)), discard));

// ── c. the mark differs from the sheet ──────────────────────────────────────────────────────────────────────────

enum GcMismatchChoice { useSheet, useCover, misread }

class GcMismatchBody extends StatelessWidget {
  const GcMismatchBody({super.key, required this.diff, this.crop, required this.onChoose});
  final GcMarkDiff diff;
  final Uint8List? crop;
  final ValueChanged<GcMismatchChoice> onChoose;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget fig(String label, String v) => Expanded(
          child: AppCard(
            child: Column(children: [
              Text(label, style: AppType.meta(context).copyWith(color: c.textMedium), textAlign: TextAlign.center),
              AppSpace.gapXs,
              Text(v, style: AppType.display(context).copyWith(color: c.textDark)),
            ]),
          ),
        );
    return AppSheetContent(
      title: 'gc_problem_dialogs_the_mark_differs_from_the'.tr,
      subtitle: gcMarkLabel(diff.mark),
      tone: AppTone.warning,
      icon: Icons.compare_arrows_rounded,
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          fig('gc_problem_dialogs_on_the_cover'.tr, gcMark(diff.cover)),
          AppSpace.gapSm,
          fig('gc_problem_dialogs_in_the_sheet'.tr, gcMark(diff.sheet)),
        ]),
        AppSpace.gapSm,
        GcCrop(crop),
        AppSpace.gapSm,
        AppButton.primary(key: const ValueKey('gc.mismatch.sheet'), label: 'gc_problem_dialogs_keep_the_sheet'.tr, size: AppButtonSize.lg, expand: true, onPressed: () => onChoose(GcMismatchChoice.useSheet)),
        AppSpace.gapXs,
        AppButton.secondary(key: const ValueKey('gc.mismatch.cover'), label: 'gc_problem_dialogs_use_the_cover'.tr, size: AppButtonSize.lg, expand: true, onPressed: () => onChoose(GcMismatchChoice.useCover)),
        AppSpace.gapXs,
        AppButton.link(key: const ValueKey('gc.mismatch.misread'), label: 'gc_problem_dialogs_the_reading_is_wrong'.tr, expand: true, onPressed: () => onChoose(GcMismatchChoice.misread)),
      ],
    );
  }
}

Future<GcMismatchChoice?> showGcMismatch(BuildContext context, {required GcMarkDiff diff, Uint8List? crop, GcDiscardRequest? discard}) =>
    showAppSheet<GcMismatchChoice>(context, (ctx) => gcDiscardable(ctx, GcMismatchBody(diff: diff, crop: crop, onChoose: (v) => Navigator.pop(ctx, v)), discard));

// ── d. the code is not in the sheet ─────────────────────────────────────────────────────────────────────────────

enum GcCodeAction { use, add, ignore }

class GcCodeChoice {
  const GcCodeChoice(this.action, [this.code]);
  final GcCodeAction action;

  /// The code to use (the read one, or the tapped suggestion).
  final String? code;
}

class GcCodeNotFoundBody extends StatelessWidget {
  const GcCodeNotFoundBody({super.key, required this.code, this.crop, this.suggestions = const [], required this.onChoose});
  final String code;
  final Uint8List? crop;
  final List<String> suggestions;
  final ValueChanged<GcCodeChoice> onChoose;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppSheetContent(
      title: 'gc_problem_dialogs_seat_number_not_in_the'.tr,
      tone: AppTone.warning,
      icon: Icons.person_search_outlined,
      children: [
        Center(child: Text(appDigits(code), key: const ValueKey('gc.code'), style: AppType.display(context).copyWith(color: c.textDark))),
        AppSpace.gapSm,
        GcCrop(crop, label: 'gc_problem_dialogs_seat_number_area'.tr),
        if (suggestions.isNotEmpty) ...[
          AppSpace.gapSm,
          Text('gc_problem_dialogs_did_you_mean'.tr, style: AppType.meta(context).copyWith(color: c.textMedium)),
          AppSpace.gapXs,
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final s in suggestions) AppChip(key: ValueKey('gc.suggest.$s'), label: appDigits(s), icon: Icons.touch_app_outlined, onTap: () => onChoose(GcCodeChoice(GcCodeAction.use, s))),
          ]),
        ],
        AppSpace.gapMd,
        AppButton.primary(key: const ValueKey('gc.code.add'), label: 'gc_problem_dialogs_add'.tr, size: AppButtonSize.lg, expand: true, onPressed: () => onChoose(GcCodeChoice(GcCodeAction.add, code))),
        AppSpace.gapXs,
        AppButton.secondary(key: const ValueKey('gc.code.ignore'), label: 'gc_problem_dialogs_ignore'.tr, size: AppButtonSize.lg, expand: true, onPressed: () => onChoose(const GcCodeChoice(GcCodeAction.ignore))),
      ],
    );
  }
}

Future<GcCodeChoice?> showGcCodeNotFound(BuildContext context, {required String code, Uint8List? crop, List<String> suggestions = const [], GcDiscardRequest? discard}) =>
    showAppSheet<GcCodeChoice>(context, (ctx) => gcDiscardable(ctx, GcCodeNotFoundBody(code: code, crop: crop, suggestions: suggestions, onChoose: (v) => Navigator.pop(ctx, v)), discard));

// ── e. duplicate ────────────────────────────────────────────────────────────────────────────────────────────────

enum GcDuplicateChoice { openEarlier, ignore, replace }

class GcDuplicateBody extends StatelessWidget {
  const GcDuplicateBody({super.key, required this.seat, required this.earlierSeq, required this.onChoose});
  final String seat;
  final int earlierSeq;
  final ValueChanged<GcDuplicateChoice> onChoose;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppSheetContent(
      title: 'gc_problem_dialogs_duplicate_cover'.tr,
      tone: AppTone.warning,
      icon: Icons.content_copy_outlined,
      children: [
        Text(
          'gc_problem_dialogs_this_cover_is_already_recorded'.tr.replaceAll('{seat}', '${appDigits(seat)}').replaceAll('{earlierSeq}', '${appNumber(earlierSeq)}'),
          key: const ValueKey('gc.dup.text'),
          style: AppType.body(context).copyWith(color: c.textDark),
        ),
        AppSpace.gapMd,
        AppButton.primary(key: const ValueKey('gc.dup.open'), label: 'gc_problem_dialogs_open_the_earlier_one'.tr, size: AppButtonSize.lg, expand: true, onPressed: () => onChoose(GcDuplicateChoice.openEarlier)),
        AppSpace.gapXs,
        AppButton.secondary(key: const ValueKey('gc.dup.ignore'), label: 'gc_problem_dialogs_ignore_this_scan'.tr, size: AppButtonSize.lg, expand: true, onPressed: () => onChoose(GcDuplicateChoice.ignore)),
        AppSpace.gapXs,
        AppButton.ghost(key: const ValueKey('gc.dup.replace'), label: 'gc_problem_dialogs_replace_the_earlier_one'.tr, size: AppButtonSize.lg, expand: true, onPressed: () => onChoose(GcDuplicateChoice.replace)),
      ],
    );
  }
}

Future<GcDuplicateChoice?> showGcDuplicate(BuildContext context, {required String seat, required int earlierSeq, GcDiscardRequest? discard}) =>
    showAppSheet<GcDuplicateChoice>(context, (ctx) => gcDiscardable(ctx, GcDuplicateBody(seat: seat, earlierSeq: earlierSeq, onChoose: (v) => Navigator.pop(ctx, v)), discard));
