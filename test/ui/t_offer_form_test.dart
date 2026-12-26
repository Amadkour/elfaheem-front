// The package form made easier for a teacher (fx1228 t-offer): the week is read Sunday first in Arabic on every
// list of times, the first problem scrolls into view (and opens «خيارات أكثر» when it is inside), the price says
// its currency, and the rarely used weeks and currency sit under «خيارات أكثر».
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_labels.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_times_editor.dart';
import 'package:flutter_education_app/features/teachers/offer/package_offer.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _course = CourseBrief(id: 5, nameAr: 'رياضيات ثالث متوسط', nameEn: 'Maths', modes: ['live', 'recorded', 'in_person'], places: ['center', 'home'], currency: 'SAR');

const _times = [PackageTime(day: 0, start: '17:00'), PackageTime(day: 6, start: '18:00'), PackageTime(day: 6, start: '16:00'), PackageTime(day: 2, start: '17:00')];

PackageDraft _draft({String title = 'باقة التأسيس', String? groupType = 'individual', String? timeMode = 'agreed'}) {
  final d = PackageDraft()
    ..courseId = 5
    ..title = title
    ..groupType = groupType;
  applyPackageMode(d, _course, 'in_person');
  d
    ..place = 'agreed'
    ..arrangeWithStudent = true
    ..timeMode = timeMode;
  d.seats = PackageSeatRule.defaultSeats('in_person', d.place, groupType: d.kind);
  return d;
}

Future<void> _phone(WidgetTester t, Widget child) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(360, 640);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(layoutHost(child, scale: 1));
  await t.pump(const Duration(milliseconds: 100));
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

bool _onScreen(WidgetTester t, Finder f) {
  final r = t.getRect(f);
  return r.top >= 0 && r.top < 640;
}

