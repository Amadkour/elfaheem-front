// lib/features/quran/reader/quran_place.dart — a place in the mushaf, and where this person stopped reading.
//
// [QuranReading] is in memory for the person who read, and survives a restart in their own ReadCache (`quran.last_read`,
// `quran.text_size`: per user, wiped on sign-out, memory only on the web). Nothing else keeps it: the next account never
// sees it, and the section's switch is never saved at all.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/offline/sync/read_cache.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/hubs/hubs_json.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/utils/widget/view_as_state.dart';
import 'package:provider/provider.dart';

enum QuranReadBy { surah, page, juz }

/// What is open ([by] + [number]) and the ayah to start at ([surah] : [ayah]; null = the beginning).
@immutable
class QuranPlace {
  const QuranPlace(this.by, this.number, {this.surah, this.ayah});

  const QuranPlace.surah(int number, {int? ayah}) : this(QuranReadBy.surah, number, surah: number, ayah: ayah);
  const QuranPlace.page(int number) : this(QuranReadBy.page, number);
  const QuranPlace.juz(int number) : this(QuranReadBy.juz, number);

  final QuranReadBy by;
  final int number;
  final int? surah, ayah;

  /// What [toJson] wrote; null when it is not a place of the mushaf.
  static QuranPlace? from(Object? v) {
    final m = hubMap(v);
    final by = QuranReadBy.values.where((b) => b.name == m['by']).firstOrNull;
    final n = hubInt(m['number']), last = switch (by) { QuranReadBy.surah => 114, QuranReadBy.page => 604, _ => 30 };
    return by == null || n < 1 || n > last ? null : QuranPlace(by, n, surah: hubIntN(m['surah']), ayah: hubIntN(m['ayah']));
  }

  Map<String, dynamic> toJson() => {'by': by.name, 'number': number, 'surah': ?surah, 'ayah': ?ayah};

  QuranPlace at(int surah, int ayah) => QuranPlace(by, number, surah: surah, ayah: ayah);

  /// The surah / page / juz before or after ([step] −1 or 1); null at the end of the mushaf.
  QuranPlace? neighbour(int step, {int pages = 604}) {
    final last = switch (by) { QuranReadBy.surah => 114, QuranReadBy.page => pages, QuranReadBy.juz => 30 };
    final n = number + step;
    return n < 1 || n > last ? null : QuranPlace(by, n);
  }

  @override
  bool operator ==(Object other) =>
      other is QuranPlace && other.by == by && other.number == number && other.surah == surah && other.ayah == ayah;

  @override
  int get hashCode => Object.hash(by, number, surah, ayah);
}

/// "Surah Al-Ikhlaas" · "Page 604" · "Juz 30".
String quranPlaceTitle(QuranPlace p, QuranSurahIndex? index) => switch (p.by) {
      QuranReadBy.surah => quranSurahTitle(index?.surah(p.number)?.name.text ?? appDigits('${p.number}')),
      QuranReadBy.page => 'hub_q_page_n'.tr.replaceAll('{n}', appDigits('${p.number}')),
      QuranReadBy.juz => 'hub_q_juz_n'.tr.replaceAll('{n}', appDigits('${p.number}')),
    };

/// "Page 604, Surah Al-Ikhlaas, Ayah 3".
String quranStoppedText(QuranPlace p, QuranSurahIndex index) {
  final surah = p.surah == null ? null : index.surah(p.surah!);
  return quranJoin([
    quranPlaceTitle(p, index),
    if (p.by != QuranReadBy.surah && surah != null) quranSurahTitle(surah.name.text),
    if (p.ayah != null) 'hub_q_ayah_n'.tr.replaceAll('{n}', appDigits('${p.ayah}')),
  ]);
}

String quranSurahTitle(String name) => 'hub_q_surah_n'.tr.replaceAll('{n}', name);

String quranAyatText(int n) =>
    countText(n, ar1: 'آية واحدة', ar2: 'آيتان', arFew: '{n} آيات', arMany: '{n} آية', en1: '1 ayah', en: '{n} ayat');

String quranJoin(Iterable<String> parts) => parts.where((p) => p.isNotEmpty).join(AppConfig.lang == 'ar' ? '، ' : ', ');

/// "Meccan, 7 ayat" (an unknown revelation is left out).
String quranSurahFacts(QuranSurahInfo s) => quranJoin([
      switch (s.revelation) { 'meccan' => 'hub_q_meccan'.tr, 'medinan' => 'hub_q_medinan'.tr, _ => '' },
      quranAyatText(s.ayat),
    ]);

/// Where the person stopped and the text size they read in (see the header: one owner).
abstract final class QuranReading {
  static String? _owner;
  static QuranPlace? _place;
  static int? _size;
  static QuranPaper? _paper;
  static const _placeKey = 'quran.last_read', _sizeKey = 'quran.text_size', _paperKey = 'quran.paper';

