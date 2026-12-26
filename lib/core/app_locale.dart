// lib/core/app_locale.dart — the framework's locale, following the app language (AppConfig.lang).
//
// The app's own strings never go through Flutter's Localizations: `translate()` / `'key'.tr` and `pageDirection`
// read AppConfig.lang. The framework's do. Localizations sets the text direction of the ROOT semantics node,
// which is the order a screen reader reads a row in, and it supplies Material's own labels (back / close
// tooltips, pickers) and `Localizations.localeOf`. An English-only locale left every Arabic row read left to
// right even under the Directionality of MaterialApp.builder. So the MaterialApp locale IS the app language.
// Digits follow the app's own setting (D-2020): intl's 'ar' writes Latin ones, so [AppMaterialLocalizationAr] passes
// what a person only READS through `appDigits`. What Material parses back (the typed date, the typed hour and minute)
// stays Latin; `showAppTimePicker` (design/app_time_picker.dart) asks for the person's digits on the dial.
library;

import 'package:flutter/cupertino.dart' show CupertinoLocalizations;
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart' show MaterialLocalizations, TimeOfDay;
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
import 'app_digits.dart';
import 'app_time.dart' show latinDigits;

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

/// Material's Arabic with the product's short button words and the person's digits.
class AppMaterialLocalizationAr extends MaterialLocalizationAr {
  const AppMaterialLocalizationAr({
    required super.fullYearFormat,
    required super.compactDateFormat,
    required super.shortDateFormat,
    required super.mediumDateFormat,
    required super.longDateFormat,
    required super.yearMonthFormat,
    required super.shortMonthDayFormat,
    required super.decimalFormat,
    required super.twoDigitZeroPaddedFormat,
    this.clockDigits = false,
  });

  /// Whether [formatHour] / [formatMinute] use the person's digits: true on the dial only, because the time picker's
  /// typed mode reads its fields back with `int.tryParse`, which refuses «٠٨».
  final bool clockDigits;

  @override
  String get okButtonLabel => 'تم';
  @override
  String get cancelButtonLabel => 'إلغاء';
  @override
  String get saveButtonLabel => 'حفظ';
  @override
  String get closeButtonLabel => 'إغلاق';
  @override
  String get continueButtonLabel => 'كمّل';
  @override
  String get datePickerHelpText => 'اختر التاريخ';
  @override
  String get dateInputLabel => 'اكتب التاريخ';
  @override
  String get dateOutOfRangeLabel => 'التاريخ برّا المدة المسموحة.';
  @override
  String get invalidDateFormatLabel => 'اكتب التاريخ كذا: yyyy/mm/dd';
  @override
  String get timePickerDialHelpText => 'اختر الوقت';
  @override
  String get timePickerInputHelpText => 'اكتب الوقت';
  @override
  String get invalidTimeLabel => 'اكتب وقت صحيح.';

  // Material's formatHour goes through formatDecimal, which is in the person's digits here: back to Latin for typing
  String _clock(String s) => clockDigits ? appDigits(s) : latinDigits(s);

  @override
  String formatHour(TimeOfDay timeOfDay, {bool alwaysUse24HourFormat = false}) =>
      _clock(super.formatHour(timeOfDay, alwaysUse24HourFormat: alwaysUse24HourFormat));
  @override
  String formatMinute(TimeOfDay timeOfDay) => _clock(super.formatMinute(timeOfDay));
  @override
  String formatTimeOfDay(TimeOfDay timeOfDay, {bool alwaysUse24HourFormat = false}) =>
      appDigits(super.formatTimeOfDay(timeOfDay, alwaysUse24HourFormat: alwaysUse24HourFormat));
  @override
  String formatDecimal(int number) => appDigits(super.formatDecimal(number));
  @override
  String formatYear(DateTime date) => appDigits(super.formatYear(date));
  @override
  String formatShortDate(DateTime date) => appDigits(super.formatShortDate(date));
  @override
  String formatMediumDate(DateTime date) => appDigits(super.formatMediumDate(date));
  @override
  String formatFullDate(DateTime date) => appDigits(super.formatFullDate(date));
  @override
  String formatMonthYear(DateTime date) => appDigits(super.formatMonthYear(date));
  @override
  String formatShortMonthDay(DateTime date) => appDigits(super.formatShortMonthDay(date));
}

/// The app's Material labels with the person's digits on hours and minutes too: for a clock that is read, not typed.
const LocalizationsDelegate<MaterialLocalizations> appClockLocalizations = _MaterialDelegate(clockDigits: true);

class _MaterialDelegate extends LocalizationsDelegate<MaterialLocalizations> {
  const _MaterialDelegate({this.clockDigits = false});

  final bool clockDigits;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) {
    _ensureDateData();
    final l = _lang(locale);
    final MaterialLocalizations m = l == 'ar'
        ? AppMaterialLocalizationAr(
            clockDigits: clockDigits,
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
  bool shouldReload(_MaterialDelegate old) => old.clockDigits != clockDigits;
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
