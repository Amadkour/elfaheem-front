// lib/features/quran/reader/quran_meanings.dart — what the reader shows beside the ayah being recited (the owner,
// 2026-12-09): a short meaning with the ayah's uncommon words, and behind a tap the full explanation.
//
//   QuranMeaningsApi   GET /quran/meanings?surah=|page=|juz=  (one request per passage) and
//                      GET /quran/tafsir/{surah}/{ayah}        (on the tap; kept for the page's life)
//   AyahMeaningCard    the short meaning + words; a tap asks for the explanation
//   AyahTafsirPanel    the explanation, the words, the sources and ONE button: Continue (the recitation was stopped
//                      for it) or Hide
//
// The texts are published works the server sends unchanged (back: features/quran/hub/meanings.py), drawn in the
// app's own type and never beside the ayah's text style: only `AyahText` draws the Quran. Every panel names its
// sources. Kill switch `quran.meanings`: nothing is asked and nothing is drawn.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart';
import 'package:flutter_education_app/design/app_kit.dart';

const kQuranMeaningsKey = 'quran.meanings';

bool quranMeaningsOff() => AppConfig.disableList.contains(kQuranMeaningsKey);

/// The side panel's share of a wide focus page, and the explanation's share of a phone's height.
abstract final class QuranMeaningDims {
  static const double sideShare = .34, sideMin = 300, sideMax = 460;
  static const double sheetShare = .5;

  /// Wide focus: the card rides beside its ayah; an open explanation takes this share of the height at most, and
  /// the mouse this near the top edge brings the leave button.
  static const double floatShare = .72, floatFallback = 220, nearTop = 72;
  static const int inlineBriefLines = 4, inlineWordLines = 3;
}

Map<String, dynamic> _map(Object? v) => v is Map ? v.map((k, x) => MapEntry('$k', x)) : const {};

String? _text(Object? v) {
  final s = v is String ? v.trim() : '';
  return s.isEmpty ? null : s;
}

/// A published work a text was taken from.
class QuranSource {
  const QuranSource({required this.name, required this.publisher, this.via = ''});

  factory QuranSource.fromJson(Object? v) {
    final m = _map(v);
    final ar = AppConfig.lang == 'ar';
    String pick(String k) => _text(m['${k}_${ar ? 'ar' : 'en'}']) ?? _text(m['${k}_${ar ? 'en' : 'ar'}']) ?? '';
    return QuranSource(name: pick('name'), publisher: pick('publisher'), via: _text(m['via']) ?? '');
  }

  final String name, publisher, via;

  /// "the work — the publisher (where the copy came from)".
  String get line => [name, if (publisher.isNotEmpty) publisher].join(' — ') + (via.isEmpty ? '' : ' ($via)');
}

/// The short meaning of one ayah and its uncommon words ("word: meaning" lines), as published.
class QuranMeaning {
  const QuranMeaning({required this.surah, required this.ayah, this.brief, this.words});

  final int surah, ayah;
  final String? brief, words;

  bool get isEmpty => brief == null && words == null;
}

class QuranMeanings {
  const QuranMeanings({this.items = const {}, this.brief, this.words});

  factory QuranMeanings.fromJson(Object? v) {
    final m = _map(v), src = _map(m['sources']);
    final out = <String, QuranMeaning>{};
    for (final x in m['items'] is List ? m['items'] as List : const []) {
      final r = _map(x);
      final s = r['surah'], a = r['ayah'];
      if (s is! int || a is! int) continue;
      final one = QuranMeaning(surah: s, ayah: a, brief: _text(r['brief']), words: _text(r['words']));
      if (!one.isEmpty) out['$s:$a'] = one;
    }
    return QuranMeanings(
      items: out,
      brief: src['brief'] == null ? null : QuranSource.fromJson(src['brief']),
      words: src['words'] == null ? null : QuranSource.fromJson(src['words']),
    );
  }

  /// By "surah:ayah".
  final Map<String, QuranMeaning> items;
  final QuranSource? brief, words;

  QuranMeaning? of(int surah, int ayah) => items['$surah:$ayah'];
}

