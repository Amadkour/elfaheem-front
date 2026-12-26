// VISUAL review renders of the group package's weekly schedule with a time per day (fx1229), 320 and 390 px, ar + en,
// into test/visual/goldens/w29_day_times_*.png. Not a CI suite; compared by eye.
//
//   flutter test test/visual/w29_day_times_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_picker.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';
import 'home_screens_golden_test.dart' show pubspecFonts;

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final p in paths) {
      loader.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
    }
    await loader.load();
  }

  for (final (family, assets) in pubspecFonts(File('pubspec.yaml').readAsStringSync())) {
    await load(family, assets);
  }
  final root = Platform.environment['FLUTTER_ROOT'];
  final exe = File(Platform.resolvedExecutable).absolute.path.replaceAll(String.fromCharCode(92), '/');
  final sdk = '${root != null && root.isNotEmpty ? root : exe.substring(0, exe.indexOf('/bin/cache/'))}/bin/cache/artifacts/material_fonts';
  await load('Roboto', [for (final w in ['regular', 'medium', 'bold']) '$sdk/roboto-$w.ttf']);
  await load('MaterialIcons', ['$sdk/materialicons-regular.otf']);
}

final _shot = GlobalKey();

void main() {
  setUpAll(() async {
    await _loadFonts();
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  });

  final rule = RecurrenceRule(
    freq: RecurrenceFreq.weekly,
    weekdays: const [0, 2, 5],
    startDate: DateTime(2031, 3, 1),
    count: 16,
    startTime: 10 * 60,
    endTime: 12 * 60,
    tz: 'Asia/Riyadh',
    dayTimes: const {0: 10 * 60, 2: 10 * 60, 5: 17 * 60},
  );

  for (final lang in ['ar', 'en']) {
    for (final w in [320.0, 390.0]) {
      testWidgets('day times $lang ${w.toInt()}', (tester) async {
        AppConfig.lang = lang;
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(w, 1080);
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        await tester.pumpWidget(layoutHost(
            RepaintBoundary(
              key: _shot,
              child: Material(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: RecurrencePicker(
                    rule: rule,
                    start: DateTime(2031, 3, 1, 17),
                    fixedCount: 16,
                    perDayTimes: true,
                    hint: 'w29d_hint'.tr,
                    onChanged: (_) {},
                  ),
                ),
              ),
            ),
            scale: 1));
        await tester.pump(const Duration(milliseconds: 400));
        await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/w29_day_times_${lang}_${w.toInt()}.png'));
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
