// The package form and the package's times after the 26 December QA walk: the group's schedule survives a look at
// «انفرادي» (D6), a clash is said on its own day with the other package's name (D7), the riyal alone (D13), one week
// order and separator (D23), a clock never splits from its ص / م (D24), the form's order and words (D25, D27), its
// width (D28), and the teacher's card with its days and times (D5).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_market.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/features/calendar/calendar_models.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_picker.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart';
import 'package:flutter_education_app/features/calendar/schedule_logic.dart' show CalCat, calCatOf;
import 'package:flutter_education_app/features/calendar/schedule_parts.dart' show calSourceLabelShort;
import 'package:flutter_education_app/features/courses/packages_desk/course_packages_desk.dart' show PkdPackageCard;
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_today.dart' show teacherEventKind;
import 'package:flutter_education_app/features/parent/pay/pa_packages_api.dart' show PaTime, paTimesLabel;
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_labels.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_times_editor.dart';
import 'package:flutter_education_app/features/teachers/offer/package_offer.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show teachersErrorText;
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _course = CourseBrief(id: 5, nameAr: 'رياضيات ثالث متوسط', nameEn: 'Maths', modes: ['live'], currency: 'SAR');
const _sat = 5, _sun = 6, _mon = 0, _thu = 3;
const _n = AppTime.nbsp;

/// Saturday 27 Feb 2027 .. so Sunday 28 Feb is "tomorrow".
final _today = DateTime(2027, 2, 27, 20);

Map<String, dynamic> _rule() => {
      'freq': 'weekly',
      'weekdays': [_mon, _sat],
      'start_date': '2027-02-28',
      'start_time': '10:00',
      'end_time': '11:00',
      'count': 8,
      'tz': 'Asia/Riyadh',
      'day_times': [
        {'day': _mon, 'start': '10:00', 'end': '11:00'},
        {'day': _sat, 'start': '17:00', 'end': '18:00'},
      ],
    };

PackageDraft _group() {
  final d = PackageDraft()
    ..courseId = 5
    ..title = 'مجموعة'
    ..groupType = 'group';
  applyPackageMode(d, _course, 'live');
  d
    ..startDate = DateTime(2027, 2, 28)
    ..schedule = _rule();
  return d;
}

const _clash = PackageClash(time: PackageTime(day: _sat, start: '17:00'), other: PackageTime(day: _sat, start: '16:30'), packageTitle: 'مجموعة أ');

