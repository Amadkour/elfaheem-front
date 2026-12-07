// The digits the kit draws numbers in (KIT_SPEC §3.6): Latin by default; Arabic-Indic only when the app is in
// Arabic AND the platform setting `digits` (theme response, `platform_settings.digits`) is `arabic_indic`.
// Market data, not code: this product ships `latin`.
library;

import 'package:flutter_education_app/config/app_config.dart';

abstract final class AppDigits {
  /// `latin` | `arabic_indic`, from the platform settings.
  static const String productDefault = 'arabic_indic';
  static String mode = productDefault;

  /// Called with the theme response's `platform_settings.digits`; anything unknown is `latin`.
  static void configure(Object? value) => mode = value == 'latin' || value == 'arabic_indic' ? value as String : productDefault;

  static bool get arabicIndic => mode == 'arabic_indic' && AppConfig.lang == 'ar';
}

const String _arabicIndic = '٠١٢٣٤٥٦٧٨٩';

/// [s] with 0-9 mapped to ٠-٩ when [AppDigits.arabicIndic]; unchanged otherwise.
String appDigits(String s) {
  if (!AppDigits.arabicIndic) return s;
  final b = StringBuffer();
  for (final r in s.runes) {
    b.write(r >= 0x30 && r <= 0x39 ? _arabicIndic[r - 0x30] : r == 0x25 ? '٪' : String.fromCharCode(r));
  }
  return b.toString();
}

final RegExp _tailCount = RegExp(r'\(\d+\+?\)$');

/// [label] with the count at its END ("Passed (10)") in the person's digits; the label itself is left as it is written
/// (a course or a file name keeps its own digits). The kit's chips and tabs run their labels through it.
String appCountLabel(String label) =>
    AppDigits.arabicIndic ? label.replaceFirstMapped(_tailCount, (m) => appDigits(m[0]!)) : label;

// ─────────────────────────────────────────────────────────────────────────────
// The one helper family every count, percent, price and compact number goes through (R2-G). A number built with
// string interpolation ('$n', '${p}%', 'EGP $x') skips the digit system and shows Latin next to Arabic-Indic.
// ─────────────────────────────────────────────────────────────────────────────

String _group(String intPart, String sep) {
  final b = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) b.write(sep);
    b.write(intPart[i]);
  }
  return b.toString();
}

/// 24810 → "24,810" (en) · "٢٤٬٨١٠" (ar); [decimals] fixed digits, trailing ".0" trimmed unless [fixed].
String appNumber(num v, {int decimals = 0, bool fixed = false}) {
  final neg = v < 0;
  var s = v.abs().toStringAsFixed(decimals);
  var frac = '';
  final dot = s.indexOf('.');
  if (dot >= 0) {
    frac = s.substring(dot + 1);
    s = s.substring(0, dot);
    if (!fixed) frac = frac.replaceFirst(RegExp(r'0+$'), '');
  }
  final ar = AppConfig.lang == 'ar';
  final out = '${neg ? '-' : ''}${_group(s, ar ? '٬' : ',')}${frac.isEmpty ? '' : '${ar ? '٫' : '.'}$frac'}';
  return appDigits(out);
}

/// 84 → "84%" (en) · "٨٤٪" (ar).
String appPercent(num v, {int decimals = 0}) => appDigits('${appNumber(v, decimals: decimals)}%');

/// 25000 → "25K" (en) · "٢٥ ألف" (ar); 4200000 → "4.2M" · "٤٫٢ مليون"; below 1000 it is [appNumber].
String appCompact(num v) {
  final a = v.abs().toDouble();
  final ar = AppConfig.lang == 'ar';
  String f(double x, String en, String arWord) {
    final t = x >= 10 ? x.toStringAsFixed(0) : x.toStringAsFixed(1);
    final n = t.endsWith('.0') ? t.substring(0, t.length - 2) : t;
    final body = ar ? appDigits(n.replaceAll('.', '٫')) : n;
    return '${v < 0 ? '-' : ''}$body${ar ? ' $arWord' : en}';
  }

  if (a >= 1e9) return f(a / 1e9, 'B', 'مليار');
  if (a >= 1e6) return f(a / 1e6, 'M', 'مليون');
  if (a >= 1e3) return f(a / 1e3, 'K', 'ألف');
  return appNumber(v, decimals: a == a.roundToDouble() ? 0 : 1);
}

/// A price with its currency: "1,200 EGP" (en) · "١٬٢٠٠ ج.م" (ar, the [currency] word as given).
String appMoney(num v, String currency, {int decimals = 0}) => '${appNumber(v, decimals: decimals)} $currency';
