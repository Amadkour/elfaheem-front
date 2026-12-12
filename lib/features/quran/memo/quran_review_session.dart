// lib/features/quran/memo/quran_review_session.dart — the review: how many ayat are due today, Start, and how well each surah
// stays (a tap on one reviews it alone).
//
//   QuranReviewPage   GET /me/quran/progress (the cards: due, weak, per surah) and the surahs' names
//   QuranReviewView   plain values. Look: Stu2Quran `screen=daily` (the dark review card) and `screen=memo` (the rows)
//
// The session itself is the test of QuranTestScope.due() (quran_test_session.dart).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/student/stu_bits.dart' show StuDashLine;
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/quran/quran_routes.dart';
import 'package:flutter_education_app/features/quran/reader/quran_place.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'plan_text.dart';
import 'session_kit.dart';

class QuranReviewPage extends StatefulWidget {
  const QuranReviewPage({super.key, this.api});

  final QuranHubApi? api;

  @override
  State<QuranReviewPage> createState() => _QuranReviewPageState();
}

class _QuranReviewPageState extends State<QuranReviewPage> {
  late final QuranHubApi _api = widget.api ?? QuranHubApi();
  QuranHubProgress? _own;
  QuranSurahIndex? _index;
  Object? _error;

  @override
  void initState() {
    super.initState();
    if (!quranMemoUnavailable()) _load();
  }

  Future<void> _load() async {
    if (_error != null) setState(() => _error = null);
    try {
      final index = _api.surahs()..ignore();
      final p = await _api.progress();
      final i = await index;
      if (!mounted) return;
      setState(() {
        _own = p;
        _index = i;
      });
    } catch (e) {
      if (!mounted) return;
      if (_own == null || ApiException.from(e).code == 'feature_disabled') {
        setState(() => _error = e);
      } else {
        showAppNotice(quranCallError(e), error: true);
      }
    }
  }

  Future<void> _visit(Future<void> Function() open) async {
    await open();
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = _own, e = _error;
    final Widget body;
    if (quranMemoUnavailable() || e != null) {
      body = QuranMemoFailure(error: quranMemoUnavailable() ? null : e, api: _api, title: 'hub_q_review_title'.tr, onRetry: _load);
    } else if (p == null) {
      body = const AppListSkeleton(items: 5);
    } else {
      body = QuranReviewView(
        own: p,
        surahName: quranNames(_index),
        onStart: () => _visit(() => openQuranTest(context, const QuranTestScope.due())),
        onSurah: (n) => _visit(() => openQuranTest(context, QuranTestScope.range('surah', n), true)),
        onTest: () => _visit(() => openQuranTest(context)),
        onMemorize: () => _visit(() => openQuranToday(context)),
        onRefresh: _load,
      );
    }
    return SdArea(
      area: AppArea.quran,
      child: BasePage(width: AppWidth.reading, appBar: ScreenAppBar(title: 'hub_q_review_title'.tr, helpPageId: 'quran.review'), child: SafeArea(child: body)),
    );
  }
}

class QuranReviewView extends StatelessWidget {
  const QuranReviewView(
      {super.key, required this.own, required this.surahName, required this.onStart, this.onSurah, this.onTest, this.onMemorize, this.onRefresh});

  final QuranHubProgress own;
  final String Function(int surah) surahName;
  final VoidCallback onStart;
  final VoidCallback? onTest, onMemorize;