/// The full explanation of one ayah.
class QuranTafsir {
  const QuranTafsir({required this.surah, required this.ayah, required this.full, this.brief, this.words, this.sources = const []});

  factory QuranTafsir.fromJson(Object? v) {
    final m = _map(v), src = _map(m['sources']);
    final words = _text(m['words']);
    return QuranTafsir(
      surah: m['surah'] is int ? m['surah'] as int : 0,
      ayah: m['ayah'] is int ? m['ayah'] as int : 0,
      full: _text(m['full']) ?? '',
      brief: _text(m['brief']),
      words: words,
      sources: [
        if (src['full'] != null) QuranSource.fromJson(src['full']),
        if (words != null && src['words'] != null) QuranSource.fromJson(src['words']),
      ],
    );
  }

  final int surah, ayah;
  final String full;
  final String? brief, words;

  /// The works shown in the panel, in the order they are drawn.
  final List<QuranSource> sources;
}

class QuranMeaningsApi {
  QuranMeaningsApi({ApiClient? api}) : _api = api ?? ApiClient();
  final ApiClient _api;

  /// [by] = surah | page | juz. The texts never change while the app runs: kept for offline like the passage.
  Future<QuranMeanings> passage(String by, int number) async => QuranMeanings.fromJson(await readThrough(
      'quran.hub.meanings.$by.$number', () => _api.get('/api/v1/quran/meanings', queryParams: {by: number})));

  Future<QuranTafsir> tafsir(int surah, int ayah) async => QuranTafsir.fromJson(
      await readThrough('quran.hub.tafsir.$surah.$ayah', () => _api.get('/api/v1/quran/tafsir/$surah/$ayah')));
}

TextStyle _reading(BuildContext context) => AppType.body(context).copyWith(color: context.colors.textDark, height: 1.9);

/// The short meaning of the ayah being recited. [roomy] = the side panel: the whole text; otherwise a few lines.
class AyahMeaningCard extends StatelessWidget {
  const AyahMeaningCard({super.key, required this.meaning, this.source, this.onOpen, this.onHide, this.roomy = false});

  final QuranMeaning meaning;
  final QuranSource? source;

  /// Opens the explanation (null = the card is not a button).
  final VoidCallback? onOpen;

  /// Puts the meanings away: the whole screen is the text (null = no such button).
  final VoidCallback? onHide;
  final bool roomy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accent = AppAreaScope.of(context).tone.color;
    final brief = meaning.brief, words = meaning.words;
    final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Icon(Icons.lightbulb_outline_rounded, size: AppIconSize.sm, color: accent),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          child: Text(
            'hub_q_mean_title'.tr.replaceAll('{n}', appDigits('${meaning.ayah}')),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.tileTitle(context).copyWith(color: c.textDark),
          ),
        ),
        if (onHide != null) _HideMeaning(onHide: onHide!),
      ]),
      if (brief != null) ...[
        const SizedBox(height: AppSpace.xs),
        Text(brief,
            maxLines: roomy ? null : QuranMeaningDims.inlineBriefLines,
            overflow: roomy ? null : TextOverflow.ellipsis,
            style: _reading(context)),
      ],
      if (words != null) ...[
        const SizedBox(height: AppSpace.xs),
        Text('hub_q_mean_words'.tr, style: AppType.label(context).copyWith(color: accent)),
        const SizedBox(height: AppSpace.xxs),
        Text(words,
            maxLines: roomy ? null : QuranMeaningDims.inlineWordLines,
            overflow: roomy ? null : TextOverflow.ellipsis,
            style: _reading(context).copyWith(color: c.textMedium)),
      ],
      if (onOpen != null) ...[
        const SizedBox(height: AppSpace.xs),
        Row(children: [
          Expanded(
            child: Text('hub_q_mean_open'.tr,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: accent)),
          ),
          Icon(Icons.chevron_right_rounded, size: AppIconSize.sm, color: accent),
        ]),
      ],
      if (roomy && source != null) ...[
        const SizedBox(height: AppSpace.xs),
        Text(source!.line, style: AppType.meta(context).copyWith(color: c.textMedium)),
      ],
    ]);
    return Semantics(
      button: onOpen != null,
      child: Material(
        color: c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(AppRadius.card)),
          side: BorderSide(color: accent.withValues(alpha: .35)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('quran.read.meaning'),
          onTap: onOpen,
          child: Padding(padding: const EdgeInsets.all(AppSpace.sm), child: body),
        ),
      ),
    );
  }
}

