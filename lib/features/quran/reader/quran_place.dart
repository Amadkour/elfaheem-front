// lib/features/quran/reader/quran_place.dart — a place in the mushaf, and where this person stopped reading.
//
// [QuranReading] lives in MEMORY only, for the person who read: nothing about reading the Quran is written to the
// device (it would hint at their religion), and the next account in the same app run never sees it. The server has no
// field for it yet, so a new app run starts without one.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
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

/// Where the person stopped and the text size they read in (see the header: memory only, one owner).
abstract final class QuranReading {
  static String? _owner;
  static QuranPlace? _place;
  static int? _size;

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
  }

  static QuranPlace? placeOf(String? owner) => owner != null && owner == _owner ? _place : null;

  static void stoppedAt(String? owner, QuranPlace place) {
    if (owner == null) return;
    _own(owner);
    _place = place;
  }

  /// The step of [QuranTextSize.steps].
  static int? sizeOf(String? owner) => owner != null && owner == _owner ? _size : null;

  static void keepSize(String? owner, int step) {
    if (owner == null) return;
    _own(owner);
    _size = step;
  }

  @visibleForTesting
  static void clear() {
    _owner = null;
    _place = null;
    _size = null;
  }
}

/// The reader's text sizes: optical sizes of the Quran role.
abstract final class QuranTextSize {
  static const List<double> steps = [18, 22, 26, 30, 36];
  static const int phone = 1, wide = 2;
}
