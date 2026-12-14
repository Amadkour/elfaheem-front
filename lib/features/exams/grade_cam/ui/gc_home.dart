// Grade Cam: the landing of one mode. One big primary ("Start a new session"), the unfinished session as a big card
// to resume, and the past sessions below. Values in, callbacks out; the caller loads the sessions.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

import '../grade_cam_session.dart' show GcMode;
import 'gc_common.dart';

/// What the home shows of one saved session.
class GcSessionSummary {
  const GcSessionSummary({required this.id, required this.title, required this.mode, required this.covers, required this.clean, required this.review, required this.updatedAt});
  final String id;
  final String title;
  final GcMode mode;
  final int covers, clean, review;

  /// UTC.
  final DateTime updatedAt;
}

class GcHomeBody extends StatelessWidget {
  const GcHomeBody({super.key, required this.mode, this.unfinished, this.past = const [], required this.onStart, required this.onResume, required this.onOpenPast});

  final GcMode mode;
  final GcSessionSummary? unfinished;
  final List<GcSessionSummary> past;
  final VoidCallback onStart;
  final ValueChanged<GcSessionSummary> onResume;
  final ValueChanged<GcSessionSummary> onOpenPast;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final u = unfinished;
    final entry = mode == GcMode.entry;
    return SingleChildScrollView(
      child: AppWidthBox(
        width: AppWidth.form,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(
              entry
                  ? t('صوّر غلاف كل ورقة وسأقرأ الدرجات وأراجع الجمع.', 'Photograph each cover; I read the marks and check the sums.')
                  : t('ارفع الشيت ثم صوّر الأغلفة وسأقارن الدرجات.', 'Upload the sheet, then photograph the covers; I compare the marks.'),
              style: AppType.body(context).copyWith(color: c.textMedium),
            ),
            AppSpace.gapMd,
            AppButton.primary(
              key: const ValueKey('gc.home.start'),
              label: t('ابدأ جلسة جديدة', 'Start a new session'),
              icon: entry ? Icons.edit_note_rounded : Icons.fact_check_outlined,
              size: AppButtonSize.lg,
              expand: true,
              onPressed: onStart,
            ),
            if (u != null) ...[
              AppSpace.gapLg,
              AppSectionTitle(t('جلسة لم تكتمل', 'Unfinished session')),
              AppCard(
                key: const ValueKey('gc.home.resume'),
                highlight: true,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(u.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.textDark)),
                  AppSpace.gapXs,
                  Text('${gcModeLabel(u.mode)}${t('، ', ', ')}${gcDateTime(u.updatedAt)}', style: AppType.meta(context).copyWith(color: c.textMedium)),
                  AppSpace.gapXs,
                  Text(gcCounterText(u.covers, u.clean, u.review), style: AppType.row(context).copyWith(color: c.textDark)),
                  AppSpace.gapSm,
                  AppButton.secondary(key: const ValueKey('gc.home.resume.go'), label: t('أكمل الجلسة', 'Resume the session'), size: AppButtonSize.lg, expand: true, onPressed: () => onResume(u)),
                ]),
              ),
            ],
            if (past.isNotEmpty) ...[
              AppSpace.gapLg,
              AppSectionTitle(t('جلسات سابقة', 'Past sessions')),
              for (final s in past)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.xs),
                  child: AppCard(
                    key: ValueKey('gc.home.past.${s.id}'),
                    onTap: () => onOpenPast(s),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(s.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark)),
                          AppSpace.gapXs,
                          Text('${gcModeLabel(s.mode)}${t('، ', ', ')}${gcDateTime(s.updatedAt)}', style: AppType.meta(context).copyWith(color: c.textMedium)),
                          Text(gcCounterText(s.covers, s.clean, s.review), style: AppType.meta(context).copyWith(color: c.textMedium)),
                        ]),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ]),
                  ),
                ),
            ],
          ]),
        ),
      ),
    );
  }
}