void main() {
  setUp(() {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    AppConfig.lang = 'en';
    AppConfig.setDisableList(const []);
  });
  tearDown(() => AppConfig.lang = 'en');

  group('the week as it is read', () {
    test('Arabic lists Sunday first, English Monday first, on every list of times', () {
      expect(sortPackageTimes(_times).map((x) => '${x.day} ${x.start}').toList(), ['0 17:00', '2 17:00', '6 16:00', '6 18:00']);
      AppConfig.lang = 'ar';
      expect(packageWeekOrder(), [6, 0, 1, 2, 3, 4, 5]);
      expect(sortPackageTimes(_times).map((x) => '${x.day} ${x.start}').toList(), ['6 16:00', '6 18:00', '0 17:00', '2 17:00']);
      expect(PackageTime.listFrom([for (final x in _times) x.toJson()]).first.day, 6);
      final text = packageTimesListText(_times);
      expect(text.indexOf('الأحد'), lessThan(text.indexOf('الاثنين')));
      expect(text.indexOf('الاثنين'), lessThan(text.indexOf('الأربعاء')));
    });

    testWidgets('the times editor draws Sunday at the top in Arabic', (t) async {
      AppConfig.lang = 'ar';
      await _phone(t, SingleChildScrollView(child: PackageSlotsEditor(slots: _times, weekly: 2, onChanged: (_) {})));
      final sun = t.getTopLeft(find.byKey(const ValueKey('package.slots.day.6'))).dy;
      final mon = t.getTopLeft(find.byKey(const ValueKey('package.slots.day.0'))).dy;
      final sat = t.getTopLeft(find.byKey(const ValueKey('package.slots.day.5'))).dy;
      expect(sun, lessThan(mon));
      expect(mon, lessThan(sat));
      await t.pumpWidget(const SizedBox());
    });
  });

  group('the first problem is shown', () {
    test('the blocks follow the order of the form; anything else is under More options', () {
      expect(packageFirstErrorBlock(const {}), isNull);
      expect(packageFirstErrorBlock(const {'price': 'x', 'title': 'x'}), 'title');
      expect(packageFirstErrorBlock(const {'max_students': 'x', 'time_slots': 'x'}), 'times');
      expect(packageFirstErrorBlock(const {'location': 'x', 'schedule': 'x'}), 'place');
      expect(packageFirstErrorBlock(const {'start_date': 'x'}), 'more');
      expect(packageFirstErrorBlock(const {'outline': 'x', 'max_students': 'x'}), 'seats');
      expect(packageFirstMoreField(const {'start_date': 'x', 'outline': 'x'}), 'outline');
      expect(packageFirstMoreField(const {'overbook': 'x'}), isNull);
    });

    testWidgets('Save with no name scrolls the name field into view', (t) async {
      var saved = 0;
      await _phone(t, PackageWizardForm(draft: _draft(title: ''), course: _course, onSave: () => saved++));
      final save = find.byKey(const ValueKey('package.save'));
      await t.ensureVisible(save);
      await t.pump(const Duration(milliseconds: 100));
      expect(_onScreen(t, find.byKey(const ValueKey('package.title'))), isFalse, reason: 'the name is above the button on a phone');
      await t.tap(save);
      await _settle(t);
      expect(saved, 0);
      expect(_onScreen(t, find.byKey(const ValueKey('package.title'))), isTrue);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('a problem inside More options opens them; a server problem scrolls too', (t) async {
      final d = _draft()..startDate = DateTime(2020, 1, 1);
      Widget form({Map<String, String> errors = const {}}) =>
          PackageWizardForm(draft: d, course: _course, today: DateTime(2027, 1, 10), errors: errors, onSave: () {});
      await _phone(t, form());
      expect(find.byKey(const ValueKey('package.start')).hitTestable(), findsNothing);
      final save = find.byKey(const ValueKey('package.save'));
      await t.ensureVisible(save);
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(save);
      await _settle(t);
      expect(find.byKey(const ValueKey('package.error.start_date')), findsOneWidget);
      expect(_onScreen(t, find.byKey(const ValueKey('package.start'))), isTrue, reason: 'the marked field, not only the header');
      // the server refuses the name: it comes into view
      d.startDate = null;
      await t.pumpWidget(layoutHost(form(errors: const {'title': 'Taken'}), scale: 1));
      await _settle(t);
      expect(_onScreen(t, find.byKey(const ValueKey('package.title'))), isTrue);
      await t.pumpWidget(const SizedBox());
    });
  });

  group('less to fill in', () {
    testWidgets('the price names the riyal; weeks and currency are under More options', (t) async {
      AppConfig.lang = 'ar';
      await _phone(t, PackageWizardForm(draft: _draft(), course: _course, onSave: () {}));
      expect(find.text('tof_price'.tr.replaceAll('{cur}', 'ر.س'), skipOffstage: false), findsOneWidget);
      expect(find.text('tof_more'.tr, skipOffstage: false), findsOneWidget);
      expect('tof_more'.tr, 'خيارات أكثر');
      expect(find.byKey(const ValueKey('package.weeks')).hitTestable(), findsNothing);
      expect(find.byKey(const ValueKey('package.currency')).hitTestable(), findsNothing);
      await t.pumpWidget(const SizedBox());
      await _phone(t, PackageWizardForm(draft: _draft(), course: _course, moreOpen: true, onSave: () {}));
      expect(find.byKey(const ValueKey('package.weeks'), skipOffstage: false), findsOneWidget);
      expect(find.byKey(const ValueKey('package.currency'), skipOffstage: false), findsOneWidget);
      expect(packageCurrencyChoices().first, 'SAR');
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('no overflow: stacked options on a phone, cards on a wide window, More open', (t) async {
      for (final make in <PackageDraft Function()>[
        () => _draft(),
        () => _draft(groupType: 'group', timeMode: null)..open = false,
        () => _draft(timeMode: 'slots')..timeSlots.addAll(_times),
      ]) {
        await expectNoLayoutErrors(t, () => PackageWizardForm(draft: make(), course: _course, moreOpen: true, recurrenceSlot: packageRecurrencePlaceholder, onSave: () {}));
      }
    });
  });
}
