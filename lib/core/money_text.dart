// One way to write an amount of money, for the student, the teacher and the parent:
//
//   moneyLabel(450, 'SAR')      "٤٥٠ ر.س" (ar) · "SAR 450" (en)
//   moneyLabel(1250.5, 'SAR')   "١٬٢٥٠٫٥٠ ر.س"  · "SAR 1,250.50"
//   moneyLabel(450, '')         the market's currency (AppMarket)
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_market.dart';

/// The currency's mark: the Arabic abbreviation in Arabic, the ISO code in English (an Arabic "ر.س" inside an
/// English line breaks the reading order and falls back to a dot in a Latin-only font, D-751).
String currencySymbolFor(String? code) {
  final c = (code == null || code.trim().isEmpty) ? AppMarket.currencyCode : code.trim().toUpperCase();
  if (c == 'USD') return r'$';
  if (AppConfig.lang != 'ar') return c;
  return switch (c) { 'SAR' => 'ر.س', 'EGP' => 'ج.م', _ => c };
}

/// [amount] with the currency [code] (empty = the market's). Two decimals only when there are some, or always with
/// [cents] (an invoice's lines must add up on screen).
String moneyLabel(num amount, String? code, {bool cents = false}) => moneyWithMark(amount, currencySymbolFor(code), cents: cents);

/// [moneyLabel] for a caller that holds the mark ([currencySymbolFor]) and not the code: after the number in Arabic,
/// before it in English ("SAR 450", "$450").
String moneyWithMark(num amount, String mark, {bool cents = false}) {
  final n = appNumber(amount, decimals: !cents && amount == amount.roundToDouble() ? 0 : 2, fixed: true);
  if (mark.isEmpty) return n;
  if (AppConfig.lang == 'ar') return '$n $mark';
  return mark == r'$' ? '$mark$n' : '$mark $n';
}
