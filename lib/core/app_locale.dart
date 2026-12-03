// lib/core/app_locale.dart — the framework's locale, following the app language (AppConfig.lang).
//
// The app's own strings never go through Flutter's Localizations: `translate()` / `'key'.tr` and `pageDirection`
// read AppConfig.lang. The framework's do. Localizations sets the text direction of the ROOT semantics node,
// which is the order a screen reader reads a row in, and it supplies Material's own labels (back / close
// tooltips, pickers) and `Localizations.localeOf`. An English-only locale left every Arabic row read left to
// right even under the Directionality of MaterialApp.builder. So the MaterialApp locale IS the app language.
// Digits stay Latin: intl's 'ar' uses ZERO_DIGIT '0', and AppTime passes AppConfig.lang to DateFormat itself.
library;

import 'package:flutter/cupertino.dart' show CupertinoLocalizations;
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart' show MaterialLocalizations;
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show
        CupertinoLocalizationAr,
        CupertinoLocalizationEn,
        MaterialLocalizationAr,
        MaterialLocalizationEn,
        WidgetsLocalizationAr,
        WidgetsLocalizationEn;
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;
import 'package:intl/intl.dart' as intl;

import '../config/app_config.dart';

/// Every language the app ships (LangProvider.languages).
const appSupportedLocales = <Locale>[Locale('ar'), Locale('en')];

/// Material, Widgets and Cupertino labels for Arabic and English only. The framework's `Global*Localizations`
/// delegates reach a switch over about 80 languages plus their date data, all of it in main.dart.js on the web
/// (about 0.4 MB before compression, 2026-12-03); these build the same `*LocalizationAr` / `*En` classes with the
/// same formats, from intl's date data (AppTime loads it; loaded here too in case a test builds the app alone).
const appLocalizationsDelegates = <LocalizationsDelegate<dynamic>>[
  _MaterialDelegate(),
  _WidgetsDelegate(),
  _CupertinoDelegate(),
];

String _lang(Locale locale) => locale.languageCode == 'ar' ? 'ar' : 'en';

bool _dateDataLoaded = false;

void _ensureDateData() {
  if (_dateDataLoaded) return;
  initializeDateFormatting(); // the local data loads synchronously
  _dateDataLoaded = true;
}

class _MaterialDelegate extends LocalizationsDelegate<MaterialLocalizations> {
  const _MaterialDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) {
    _ensureDateData();
    final l = _lang(locale);
    final MaterialLocalizations m = l == 'ar'
        ? MaterialLocalizationAr(
            fullYearFormat: intl.DateFormat.y(l),
            compactDateFormat: intl.DateFormat.yMd(l),
            shortDateFormat: intl.DateFormat.yMMMd(l),
            mediumDateFormat: intl.DateFormat.MMMEd(l),
            longDateFormat: intl.DateFormat.yMMMMEEEEd(l),
            yearMonthFormat: intl.DateFormat.yMMMM(l),
            shortMonthDayFormat: intl.DateFormat.MMMd(l),
            decimalFormat: intl.NumberFormat.decimalPattern(l),
            twoDigitZeroPaddedFormat: intl.NumberFormat('00', l),
          )
        : MaterialLocalizationEn(
            fullYearFormat: intl.DateFormat.y(l),
            compactDateFormat: intl.DateFormat.yMd(l),
            shortDateFormat: intl.DateFormat.yMMMd(l),
            mediumDateFormat: intl.DateFormat.MMMEd(l),
            longDateFormat: intl.DateFormat.yMMMMEEEEd(l),
            yearMonthFormat: intl.DateFormat.yMMMM(l),
            shortMonthDayFormat: intl.DateFormat.MMMd(l),
            decimalFormat: intl.NumberFormat.decimalPattern(l),
            twoDigitZeroPaddedFormat: intl.NumberFormat('00', l),
          );
    return SynchronousFuture<MaterialLocalizations>(m);
  }

  @override
  bool shouldReload(_MaterialDelegate old) => false;
}

class _WidgetsDelegate extends LocalizationsDelegate<WidgetsLocalizations> {
  const _WidgetsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<WidgetsLocalizations> load(Locale locale) => SynchronousFuture<WidgetsLocalizations>(
      _lang(locale) == 'ar' ? const WidgetsLocalizationAr() : const WidgetsLocalizationEn());

  @override
  bool shouldReload(_WidgetsDelegate old) => false;
}

class _CupertinoDelegate extends LocalizationsDelegate<CupertinoLocalizations> {
  const _CupertinoDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<CupertinoLocalizations> load(Locale locale) {
    _ensureDateData();
    final l = _lang(locale);
    final CupertinoLocalizations c = l == 'ar'
        ? CupertinoLocalizationAr(
            fullYearFormat: intl.DateFormat.y(l),
            dayFormat: intl.DateFormat.d(l),
            weekdayFormat: intl.DateFormat.E(l),
            mediumDateFormat: intl.DateFormat.MMMEd(l),
            singleDigitHourFormat: intl.DateFormat('HH', l),
            singleDigitMinuteFormat: intl.DateFormat.m(l),
            doubleDigitMinuteFormat: intl.DateFormat('mm', l),
            singleDigitSecondFormat: intl.DateFormat.s(l),
            decimalFormat: intl.NumberFormat.decimalPattern(l),
          )
        : CupertinoLocalizationEn(
            fullYearFormat: intl.DateFormat.y(l),
            dayFormat: intl.DateFormat.d(l),
            weekdayFormat: intl.DateFormat.E(l),
            mediumDateFormat: intl.DateFormat.MMMEd(l),
            singleDigitHourFormat: intl.DateFormat('HH', l),
            singleDigitMinuteFormat: intl.DateFormat.m(l),
            doubleDigitMinuteFormat: intl.DateFormat('mm', l),
            singleDigitSecondFormat: intl.DateFormat.s(l),
            decimalFormat: intl.NumberFormat.decimalPattern(l),
          );
    return SynchronousFuture<CupertinoLocalizations>(c);
  }

  @override
  bool shouldReload(_CupertinoDelegate old) => false;
}

/// The locale of [AppConfig.lang], with the same rule as `pageDirection` (only 'ar' is right to left).
Locale get appLocale => AppConfig.lang == 'ar' ? const Locale('ar') : const Locale('en');
