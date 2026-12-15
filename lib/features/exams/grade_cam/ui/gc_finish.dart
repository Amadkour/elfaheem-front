// Grade Cam: the end of a session. The counts, then (review mode) what changed, which covers have errors and which
// codes of the sheet were never scanned; then Export sheet, Export report and Finish. Long lists show their first
// rows and "and N more".
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../grade_cam_session.dart' show GcMode;
import 'gc_common.dart' show gcFieldName, gcValueText;
import '../grade_cam_sheet.dart' show GcReportChange, GcReportCoverError;

class GcFinishBody extends StatelessWidget {
  const GcFinishBody({
    super.key,
    required this.mode,
    required this.covers,
    required this.clean,
    required this.review,
    this.changes = const [],
    this.coverErrors = const [],
    this.neverScanned = const [],
    required this.onExportSheet,
    required this.onExportReport,
    required this.onFinish,
  });

  final GcMode mode;
  final int covers, clean, review;
  final List<GcReportChange> changes;
  final List<GcReportCoverError> coverErrors;
  final List<String> neverScanned;
  final VoidCallback onExportSheet, onExportReport, onFinish;

  static const int _shown = 8;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final entry = mode == GcMode.entry;
    Widget list(String title, List<String> lines, AppTone tone) {
      if (lines.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: AppSpace.md),
        child: AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(title, style: AppType.section(context).copyWith(color: c.textDark))),
              AppStatusBadge(label: appNumber(lines.length), tone: tone, dense: true),
            ]),
            AppSpace.gapXs,
            for (final l in lines.take(_shown)) Padding(padding: const EdgeInsets.only(bottom: AppSpace.xxs), child: Text(l, style: AppType.body(context).copyWith(color: c.textDark))),
            if (lines.length > _shown) Text('gc_finish_and_lines_more'.tr.replaceAll('{lines}', '${appNumber(lines.length - _shown)}'), style: AppType.meta(context).copyWith(color: c.textMedium)),
          ]),
        ),
      );
    }

    return SingleChildScrollView(
      child: AppWidthBox(
        width: AppWidth.form,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('gc_finish_session_summary'.tr, style: AppType.headline(context).copyWith(color: c.textDark)),
            AppSpace.gapSm,
            Row(children: [
              Expanded(child: _FinishStat(icon: Icons.layers_outlined, label: 'gc_screens_covers'.tr, value: appNumber(covers))),
              AppSpace.gapXs,
              Expanded(child: _FinishStat(icon: Icons.check_circle_outline, label: 'gc_common_clean'.tr, value: appNumber(clean))),
              AppSpace.gapXs,
              Expanded(child: _FinishStat(icon: Icons.visibility_outlined, label: 'gc_finish_need_a_look'.tr, value: appNumber(review))),
            ]),
            if (!entry) ...[
              list(
                'gc_finish_changes_made'.tr,
                [
                  for (final x in changes)
                    'gc_finish_code_field_oldvalue_newvalue'.tr.replaceAll('{code}', '${appDigits(x.code)}').replaceAll('{field}', '${gcFieldName(x.field)}').replaceAll('{oldValue}', '${gcValueText(x.oldValue)}').replaceAll('{newValue}', '${gcValueText(x.newValue)}'),
                ],
                AppTone.info,
              ),
              list(
                'gc_finish_covers_with_errors'.tr,
                [for (final x in coverErrors) '${appDigits(x.code)}: ${x.problem}'],
                AppTone.danger,
              ),
              list('gc_finish_seat_numbers_never_scanned'.tr, [for (final x in neverScanned) appDigits(x)], AppTone.warning),
            ],
            AppSpace.gapLg,
            AppButton.secondary(
              key: const ValueKey('gc.finish.sheet'),
              label: entry ? 'gc_finish_export_the_sheet_xlsx'.tr : 'gc_finish_export_the_sheet_in_its'.tr,
              icon: Icons.table_chart_outlined,
              size: AppButtonSize.lg,
              expand: true,
              onPressed: onExportSheet,
            ),
            AppSpace.gapXs,
            AppButton.secondary(key: const ValueKey('gc.finish.report'), label: 'gc_finish_export_the_report'.tr, icon: Icons.description_outlined, size: AppButtonSize.lg, expand: true, onPressed: onExportReport),
            AppSpace.gapSm,
            AppButton.primary(key: const ValueKey('gc.finish.done'), label: 'gc_finish_finish_the_session'.tr, icon: Icons.check_rounded, size: AppButtonSize.lg, expand: true, onPressed: onFinish),
          ]),
        ),
      ),
    );
  }
}

/// A stat laid out vertically (icon, number, label) so a full label fits in a third of a 320 px screen.
class _FinishStat extends StatelessWidget {
  const _FinishStat({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label, value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.sm),
      decoration: BoxDecoration(
        color: c.cardBg2,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.cardEdge, width: AppBorder.hairline),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: AppIconSize.lg, color: c.primary),
        AppSpace.gapXs,
        FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: AppType.figure(context).copyWith(color: c.textDark))),
        Text(label, textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: c.textMedium)),
      ]),
    );
  }
}