  /// Focus: the meaning beside (or under) the recited ayah is put away, so the text has the whole screen. A choice
  /// of this device, kept for the next visit.
  static bool meaningOff = false;
  static String? _meaningOwner;
  static const _meaningKey = 'quran.focus_meaning_off';

  static void keepMeaningOff(bool off) {
    meaningOff = off;
    unawaited(ReadCache.instance.put(_meaningKey, {'off': off}));
  }

  /// Brings back what [owner] left before the app was closed. What happened in this run is newer and stays.
  static Future<void> restore(String? owner) async {
    if (owner == null || owner == _owner && _place != null && _size != null) return;
    final cache = ReadCache.instance;
    // another person on this device starts from their own choice, not the last person's
    if (owner != _meaningOwner) {
      final off = hubMap((await cache.get(_meaningKey))?.body)['off'] == true;
      _meaningOwner = owner;
      meaningOff = off;
    }
    final place = QuranPlace.from((await cache.get(_placeKey))?.body);
    final size = hubIntN(hubMap((await cache.get(_sizeKey))?.body)['step']);
    final kept = hubMap((await cache.get(_paperKey))?.body)['paper'];
    final paper = QuranPaper.values.where((x) => x.name == kept).firstOrNull;
    if (place == null && size == null && paper == null) return;
    _own(owner);
    _place ??= place;
    _paper ??= paper;
    if (size != null && size >= 0 && size < QuranTextSize.steps.length) _size ??= size;
  }

  /// The signed-in person; null = nobody is remembered (a guest, "view as", no provider in a test).
  static String? ownerOf(BuildContext context) {
    if (ViewAsState.active) return null;
    try {
      final id = Provider.of<MyAuthProvider>(context, listen: false).currentUser?.id;
      return id == null ? null : '$id';
    } on ProviderNotFoundException {
      return null;
    }
  }

  static void _own(String owner) {
    if (_owner == owner) return;
    _owner = owner;
    _place = null;
    _size = null;
    _paper = null;
  }

  static QuranPlace? placeOf(String? owner) => owner != null && owner == _owner ? _place : null;

  static void stoppedAt(String? owner, QuranPlace place) {
    if (owner == null) return;
    _own(owner);
    _place = place;
    unawaited(ReadCache.instance.put(_placeKey, place.toJson()));
  }

  /// The step of [QuranTextSize.steps].
  static int? sizeOf(String? owner) => owner != null && owner == _owner ? _size : null;

  static void keepSize(String? owner, int step) {
    if (owner == null) return;
    _own(owner);
    _size = step;
    unawaited(ReadCache.instance.put(_sizeKey, {'step': step}));
  }

  /// The page colour the person picked; null = the theme's own card.
  static QuranPaper? paperOf(String? owner) => owner != null && owner == _owner ? _paper : null;

  static void keepPaper(String? owner, QuranPaper paper) {
    if (owner == null) return;
    _own(owner);
    _paper = paper;
    unawaited(ReadCache.instance.put(_paperKey, {'paper': paper.name}));
  }

  @visibleForTesting
  static void clear() {
    _owner = null;
    _place = null;
    _size = null;
    _paper = null;
    meaningOff = false;
    _meaningOwner = null;
  }
}

/// The reader's text sizes: optical sizes of the Quran role.
abstract final class QuranTextSize {
  static const List<double> steps = [18, 22, 26, 30, 36, 44, 52, 60, 72];
  static const int phone = 1, wide = 2;
}

/// The colour of the mushaf's page: light, dark and two between them (a warm cream and a dim page). Only the page
/// and the ink change; the text is the server's, character for character.
enum QuranPaper { light, cream, dusk, dark }

/// [paper]'s page colour and the ink on it, made from the theme's own colours (no fixed colour: a dark theme's light
/// page is its light ink). null = the theme's card with the theme's ink.
({Color bg, Color? ink}) quranPaperColors(BuildContext context, QuranPaper? paper) {
  final c = context.colors;
  if (paper == null) return (bg: c.cardBg, ink: null);
  final lightCard = c.cardBg.computeLuminance() >= c.textDark.computeLuminance();
  final lt = lightCard ? c.cardBg : c.textDark, dk = lightCard ? c.textDark : c.cardBg;
  final deep = HSLColor.fromColor(dk);
  return switch (paper) {
    QuranPaper.light => (bg: lt, ink: dk),
    QuranPaper.cream => (bg: Color.alphaBlend(c.kit.wood.light.withValues(alpha: .40), lt), ink: dk),
    QuranPaper.dusk => (bg: Color.lerp(lt, dk, .72)!, ink: Color.lerp(lt, dk, .05)),
    QuranPaper.dark => (bg: deep.withLightness(deep.lightness * .5).toColor(), ink: Color.lerp(lt, dk, .12)),
  };
}
