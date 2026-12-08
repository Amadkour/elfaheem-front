// lib/features/quran/memo/session_kit.dart — what the memorising pages (plans, today, tests, review) share.
//
//   QuranMemoFailure   a failed load: switched off for everyone, off for this student (with its switch), offline, an error
//   QuranSegments      one bar per step or question (Stu2Quran `mode=review`)
//   QuranDoneCard      the end of a session: the check, a calm line, the way on (Stu2Quran `mode=done`)
//   QuranDueCard       what is due today, on the section's dark surface, with Start (Stu2Quran `screen=daily`)
//   quranRefsText      "Surah Al-Mulk, ayat 13–15"
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/quran/quran_api.dart' show quranOff;
import 'package:flutter_education_app/features/quran/quran_doors.dart' show QuranHubOffCard;
import 'package:flutter_education_app/features/quran/reader/quran_place.dart';

/// The memorising pages are switched off for everyone.
bool quranMemoUnavailable() => quranOff() || quranMemorizeOff();

/// The words of a failed call (a notice, a line by a button).
String quranCallError(Object e) => isConnectionFailure(e) ? needsConnectionText() : apiErrorText(ApiException.from(e));

/// "5 ayat to review".
String quranDueText(int n) => countText(n,
    ar1: 'آية واحدة للمراجعة',
    ar2: 'آيتان للمراجعة',
    arFew: '{n} آيات للمراجعة',
    arMany: '{n} آية للمراجعة',
    en1: '1 ayah to review',
    en: '{n} ayat to review');

/// "Surah Al-Mulk, ayat 13–15" (each surah once).
String quranRefsText(List<QuranAyah> ayat, String Function(int surah) surahName) {
  final parts = <String>[];
  for (var i = 0; i < ayat.length;) {
    var j = i;
    while (j + 1 < ayat.length && ayat[j + 1].surah == ayat[i].surah && ayat[j + 1].ayah == ayat[j].ayah + 1) {
      j++;
    }
    final a = appDigits('${ayat[i].ayah}'), b = appDigits('${ayat[j].ayah}');
    parts.add(quranJoin([
      if (i == 0 || ayat[i - 1].surah != ayat[i].surah) quranSurahTitle(surahName(ayat[i].surah)),
      i == j ? 'hub_q_ayah_n'.tr.replaceAll('{n}', a) : 'hub_q_ayat_range'.tr.replaceAll('{a}', a).replaceAll('{b}', b),
    ]));
    i = j + 1;
  }
  return quranJoin(parts);
}

class QuranMemoFailure extends StatefulWidget {
  const QuranMemoFailure({super.key, required this.error, required this.api, required this.title, required this.onRetry, this.subtitle});

  /// Null = the platform's switch is off.
  final Object? error;
  final QuranHubApi api;

  /// The page's hero over the student's own switch.
  final String title;
  final String? subtitle;

  /// Also called once the section was switched on.
  final Future<void> Function() onRetry;

  @override
  State<QuranMemoFailure> createState() => _QuranMemoFailureState();
}

class _QuranMemoFailureState extends State<QuranMemoFailure> {
  bool _busy = false;

  Future<void> _turnOn() async {
    if (offlineBlocked()) return;
    setState(() => _busy = true);
    try {
      await widget.api.saveHub(enabled: true);
      if (!mounted) return;
      showAppNotice('hub_q_on_ok'.tr);
      await widget.onRetry();
    } catch (e) {
      if (mounted) showAppNotice(apiErrorText(ApiException.from(e)), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.error;
    final code = e == null ? 'feature_disabled' : ApiException.from(e).code;
    if (code == 'feature_disabled') {
      return AppEmpty(icon: Icons.event_busy_rounded, title: 'hub_q_memo_unavailable'.tr, message: 'hub_q_unavailable_sub'.tr);
    }
    if (code == 'quran_hub_off') {
      return SdHeroList(
        hero: AppHero(title: widget.title, subtitle: widget.subtitle, wipe: false),
        children: [QuranHubOffCard(onTurnOn: _turnOn, busy: _busy)],
      );
    }
    if (isConnectionFailure(e!)) return AppNeedsConnection(onRetry: widget.onRetry);
    return AppErrorState(message: apiErrorText(ApiException.from(e)), onRetry: widget.onRetry);
  }
}

class QuranSegments extends StatelessWidget {
  const QuranSegments({super.key, required this.index, required this.total});

  /// The one open now; those before it are done.
  final int index, total;

  @override
  Widget build(BuildContext context) {
    final k = context.colors.kit;
    return ExcludeSemantics(
      child: Row(children: [
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(width: AppSpace.xxs),
          Expanded(
            child: Container(
              height: AppSpace.xxs + AppBorder.strong,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                color: i < index ? k.ok.color : (i == index ? k.ok.ink : k.track),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

class QuranDoneCard extends StatelessWidget {
  const QuranDoneCard({super.key, required this.title, required this.message, this.primaryLabel, this.onPrimary, this.more = const []});

  final String title, message;
  final String? primaryLabel;
  final VoidCallback? onPrimary;

  /// Quieter buttons under the first.
  final List<Widget> more;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ok = c.kit.ok;
    return AppCard(
      key: const ValueKey('quran.done'),
      child: Column(children: [
        AppSpace.gapSm,
        ExcludeSemantics(
          child: Container(
            padding: const EdgeInsets.all(AppSpace.md),
            decoration: BoxDecoration(color: ok.tint, shape: BoxShape.circle),
            child: Icon(Icons.check_circle_outline_rounded, color: ok.color, size: AppIconSize.xl + AppIconSize.lg),
          ),
        ),
        AppSpace.gapMd,
        Semantics(header: true, liveRegion: true, child: Text(title, textAlign: TextAlign.center, style: AppType.headline(context))),
        AppSpace.gapXs,
        Text(message, textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: c.textMedium)),
        if (primaryLabel != null) ...[
          AppSpace.gapMd,
          AppButton.primary(key: const ValueKey('quran.done.go'), label: primaryLabel!, onPressed: onPrimary),
        ],
        for (final m in more) ...[AppSpace.gapXs, m],
      ]),
    );
  }
}

class QuranDueCard extends StatelessWidget {
  const QuranDueCard({super.key, required this.due, required this.onStart});

  final int due;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // with its radius it is a card: without, it would take the bar above the page for its own
    return AppHeroSurface(
      borderRadius: AppRadius.cardAll,
      child: Padding(
        padding: AppSpace.card,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(AppSpace.sm),
            decoration: BoxDecoration(color: c.heroGlass, borderRadius: BorderRadius.circular(AppRadius.tile)),
            child: Icon(Icons.repeat_rounded, color: c.onHero, size: AppIconSize.lg),
          ),
          AppSpace.gapSm,
          Semantics(header: true, child: Text(quranDueText(due), style: AppType.pageTitle(context).copyWith(color: c.onHero))),
          AppSpace.gapXs,
          Text('hub_q_due_sub'.tr, style: AppType.body(context).copyWith(color: c.onHeroMuted)),
          AppSpace.gapMd,
          AppButton.hot(
            key: const ValueKey('quran.due.start'),
            label: 'hub_q_review_start'.tr,
            icon: Icons.play_arrow_rounded,
            expand: true,
            size: AppButtonSize.lg,
            onPressed: onStart,
          ),
        ]),
      ),
    );
  }
}
