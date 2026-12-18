// The exam workspace's words (exams redesign, D:/platform/EXAMS_REDESIGN/IMPLEMENTATION_PLAN.md).
//
// Every user string of the workspace packages is a translation key. Until P9 folds them into
// `assets/translation.json`, each package keeps its keys in its sidecar `docs/exams-redesign/strings/<pkg>.json`
// (`{key: {ar, en}}`, فصحى, «دورات», never «كورسات»); keys start with `xw_` so they never clash with older ones.
// Tests load the sidecars into `translation` with `loadXwSidecars()` (test/support) so layouts are checked with the
// real words.
//
//   xw('xw_key')                  the text in the open language (the key itself while it is missing)
//   xwIn('xw_key', 'ar')          one language's text (a Guard's reasonAr / reasonEn)
//   xwCount(n, 'xw_key')          a count with a noun: the key's ar value holds the Arabic forms
//                                 `one|two|few(3–10)|many(11+)[|zero]`, its en value `one|other[|zero]`, `{n}` = the
//                                 number; drawn by `countText` (Arabic-Indic digits in Arabic)
//   xwFill('xw_key', {'x': v})    replaces `{x}` in the text
//
// The kill switch of the whole redesign is `exam.workspace` (`examWorkspaceOn()`): while it is off the old hub and
// pages stay in charge (P9's redirects ask it).
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/plural.dart';

/// The workspace's kill switch (catalogued by P1 in `../back/services/feature_catalog.py`).
const kExamWorkspaceFeatureKey = 'exam.workspace';

/// The new exams pages are in charge.
bool examWorkspaceOn() => !AppConfig.disableList.contains(kExamWorkspaceFeatureKey);

/// The text of [key] in the open language.
String xw(String key) => translate(key);

/// [key]'s text in [lang] ('ar' | 'en'); the other language, then the key, when it is missing.
String xwIn(String key, String lang) {
  final e = translation[key];
  if (e is! Map) return key;
  final v = e[lang];
  if (v is String && v.isNotEmpty) return v;
  final o = e[lang == 'ar' ? 'en' : 'ar'];
  return o is String && o.isNotEmpty ? o : key;
}

/// [key]'s text with each `{name}` replaced by its value.
String xwFill(String key, Map<String, String> values) {
  var s = xw(key);
  values.forEach((k, v) => s = s.replaceAll('{$k}', v));
  return s;
}

/// A count with its noun, from a plural key (see the header).
String xwCount(int n, String key) {
  final ar = xwIn(key, 'ar').split('|');
  final en = xwIn(key, 'en').split('|');
  String at(List<String> l, int i) => i < l.length ? l[i] : l.last;
  return countText(
    n,
    ar1: at(ar, 0),
    ar2: at(ar, 1),
    arFew: at(ar, 2),
    arMany: at(ar, 3),
    ar0: ar.length > 4 ? ar[4] : null,
    en1: at(en, 0),
    en: at(en, 1),
    en0: en.length > 2 ? en[2] : null,
  );
}