/// The X on a meaning or an explanation: puts them away so the text has the whole screen.
class _HideMeaning extends StatelessWidget {
  const _HideMeaning({required this.onHide});
  final VoidCallback onHide;

  @override
  Widget build(BuildContext context) => AppIconButton(
        key: const ValueKey('quran.read.meaning.hide'),
        icon: Icons.close_rounded,
        tooltip: 'hub_q_meaning_hide'.tr,
        onPressed: onHide,
      );
}

/// The explanation of ayah [ayah]. While it is open the recitation stays stopped; [onDone] hides it, and goes on
/// reciting when [resume] (the button then reads "Continue").
class AyahTafsirPanel extends StatelessWidget {
  const AyahTafsirPanel({
    super.key,
    required this.ayah,
    this.tafsir,
    this.error,
    this.onRetry,
    required this.onDone,
    this.resume = false,
    this.floating = false,
    this.onHide,
  });

  final int ayah;

  /// null and no [error] = loading.
  final QuranTafsir? tafsir;
  final Object? error;
  final VoidCallback? onRetry;
  final VoidCallback onDone;
  final VoidCallback? onHide;
  final bool resume;

  /// A card of its own (beside the ayah), not a panel joined to an edge.
  final bool floating;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accent = AppAreaScope.of(context).tone.color;
    final t = tafsir;
    final Widget body;
    if (t != null) {
      body = SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        SelectableText(t.full.isEmpty ? (t.brief ?? '') : t.full, style: _reading(context)),
        if (t.words != null) ...[
          const SizedBox(height: AppSpace.md),
          Text('hub_q_mean_words'.tr, style: AppType.label(context).copyWith(color: accent)),
          const SizedBox(height: AppSpace.xxs),
          SelectableText(t.words!, style: _reading(context).copyWith(color: c.textMedium)),
        ],
        if (t.sources.isNotEmpty) ...[
          const SizedBox(height: AppSpace.md),
          Text('hub_q_mean_sources'.tr, style: AppType.label(context).copyWith(color: c.textMedium)),
          for (final s in t.sources)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xxs),
              child: Text(s.line, style: AppType.meta(context).copyWith(color: c.textMedium)),
            ),
        ],
      ]),
      );
    } else if (error != null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('hub_q_mean_failed'.tr, textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: c.textMedium)),
            if (onRetry != null) ...[
              const SizedBox(height: AppSpace.xs),
              AppButton.secondary(
                  key: const ValueKey('quran.read.tafsir.retry'), label: 'retry'.tr, size: AppButtonSize.sm, onPressed: onRetry),
            ],
          ]),
        ),
      );
    } else {
      body = const AppListSkeleton(items: 3);
    }
    return Material(
      key: const ValueKey('quran.read.tafsir'),
      color: c.cardBg,
      clipBehavior: floating ? Clip.antiAlias : Clip.none,
      shape: floating
          ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card), side: BorderSide(color: accent))
          : Border(top: BorderSide(color: c.divider), left: BorderSide(color: c.divider), right: BorderSide(color: c.divider)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xs),
          child: Row(children: [
            Icon(Icons.menu_book_rounded, size: AppIconSize.sm, color: accent),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Text(
                'hub_q_tafsir_title'.tr.replaceAll('{n}', appDigits('$ayah')),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.section(context).copyWith(color: c.textDark),
              ),
            ),
            if (onHide != null) _HideMeaning(onHide: onHide!),
          ]),
        ),
        Expanded(child: body),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.sm),
          child: AppButton.primary(
            key: const ValueKey('quran.read.tafsir.done'),
            label: (resume ? 'hub_q_tafsir_continue' : 'hub_q_tafsir_hide').tr,
            icon: resume ? Icons.play_arrow_rounded : Icons.expand_more_rounded,
            expand: true,
            onPressed: onDone,
          ),
        ),
      ]),
    );
  }
}
