// Grade Cam review: which column of the uploaded sheet is what. The sheet's headers with its first three rows as a
// preview, and four dropdowns (seat number / written / coursework / total) filled from the guess. A column cannot be
// picked twice (a picked one leaves the other lists); Confirm needs the code and at least one mark column.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

import '../grade_cam_sheet.dart' show GcColumnMap;

class GcColumnMappingBody extends StatefulWidget {
  const GcColumnMappingBody({super.key, required this.headers, required this.previewRows, required this.guess, this.duplicateCodes = const [], required this.onConfirm});

  final List<String> headers;

  /// The first rows of the sheet (three are shown), cell text by column.
  final List<List<String>> previewRows;
  final GcColumnMap guess;

  /// Codes the sheet holds more than once.
  final List<String> duplicateCodes;
  final ValueChanged<GcColumnMap> onConfirm;

  @override
  State<GcColumnMappingBody> createState() => _GcColumnMappingBodyState();
}

class _GcColumnMappingBodyState extends State<GcColumnMappingBody> {
  late int? _code = widget.guess.code, _written = widget.guess.written, _coursework = widget.guess.coursework, _total = widget.guess.total;

  bool get _ready => _code != null && (_written != null || _coursework != null || _total != null);

  String _head(int i) {
    final h = widget.headers[i].trim();
    return h.isEmpty ? t('عمود ${appNumber(i + 1)}', 'Column ${appNumber(i + 1)}') : h;
  }

  Widget _pick(String key, String label, int? value, ValueChanged<int?> set, {required Set<int> others, bool optional = true}) {
    return AppDropdown<int?>(
      key: ValueKey(key),
      value: value,
      decoration: InputDecoration(labelText: label),
      items: [
        if (optional) DropdownMenuItem<int?>(value: null, child: Text(t('— لا يوجد —', '— none —'))),
        for (var i = 0; i < widget.headers.length; i++)
          if (!others.contains(i)) DropdownMenuItem<int?>(value: i, child: Text(_head(i), maxLines: 1, overflow: TextOverflow.ellipsis)),
      ],
      onChanged: (v) => setState(() => set(v)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Set<int> used(int? self) => {for (final x in [_code, _written, _coursework, _total]) ?x}..remove(self);
    final rows = widget.previewRows.take(3).toList();
    final dups = widget.duplicateCodes;
    return SingleChildScrollView(
      child: AppWidthBox(
        width: AppWidth.form,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t('حدّد أعمدة الشيت', 'Match the sheet\'s columns'), style: AppType.headline(context).copyWith(color: c.textDark)),
            AppSpace.gapSm,
            AppHScroll(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _PreviewRow([for (var i = 0; i < widget.headers.length; i++) _head(i)], head: true),
                for (final r in rows) _PreviewRow(r),
              ]),
            ),
            AppSpace.gapMd,
            _pick('gc.map.code', t('رقم الجلوس', 'Seat number'), _code, (v) => _code = v, others: used(_code), optional: false),
            AppSpace.gapSm,
            _pick('gc.map.written', t('التحريري', 'Written'), _written, (v) => _written = v, others: used(_written)),
            AppSpace.gapSm,
            _pick('gc.map.coursework', t('أعمال السنة', 'Coursework'), _coursework, (v) => _coursework = v, others: used(_coursework)),
            AppSpace.gapSm,
            _pick('gc.map.total', t('المجموع', 'Total'), _total, (v) => _total = v, others: used(_total)),
            if (dups.isNotEmpty) ...[
              AppSpace.gapSm,
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.warning_amber_rounded, color: c.warning, size: AppIconSize.md),
                AppSpace.gapXs,
                Expanded(
                  child: Text(
                    key: const ValueKey('gc.map.dups'),
                    t('أرقام جلوس مكرّرة في الشيت: ${dups.take(5).map(appDigits).join('، ')}${dups.length > 5 ? ' …' : ''}',
                        'Seat numbers repeated in the sheet: ${dups.take(5).map(appDigits).join(', ')}${dups.length > 5 ? ' …' : ''}'),
                    style: AppType.meta(context).copyWith(color: c.warning),
                  ),
                ),
              ]),
            ],
            AppSpace.gapMd,
            AppButton.primary(
              key: const ValueKey('gc.map.confirm'),
              label: t('تأكيد', 'Confirm'),
              size: AppButtonSize.lg,
              expand: true,
              onPressed: _ready ? () => widget.onConfirm(GcColumnMap(code: _code, written: _written, coursework: _coursework, total: _total, name: widget.guess.name, confidence: widget.guess.confidence)) : null,
            ),
          ]),
        ),
      ),
    );
  }
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow(this.cells, {this.head = false});
  final List<String> cells;
  final bool head;

  static const double _cell = 96;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(children: [
      for (final x in cells)
        Container(
          width: _cell,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
          decoration: BoxDecoration(color: head ? c.cardBg2 : null, border: Border(bottom: BorderSide(color: c.cardEdge, width: AppBorder.hairline))),
          child: Text(x, maxLines: 1, overflow: TextOverflow.ellipsis, style: (head ? AppType.label(context) : AppType.meta(context)).copyWith(color: c.textDark)),
        ),
    ]);
  }
}
