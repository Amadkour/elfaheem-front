// Wording fixes of 2026-12-26: counted Arabic, relative times that never say «بعد ٠ ساعة», phone numbers that keep their «+»
// in front, one word for one thing, and the time picker's labels and digits.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_locale.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_bidi.dart';
import 'package:flutter_education_app/design/app_time_picker.dart';
import 'package:flutter_education_app/features/parent/parent_alerts_page.dart' show paAlertAgo, paAlertsTitle;
import 'package:flutter_education_app/features/parent/parent_widgets.dart' show plCounted;
import 'package:flutter_test/flutter_test.dart';

Future<BuildContext> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(900, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late BuildContext ctx;
  await tester.pumpWidget(MaterialApp(
    locale: appLocale,
    supportedLocales: appSupportedLocales,
    localizationsDelegates: appLocalizationsDelegates,
    home: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    }),
  ));
  return ctx;
}

void main() {
  setUp(() {
    AppConfig.lang = 'ar';
    AppDigits.mode = AppDigits.productDefault;
  });

  test('an alert a moment ahead of the clock is never «بعد ٠ ساعة»', () {
    final now = DateTime.utc(2026, 12, 26, 10);
    String at(Duration d) => paAlertAgo(now.add(d).toIso8601String(), now: now);
    expect(at(const Duration(minutes: 20)), 'بعد دقايق');
    expect(at(const Duration(minutes: 70)), 'بعد ساعة');
    expect(at(const Duration(hours: 5)), 'بعد ٥ ساعات');
    expect(at(const Duration(hours: -2)), 'قبل ساعتين');
    expect(at(const Duration(days: -12)), 'قبل ١٢ يوم');
    for (var m = -90; m <= 90; m++) {
      expect(at(Duration(minutes: m)), isNot(contains('٠ ')), reason: '$m minutes');
    }
  });

  test('the alerts title counts with the right noun', () {
    expect(paAlertsTitle(1, 0, 7), 'تنبيه واحد في آخر ٧ أيام');
    expect(paAlertsTitle(1, 1, 7), 'تنبيه واحد عاجل في آخر ٧ أيام');
    expect(paAlertsTitle(4, 1, 30), '٤ تنبيهات في آخر ٣٠ يوم، واحد منها عاجل');
    AppConfig.lang = 'en';
    expect(paAlertsTitle(1, 0, 7), '1 alert in the last 7 days');
  });

  test('an alert number carries its noun', () {
    final p = plCounted({'missed': 2, 'days': 11, 'count': 3});
    expect(p['missed_n'], 'حصتين');
    expect(p['days_n'], '١١ يوم');
    expect(p['sessions_n'], '٣ حصص');
    expect(daysText(2), 'يومين');
    expect(orgStudentsCountText(2), 'طالبين');
  });

  test('phoneText: left to right, the + first, the groups in order', () {
    final lri = String.fromCharCode(0x2066), pdi = String.fromCharCode(0x2069), lrm = String.fromCharCode(0x200E);
    expect(phoneText('+966500002711'), '$lri+٩٦٦٥٠٠٠٠٢٧١١$pdi');
    expect(phoneText('+966 50'), '$lri+٩٦٦$lrm $lrm٥٠$pdi');
    expect(phoneText(' '), '');
  });

  test('«معلم» everywhere but the academic ranks, one filter word, one «يحتاج انتباهك»', () {
    final all = (jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
    final teacher = RegExp('(?<![\u0621-\u064a])[وفبكل]?(ال|ل)?مدر\u0651?س(ين|ون|ًا|اً)?(?![\u0621-\u0652])');
    final bad = <String>[];
    all.forEach((k, v) {
      final ar = v is Map ? '${v['ar'] ?? ''}' : '';
      if (!k.contains('rank_') && teacher.hasMatch(ar)) bad.add('$k: $ar');
      if (ar.contains('الفلاتر') || ar.contains('يبي انتباهك') || ar.contains('مستندات المقرر')) bad.add('$k: $ar');
      // formal leftovers the Saudi screens must not go back to (the faculty module keeps «امتحانات»)
      if (ar.contains('لديك') || ar.contains('تخطَّ') || ar.contains('حضوريًا') || (!k.startsWith('gov.') && k != 'xw_p8_timetable' && ar.contains('امتحان'))) {
        bad.add('$k: $ar');
      }
    });
    expect(bad, isEmpty);
  });

  testWidgets('time picker: short labels, the dial in the person digits, typing still reads back', (tester) async {
    final c = await _pump(tester);
    TimeOfDay? got;
    showAppTimePicker(context: c, initialTime: const TimeOfDay(hour: 8, minute: 30)).then((v) => got = v);
    await tester.pumpAndSettle();
    expect(find.text('تم'), findsOneWidget);
    expect(find.text('إلغاء'), findsOneWidget);
    expect(find.text('٣٠'), findsWidgets);
    expect(find.text('30'), findsNothing);
    await tester.tap(find.byIcon(Icons.keyboard_outlined));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('30'), findsWidgets);
    await tester.enterText(find.widgetWithText(TextField, '30'), '45');
    await tester.tap(find.text('تم'));
    await tester.pumpAndSettle();
    expect(got, const TimeOfDay(hour: 8, minute: 45));
  });

  testWidgets('date picker: the days in the person digits', (tester) async {
    final c = await _pump(tester);
    showDatePicker(context: c, initialDate: DateTime(2026, 12, 3), firstDate: DateTime(2026), lastDate: DateTime(2027));
    await tester.pumpAndSettle();
    expect(find.text('٢٥'), findsOneWidget);
    expect(find.text('25'), findsNothing);
  });
}
