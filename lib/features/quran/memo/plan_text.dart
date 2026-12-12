// lib/features/quran/memo/plan_text.dart — a memorising plan in words, and the place in the mushaf it goes on from.
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/quran/reader/quran_place.dart';

/// The surahs' names out of the index (the number while it is not loaded).
String Function(int) quranNames(QuranSurahIndex? index) => (n) => index?.surah(n)?.name.text ?? appDigits('$n');

/// "Surah Al-Mulk" · "Surah Al-Ikhlaas to An-Naas" · "Pages 1–5" · "Juz 30".
String quranPlanTitle(QuranMemoPlan p, String Function(int surah) surahName) {
  final one = p.fromNo == p.toNo;
  String range(String key, String a, String b) => key.tr.replaceAll('{a}', a).replaceAll('{b}', b);
  final a = appDigits('${p.fromNo}'), b = appDigits('${p.toNo}');
  return switch (p.scope) {
    'pages' => one ? 'hub_q_page_n'.tr.replaceAll('{n}', a) : range('hub_q_plan_pages', a, b),
    'juz' => one ? 'hub_q_juz_n'.tr.replaceAll('{n}', a) : range('hub_q_plan_juz', a, b),
    _ => one ? quranSurahTitle(surahName(p.fromNo)) : range('hub_q_plan_surahs', surahName(p.fromNo), surahName(p.toNo)),
  };
}

/// Where reading this plan goes on: its next ayah, else its beginning.
QuranPlace quranPlanPlace(QuranMemoPlan p) {
  final next = p.next;
  if (next != null) return QuranPlace.surah(next.surah, ayah: next.ayah);
  return switch (p.scope) { 'pages' => QuranPlace.page(p.fromNo), 'juz' => QuranPlace.juz(p.fromNo), _ => QuranPlace.surah(p.fromNo) };
}
