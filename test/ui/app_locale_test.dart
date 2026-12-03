// The app's own Arabic / English delegates (app_locale.dart) stand in for the framework's 80-language ones: the
// labels, the direction and the date formats must be what Material gives for these two languages.
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/app_locale.dart';
import 'package:flutter_test/flutter_test.dart';

Future<BuildContext> _pump(WidgetTester tester, Locale locale) async {
  late BuildContext ctx;
  await tester.pumpWidget(MaterialApp(
    locale: locale,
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
  testWidgets('Arabic: Material, Cupertino and Widgets labels, right to left', (tester) async {
    final c = await _pump(tester, const Locale('ar'));
    final m = MaterialLocalizations.of(c);
    expect(m.backButtonTooltip, 'رجوع');
    expect(m.formatYear(DateTime(2026, 12, 3)), isNotEmpty);
    expect(m.formatMediumDate(DateTime(2026, 12, 3)), contains('ديسمبر'));
    expect(CupertinoLocalizations.of(c).todayLabel, isNotEmpty);
    expect(Directionality.of(c), TextDirection.rtl);
  });

  testWidgets('English: Material labels and dates, left to right', (tester) async {
    final c = await _pump(tester, const Locale('en'));
    final m = MaterialLocalizations.of(c);
    expect(m.backButtonTooltip, 'Back');
    expect(m.formatMediumDate(DateTime(2026, 12, 3)), 'Thu, Dec 3');
    expect(Directionality.of(c), TextDirection.ltr);
  });

  testWidgets('a date picker opens in Arabic', (tester) async {
    final c = await _pump(tester, const Locale('ar'));
    showDatePicker(context: c, initialDate: DateTime(2026, 12, 3), firstDate: DateTime(2026), lastDate: DateTime(2027));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final cancel = MaterialLocalizations.of(c).cancelButtonLabel;
    expect(cancel, isNot('Cancel'));
    expect(find.text(cancel), findsOneWidget);
  });
}
