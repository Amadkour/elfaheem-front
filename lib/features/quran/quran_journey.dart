// lib/features/quran/quran_journey.dart — "Your journey with the Quran", the first block of the Quran home: the
// memorisation progress and today's reminder in ONE card, side by side on a wide window and stacked on a phone.
//
//   QuranJourneyCard     plain values: the progress (null = none yet, a guest or a failed call: a warm first step),
//                        the ayat due today, and the reminder as a bare HubReminderCard (null: the progress takes the
//                        whole width). One tap on the progress opens "My memorization"
//   QuranProgressPane    the progress part: a ring with the share of the mushaf, then three plain facts that the
//                        server sent (ayat memorised, due for review today, whole surahs)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppInkRing;
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/quran/quran_models.dart' show QuranProgress;

class QuranJourneyCard extends StatelessWidget {
  const QuranJourneyCard({super.key, this.progress, this.due = 0, this.loading = false, this.onProgress, this.reminder});

  final QuranProgress? progress;

  /// Ayat due for review today.
  final int due;

  /// The progress call is still on its way: bones instead of figures.
  final bool loading;
  final VoidCallback? onProgress;

  /// Today's reminder, drawn bare (HubReminderCard(bare: true)); null = no reminder today.
  final Widget? reminder;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pane = QuranProgressPane(progress: progress, due: due, loading: loading, onTap: onProgress);
    final r = reminder;
    return AppCard(
      key: const ValueKey('quran.journey'),
      child: LayoutBuilder(
        builder: (context, box) {
          final side = r != null && box.maxWidth >= Breakpoints.mobile;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'hub_q_tab_journey'.tr,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: StuHomeType.cardTitle(context).copyWith(color: c.textDark),
                ),
              ),
              const SizedBox(height: AppSpace.sm),
              if (r == null)
                pane
              else if (side)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: pane),
                    const SizedBox(width: AppSpace.lg),
                    Expanded(flex: 6, child: r),
                  ],
                )
              else ...[
                pane,
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
                  child: Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.kit.line),
                ),
                r,
              ],
            ],
          );
        },
      ),
    );
  }
}

/// "3 whole juz" beside the ring; null when none is whole yet.
String? quranJuzLine(int n) => n <= 0
    ? null
    : countText(n,
        ar1: 'جزء كامل',
        ar2: 'جزءان كاملان',
        arFew: '${appNumber(n)} أجزاء كاملة',
        arMany: '${appNumber(n)} جزءاً كاملاً',
        en1: '1 whole juz',
        en: '${appNumber(n)} whole juz');

class QuranProgressPane extends StatelessWidget {
  const QuranProgressPane({super.key, this.progress, this.due = 0, this.loading = false, this.onTap});

  final QuranProgress? progress;
  final int due;
  final bool loading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (loading) return const _PaneBones();
    final p = progress;
    final first = p == null || p.isEmpty;
    final title = 's7q_memo'.tr;
    final String label;
    final Widget body;
    if (first) {
      label = '$title، ${'hub_q_tab_first_title'.tr}، ${'hub_q_tab_first_sub'.tr}';
      body = const _FirstStep();
    } else {
      final percent = appPercent(p.percent, decimals: 1);
      label = [
        title,
        '$percent ${'hub_q_tab_of_mushaf'.tr}',
        '${appNumber(p.memorizedTotal)} ${'hub_q_tab_memorized'.tr}',
        '${appNumber(due)} ${'hub_q_tab_due'.tr}',
        '${appNumber(p.surahsDone)} ${'hub_q_tab_surahs'.tr}',
      ].join('، ');
      body = _Figures(progress: p, due: due);
    }
    final c = context.colors;
    final area = AppAreaScope.of(context);
    final link = appInkOn(context, area.ink, c.cardBg);
    final radius = BorderRadius.circular(AppRadius.tile);
    return Semantics(
      button: onTap != null,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: const ValueKey('quran.progress.card'),
          onTap: onTap,
          borderRadius: radius,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppTouch.min),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: StuHomeType.tileTitle(context).copyWith(color: c.textDark),
                      ),
                    ),
                    if (onTap != null) ...[
                      const SizedBox(width: AppSpace.xs),
                      Flexible(
                        child: Text(
                          'hub_q_tab_details'.tr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: StuHomeType.link(context).copyWith(color: link),
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, size: AppIconSize.sm, color: link),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.xxs),
              body,
            ],
          ),
        ),
      ),
    );
  }
}

