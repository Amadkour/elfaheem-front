// Grade Cam: the end of a session. The counts, then (review mode) what changed, which covers have errors and which
// codes of the sheet were never scanned; then Export sheet, Export report and Finish. Long lists show their first
// rows and "and N more".
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

import '../grade_cam_session.dart' show GcMode;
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
            if (lines.length > _shown) Text(t('و ${appNumber(lines.length - _shown)} أخرى', 'and ${appNumber(lines.length - _shown)} more'), style: AppType.meta(context).copyWith(color: c.textMedium)),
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
            Text(t('انتهت الجلسة', 'Session summary'), style: AppType.headline(context).copyWith(color: c.textDark)),
            AppSpace.gapSm,
            Row(children: [
              Expanded(child: AppStatTile(icon: Icons.layers_outlined, label: t('الأوراق', 'Covers'), value: appNumber(covers))),
              AppSpace.gapXs,
              Expanded(child: AppStatTile(icon: Icons.check_circle_outline, label: t('سليمة', 'Clean'), value: appNumber(clean))),
              AppSpace.gapXs,
              Expanded(child: AppStatTile(icon: Icons.visibility_outlined, label: t('تحتاج مراجعة', 'Need a look'), value: appNumber(review))),
            ]),
            if (!entry) ...[
              list(
                t('تغييرات تمت', 'Changes made'),
                [for (final x in changes) '${appDigits(x.code)} · ${x.field}: ${x.oldValue ?? '—'} ← ${x.newValue ?? '—'}'],
                AppTone.info,
              ),
              list(
                t('أوراق بها أخطاء', 'Covers with errors'),
                [for (final x in coverErrors) '${appDigits(x.code)} · ${x.problem}'],
                AppTone.danger,
              ),
              list(t('أرقام جلوس لم تُصوَّر', 'Seat numbers never scanned'), [for (final x in neverScanned) appDigits(x)], AppTone.warning),
            ],
            AppSpace.gapLg,
            AppButton.secondary(
              key: const ValueKey('gc.finish.sheet'),
              label: entry ? t('تصدير الشيت (xlsx)', 'Export the sheet (xlsx)') : t('تصدير الشيت بصيغته الأصلية', 'Export the sheet in its original format'),
              icon: Icons.table_chart_outlined,
              size: AppButtonSize.lg,
              expand: true,
              onPressed: onExportSheet,
            ),
            AppSpace.gapXs,
            AppButton.secondary(key: const ValueKey('gc.finish.report'), label: t('تصدير التقرير', 'Export the report'), icon: Icons.description_outlined, size: AppButtonSize.lg, expand: true, onPressed: onExportReport),
            AppSpace.gapSm,
            AppButton.primary(key: const ValueKey('gc.finish.done'), label: t('إنهاء الجلسة', 'Finish the session'), icon: Icons.check_rounded, size: AppButtonSize.lg, expand: true, onPressed: onFinish),
          ]),
        ),
      ),
    );
  }
}