Future<void> _pump(WidgetTester t, Widget child, Size size) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  await t.pumpWidget(layoutHost(child, scale: 1));
  await _settle(t);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() {
    AppDigits.configure('latin');
    AppConfig.lang = 'ar';
    AppConfig.setDisableList(const []);
  });
  tearDown(() {
    AppConfig.lang = 'en';
    AppConfig.setDisableList(const []);
    AppMarket.resetForTest();
  });

  test('D23: one week, Sunday first, and one separator for the teacher, the student and the parent', () {
    expect(recurrenceWeekOrder(), [6, 0, 1, 2, 3, 4, 5]);
    expect(packageWeekOrder(), recurrenceWeekOrder());
    const want = 'الأحد 8:00$_nم، الخميس 9:00$_nص';
    expect(packageTimesListText(const [PackageTime(day: _thu, start: '09:00'), PackageTime(day: _sun, start: '20:00')]), want);
    expect(paTimesLabel(const [PaTime(_thu, '09:00'), PaTime(_sun, '20:00')]), want);
    expect(pkdTimes([{'day': _thu, 'start': '09:00'}, {'day': _sun, 'start': '20:00'}]).map((x) => x.label).join('، '), want);
    expect(describeRule(RecurrenceRule.fromJson(_rule())!, 'ar', sessions: true), 'كل أسبوع، الاثنين 10:00$_nص، السبت 5:00$_nم، لـ8 حصص');
    // the Saudi market's week in English too, as its calendar
    AppMarket.configure('SA');
    expect(recurrenceWeekOrder('en').first, _sun);
  });

  test('D24: a clock and its period never part', () {
    expect(AppTime.clock('18:00'), '6:00$_nم');
    expect(AppTime.clockRange('17:00', '18:00'), '5:00 – 6:00$_nم');
    AppConfig.lang = 'en';
    expect(AppTime.clockMinutes(18 * 60), '6:00${_n}PM');
  });

  test('D29a: a package lesson on the calendar is a class; a meeting stays a meeting', () {
    CalEvent ev(int? pkg) => CalEvent.fromJson({
          'id': 's3:2027-03-01', 'source': 'meeting', 'title': 'x', 'kind': 'meeting', 'starts_at': '2027-03-01T10:00:00', 'ends_at': '2027-03-01T11:00:00',
          'package_id': pkg,
        })!;
    expect((calSourceLabelShort(ev(4)), teacherEventKind(ev(4)), calCatOf(ev(4))), ('حصة', 'session', CalCat.live));
    expect((calSourceLabelShort(ev(null)), teacherEventKind(ev(null)), calCatOf(ev(null))), ('اجتماع', 'meeting', CalCat.meetings));
    expect(ev(4).moved(DateTime.utc(2027), DateTime.utc(2027, 1, 2)).isPackageClass, isTrue);
  });

  test('D7: the refusal names the day, the time and the other package, on any screen', () {
    const e = ApiException(statusCode: 409, message: 'x', code: 'time_taken', body: {
      'detail': {
        'code': 'time_taken',
        'taken': [{'day': _sat, 'start': '17:00'}],
        'clashes': [{'day': _sat, 'start': '17:00', 'package_id': 9, 'package_title': 'مجموعة أ', 'with': {'day': _sat, 'start': '16:30'}}],
      },
    });
    expect(teachersErrorText(e), 'السبت 5:00$_nم: عندك حصة من باقة «مجموعة أ» يوم السبت 4:30$_nم. اختر وقت ثاني.');
    // an older server names the time alone
    final old = PackageClash.listFrom({'taken': [{'day': _sat, 'start': '17:00'}]}).single;
    expect(packageClashText(old), startsWith('السبت 5:00$_nم'));
  });

  test('D13: the riyal, and the dollar only while the currency switch is on', () {
    expect(packageCurrencyChoices('SAR'), ['SAR', 'USD']);
    expect(packageCurrencyChoices('EGP'), contains('EGP'), reason: 'a saved package keeps showing its own');
    AppConfig.setDisableList(const [kCourseCurrencyFeatureKey]);
    expect(packageCurrencyChoices('SAR'), ['SAR']);
  });

  testWidgets('D13: one currency draws no picker', (t) async {
    AppConfig.setDisableList(const [kCourseCurrencyFeatureKey]);
    await _pump(t, PackageWizardForm(draft: _group(), course: _course, today: _today, moreOpen: true, onSave: () {}), const Size(390, 5000));
    expect(find.byKey(const ValueKey('package.discount')), findsOneWidget);
    expect(find.byKey(const ValueKey('package.currency')), findsNothing);
  });

  testWidgets('D6: one-to-one and back keeps the group\'s days and times; with none it is weekly', (t) async {
    final d = _group();
    await _pump(t, PackageWizardForm(draft: d, course: _course, today: _today, onSave: () {}), const Size(390, 5000));
    Future<void> type(String k) async {
      await t.tap(find.byKey(ValueKey('package.type.$k')));
      await _settle(t);
    }

    await type('individual');
    expect(d.schedule, isNull, reason: 'a one-to-one package sends no group schedule');
    await type('group');
    expect(d.schedule!['weekdays'], [_mon, _sat]);
    expect(d.schedule!['day_times'], _rule()['day_times']);
    expect(find.byType(RecurrenceDayTimeRow), findsNWidgets(2));

    d.schedule = null; // «لا يتكرر»
    await type('individual');
    await type('group');
    expect(d.schedule!['weekdays'], [_mon, _sat], reason: 'the last schedule the teacher had here');
  });

  testWidgets('D6: a saved one-to-one package moved to a group starts weekly', (t) async {
    final d = _group()
      ..groupType = 'individual'
      ..schedule = null;
    final saved = TeacherPackage.fromJson({'id': 3, 'course_id': 5, 'mode': 'live', 'title': 'x', 'status': 'published', 'offer': {'group_type': 'individual', 'time_mode': 'slots'}});
    await _pump(t, PackageWizardForm(draft: d, package: saved, course: _course, today: _today, onSave: () {}), const Size(390, 5000));
    await t.tap(find.byKey(const ValueKey('package.type.group')));
    await _settle(t);
    expect(d.schedule?['freq'], 'weekly');
    expect(find.byType(RecurrenceDayTimeRow), findsOneWidget);
  });

  testWidgets('D25, D27: the order of the form, the first class\'s date, the end of the package and its hint', (t) async {
    final d = _group()..schedule = ({..._rule(), 'weekdays': [_sat]}..remove('day_times'));
    await _pump(t, PackageWizardForm(draft: d, course: _course, today: _today, onSave: () {}), const Size(390, 5000));
    double y(String key) => t.getTopLeft(find.byKey(ValueKey(key))).dy;
    final ys = [for (final k in ['package.title', 'package.type.group', 'package.sessions', 'recurrence.picker', 'package.price', 'package.more']) y(k)];
    expect(ys, [...ys]..sort());
    Finder inBox(String key, String text) => find.descendant(of: find.byKey(ValueKey(key)), matching: find.textContaining(text));
    // starts Sunday 28 February, meets on Saturdays: the first class is Saturday 6 March
    expect(inBox('recurrence.start_date', 'السبت 6 مارس'), findsOneWidget);
    expect(inBox('recurrence.ends.fixed', 'نهاية الباقة'), findsOneWidget);
    expect(find.textContaining('نهاية الدورة'), findsNothing);
    final end = t.getRect(find.byKey(const ValueKey('recurrence.ends.fixed')));
    final hint = t.getRect(find.byKey(const ValueKey('recurrence.hint')));
    expect(hint.top - end.bottom, inInclusiveRange(0, AppSpace.sm));
  });

  testWidgets('D29a: the example name writes its number in the person\'s digits', (t) async {
    AppDigits.configure('arabic_indic');
    await _pump(t, PackageWizardForm(draft: _group()..title = '', course: _course, today: _today, onSave: () {}), const Size(390, 5000));
    expect(find.textContaining('٨ حصص'), findsWidgets);
    expect(find.textContaining('8 حصص'), findsNothing);
  });

  testWidgets('D28, D32: a form\'s width on a wide window; Back points to the page before', (t) async {
    await _pump(t, PackageWizardForm(draft: _group(), course: _course, today: _today, onSave: () {}), const Size(1400, 900));
    expect(t.getSize(find.byType(RecurrenceDayTimeRow, skipOffstage: false).first).width, lessThanOrEqualTo(AppWidth.form.max));
    // the time reads right after its day, not at the far edge of the row
    expect(t.widget<Text>(find.byKey(const ValueKey('recurrence.day_time.$_sat.range'), skipOffstage: false)).textAlign, TextAlign.start);
    final icon = find.descendant(of: find.byKey(const ValueKey('package.back'), skipOffstage: false), matching: find.byType(Icon, skipOffstage: false));
    // chevron_left mirrors by itself: drawn to the right in Arabic, as the header's own back arrow
    expect(t.widget<Icon>(icon).icon, Icons.chevron_left_rounded);
    expect(Icons.chevron_left_rounded.matchTextDirection, isTrue);
  });

  testWidgets('D7: the clash is on its day\'s row, in view, and leaves with a new time', (t) async {
    final d = _group();
    Widget form(List<PackageClash> clashes) => PackageWizardForm(
        draft: d, course: _course, today: _today, clashes: clashes, errors: clashes.isEmpty ? const {} : const {'schedule': 'x'}, onSave: () {});
    await _pump(t, form(const []), const Size(390, 700));
    await t.pumpWidget(layoutHost(form(const [_clash]), scale: 1));
    await _settle(t);
    final text = find.byKey(const ValueKey('recurrence.day_error.$_sat'));
    expect(t.widget<Text>(text).data, packageClashText(_clash));
    expect(t.getRect(text).top, inInclusiveRange(0, 700));
    expect(find.byKey(const ValueKey('recurrence.day_error.$_mon')), findsNothing);
    expect(find.byKey(const ValueKey('package.error.schedule')), findsNothing);
    // Saturday moves to 19:00: nothing is wrong any more
    t.widget<RecurrencePicker>(find.byType(RecurrencePicker)).onChanged(RecurrenceRule.fromJson(d.schedule)!.withDayTimes(const {_mon: 600, _sat: 19 * 60}));
    await _settle(t);
    expect(text, findsNothing);
    expect(find.byKey(const ValueKey('package.error.schedule')), findsNothing);
  });

  testWidgets('D7: a fixed one-to-one time says its clash under its own day', (t) async {
    await expectNoLayoutErrors(
        t, () => SingleChildScrollView(child: PackageSlotsEditor(slots: [_clash.time], weekly: 1, fixed: true, clashes: const [_clash], onChanged: (_) {})));
    await _pump(t, SingleChildScrollView(child: PackageSlotsEditor(slots: [_clash.time], weekly: 1, fixed: true, clashes: const [_clash], onChanged: (_) {})), const Size(390, 1200));
    expect(find.byKey(const ValueKey('package.slots.clash.$_sat')), findsOneWidget);
  });

  testWidgets('the form with a clash at every size', (t) async {
    await expectNoLayoutErrors(t, () => PackageWizardForm(draft: _group(), course: _course, today: _today, clashes: const [_clash], errors: const {'schedule': 'x'}, onSave: () {}));
  });

  testWidgets('D5: the teacher\'s card names each day with its time', (t) async {
    Map<String, dynamic> j(Map<String, dynamic> more) => {'id': 7, 'title': 'باقة', 'state': 'open', 'is_open': true, 'mode': 'live', 'sessions_count': 8, 'time_mode': 'fixed', 'seats_total': 1, ...more};
    final group = PkdPackage.fromJson(j({'group_type': 'group', 'has_schedule': true, 'schedule': _rule(), 'time_slots': const []}));
    final one = PkdPackage.fromJson(j({'group_type': 'individual', 'schedule': null, 'time_slots': [{'day': 4, 'start': '16:00'}]}));
    final picks = PkdPackage.fromJson(j({'group_type': 'individual', 'time_mode': 'slots', 'time_slots': const []}));
    expect(group.timesLine, 'كل أسبوع، الاثنين 10:00$_nص، السبت 5:00$_nم، بتوقيت السعودية (الرياض)، لـ8 حصص');
    expect(one.timesLine, 'الجمعة 4:00$_nم');
    expect(one.withOpen(false).timesLine, one.timesLine);
    expect(picks.timesLine, isNull);
    await _pump(t, PkdPackageCard(package: group), const Size(390, 700));
    expect(find.text(group.timesLine!), findsOneWidget);
    await expectNoLayoutErrors(t, () => SingleChildScrollView(child: PkdPackageCard(package: group)));
  });
}