/// The ring with the share of the mushaf, the figure beside it, then the three facts.
class _Figures extends StatelessWidget {
  const _Figures({required this.progress, required this.due});

  final QuranProgress progress;
  final int due;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final area = AppAreaScope.of(context);
    final p = progress;
    final juz = quranJuzLine(p.juzDone);
    final hot = appInkOn(context, c.kit.hotTone.ink, c.kit.well);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            AppInkRing(
              value: p.percent / 100,
              color: area.tone.color,
              track: area.tint,
              size: AppDashSize.ring,
              stroke: AppSpace.xs,
              center: Icon(Icons.menu_book_rounded, size: AppIconSize.lg, color: appInkOn(context, area.ink, c.cardBg)),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    appPercent(p.percent, decimals: 1),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: StuHomeType.statFigure(context).copyWith(color: c.textDark),
                  ),
                  Text(
                    juz == null ? 'hub_q_tab_of_mushaf'.tr : '${'hub_q_tab_of_mushaf'.tr} · $juz',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: StuHomeType.meta(context).copyWith(color: c.textMedium),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.sm),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _Fact(value: appNumber(p.memorizedTotal), label: 'hub_q_tab_memorized'.tr)),
              const SizedBox(width: AppSpace.xs),
              Expanded(child: _Fact(value: appNumber(due), label: 'hub_q_tab_due'.tr, ink: due > 0 ? hot : null)),
              const SizedBox(width: AppSpace.xs),
              Expanded(child: _Fact(value: appNumber(p.surahsDone), label: 'hub_q_tab_surahs'.tr)),
            ],
          ),
        ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.value, required this.label, this.ink});

  final String value, label;

  /// The figure's colour when it asks for something today.
  final Color? ink;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.sm),
      decoration: BoxDecoration(color: c.kit.well, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: StuHomeType.countFigure(context).copyWith(color: ink ?? c.textDark),
          ),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: StuHomeType.meta(context).copyWith(color: c.textMedium),
          ),
        ],
      ),
    );
  }
}

/// Nothing memorised yet: a warm first step instead of zeros.
class _FirstStep extends StatelessWidget {
  const _FirstStep();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final area = AppAreaScope.of(context);
    return Container(
      key: const ValueKey('quran.journey.first'),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(color: area.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: Row(
        children: [
          Container(
            width: AppDashSize.disc,
            height: AppDashSize.disc,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.cardBg, shape: BoxShape.circle),
            child: Icon(Icons.auto_stories_rounded, size: AppIconSize.xl, color: appInkOn(context, area.ink, c.cardBg)),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'hub_q_tab_first_title'.tr,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: StuHomeType.tileTitle(context).copyWith(color: appInkOn(context, c.textDark, area.tint)),
                ),
                const SizedBox(height: AppSpace.xxs),
                Text(
                  'hub_q_tab_first_sub'.tr,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: StuHomeType.meta(context).copyWith(color: appInkOn(context, c.textMedium, area.tint)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The pane's shape while the progress loads.
class _PaneBones extends StatelessWidget {
  const _PaneBones();

  @override
  Widget build(BuildContext context) => const Column(
        key: ValueKey('quran.journey.loading'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          AppSkeletonBox(width: AppDashSize.courseTile / 2, height: AppSpace.md),
          SizedBox(height: AppSpace.sm),
          Row(
            children: [
              AppSkeletonBox(width: AppDashSize.ring, height: AppDashSize.ring, radius: AppDashSize.ring / 2),
              SizedBox(width: AppSpace.md),
              Expanded(child: AppSkeletonBox(height: AppSpace.xl)),
            ],
          ),
          SizedBox(height: AppSpace.sm),
          AppSkeletonBox(height: AppDashSize.disc),
        ],
      );
}