  /// Reviews this surah alone.
  final ValueChanged<int>? onSurah;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    // only what the student memorised here has review cards; what is due first, then the weakest
    final rows = [for (final s in own.surahs) if (s.cardAyahs > 0) s]
      ..sort((a, b) {
        final due = b.due.compareTo(a.due), weak = b.weak.compareTo(a.weak);
        return due != 0 ? due : (weak != 0 ? weak : a.surah.compareTo(b.surah));
      });
    final due = own.cardsDue, none = own.cardsTotal == 0;
    final list = SdHeroList(
      hero: AppHero(
        title: 'hub_q_review_title'.tr,
        subtitle: 'hub_q_review_page_sub'.tr,
        wipe: false,
        statsOnPhone: true,
        stats: none
            ? const []
            : [
                AppHeroStat(value: appNumber(own.cardsTotal), label: 'hub_q_stat_cards'.tr),
                AppHeroStat(value: appNumber(own.cardsWeak), label: 'hub_q_stat_weak'.tr),
              ],
      ),
      children: [
        if (none)
          AppCard(
            child: AppEmpty(
              key: const ValueKey('quran.review.none'),
              icon: Icons.event_repeat_rounded,
              title: 'hub_q_review_none'.tr,
              message: 'hub_q_review_none_sub'.tr,
              actionLabel: 'hub_q_memo_start'.tr,
              onAction: onMemorize,
              hot: true,
            ),
          )
        else ...[
          if (due > 0)
            QuranDueCard(due: due, onStart: onStart)
          else
            QuranDoneCard(
              title: 'hub_q_review_clear'.tr,
              message: 'hub_q_review_clear_sub'.tr,
              primaryLabel: 'hub_q_test'.tr,
              onPrimary: onTest,
            ),
          if (rows.isNotEmpty) ...[
            const SizedBox(height: AppSpace.md),
            AppCard(
              title: 'hub_q_strength'.tr,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Text('hub_q_review_rows'.tr, style: AppType.meta(context).copyWith(color: context.colors.textMedium)),
                for (final (i, s) in rows.indexed) ...[
                  if (i > 0) const StuDashLine(),
                  _Row(row: s, name: quranSurahTitle(surahName(s.surah)), onTap: onSurah == null ? null : () => onSurah!(s.surah)),
                ],
              ]),
            ),
          ],
          if (due > 0 && onTest != null) ...[
            const SizedBox(height: AppSpace.md),
            AppButton.secondary(
                key: const ValueKey('quran.review.test'), label: 'hub_q_test_other'.tr, icon: Icons.quiz_outlined, expand: true, onPressed: onTest),
          ],
        ],
      ],
    );
    return onRefresh == null ? list : AppRefresh(onRefresh: onRefresh!, child: list);
  }
}

/// A surah: how many of its ayat stay (those not back at the start), and what it asks for.
class _Row extends StatelessWidget {
  const _Row({required this.row, required this.name, this.onTap});

  final QuranSurahStanding row;
  final String name;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = row;
    final (text, tone) = s.due > 0
        ? (quranDueText(s.due), AppTone.gold)
        : s.weak > 0
            ? ('hub_q_weak'.tr, AppTone.gold)
            : ('hub_q_steady'.tr, AppTone.success);
    final steady = (s.cardAyahs - s.weak).clamp(0, s.cardAyahs);
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        hint: 'hub_q_review_one'.tr,
        child: InkWell(
          key: ValueKey('quran.review.${s.surah}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.tile),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpace.sm,
                runSpacing: AppSpace.xxs,
                children: [
                  Text(name, style: AppType.tileTitle(context).copyWith(color: c.textDark)),
                  AppStatusBadge(label: text, tone: tone, icon: tone == AppTone.gold ? Icons.event_repeat_rounded : Icons.check_rounded, dense: true),
                ],
              ),
              const SizedBox(height: AppSpace.xs),
              Row(children: [
                Expanded(
                  child: ExcludeSemantics(
                      child: AppProgressBar(value: steady.toDouble(), max: s.cardAyahs.toDouble(), height: AppSpace.xs, color: c.kit.ok.color)),
                ),
                const SizedBox(width: AppSpace.sm),
                Text('hub_q_steady_of'.tr.replaceAll('{n}', appNumber(steady)).replaceAll('{t}', quranAyatText(s.cardAyahs)),
                    style: AppType.meta(context).copyWith(color: c.textMedium)),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}
