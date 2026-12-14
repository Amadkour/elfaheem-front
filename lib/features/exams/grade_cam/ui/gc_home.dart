// Grade Cam: the landing of one mode. One big primary ("Start a new session"), the unfinished session as a big card
// to resume, and the past sessions below. Values in, callbacks out; the caller loads the sessions.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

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
                  ? 'gc_home_photograph_each_cover_i_read'.tr
                  : 'gc_home_upload_the_sheet_then_photograph'.tr,
              style: AppType.body(context).copyWith(color: c.textMedium),
            ),
            AppSpace.gapMd,
            AppButton.primary(
              key: const ValueKey('gc.home.start'),
              label: 'gc_home_start_a_new_session'.tr,
              icon: entry ? Icons.edit_note_rounded : Icons.fact_check_outlined,
              size: AppButtonSize.lg,
              expand: true,
              onPressed: onStart,
            ),
            if (u != null) ...[
              AppSpace.gapLg,
              AppSectionTitle('gc_home_unfinished_session'.tr),
              AppCard(
                key: const ValueKey('gc.home.resume'),
                highlight: true,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(u.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.textDark)),
                  AppSpace.gapXs,
                  Text('${gcModeLabel(u.mode)}${'gc_camera_chrome_text'.tr}${gcDateTime(u.updatedAt)}', style: AppType.meta(context).copyWith(color: c.textMedium)),
                  AppSpace.gapXs,
                  Text(gcCounterText(u.covers, u.clean, u.review), style: AppType.row(context).copyWith(color: c.textDark)),
                  AppSpace.gapSm,
                  AppButton.secondary(key: const ValueKey('gc.home.resume.go'), label: 'gc_home_resume_the_session'.tr, size: AppButtonSize.lg, expand: true, onPressed: () => onResume(u)),
                ]),
              ),
            ],
            if (past.isNotEmpty) ...[
              AppSpace.gapLg,
              AppSectionTitle('gc_home_past_sessions'.tr),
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
                          Text('${gcModeLabel(s.mode)}${'gc_camera_chrome_text'.tr}${gcDateTime(s.updatedAt)}', style: AppType.meta(context).copyWith(color: c.textMedium)),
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
