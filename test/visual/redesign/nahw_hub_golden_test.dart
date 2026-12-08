// Review renders of the grammar hub (hubs U5), 390x844 and 1360x900, ar / en, light / dark, next to
// D:/platform/redesign-ref/ref/student/136_* … 143_*, 107_* and 133_*. Not a CI suite.
//
//   flutter test test/visual/redesign/nahw_hub_golden_test.dart --update-goldens [--plain-name home]
//
// The ayah of the reading page is read from the backend's verified text (QURAN_TEXT, or ../../../back/…); without that
// file the example is left out.
@Tags(['visual'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/hubs/nahw_hub.dart';
import 'package:flutter_education_app/features/nahw/nahw_home_parts.dart';
import 'package:flutter_education_app/features/nahw/nahw_lesson_page.dart';
import 'package:flutter_education_app/features/nahw/nahw_models.dart';
import 'package:flutter_education_app/features/nahw/nahw_path_views.dart';
import 'package:flutter_education_app/features/nahw/nahw_review_page.dart';
import 'package:flutter_education_app/features/nahw/nahw_tab.dart';
import 'package:flutter_education_app/features/nahw/nahw_test_page.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../ui/nahw_hub_demo.dart';
import 'kit_golden_harness.dart';
import 'sa/quran_nahw_golden_test.dart' show demoSlState;

late StorageService _storage;

Map<String, dynamic>? _ayah() {
  final f = File(Platform.environment['QURAN_TEXT'] ?? '../../../back/_wt/hubs/data/games_seed/quran_uthmani.txt');
  if (!f.existsSync()) return null;
  final line = f.readAsLinesSync().where((l) => l.startsWith('97|1|')).firstOrNull;
  if (line == null) return null;
  // the file puts the basmala before ayah 1; the server sends the ayah's own words, and word_index 3 counts those
  final words = line.split('|').last.trim().split(' ').skip(4).toList(), text = words.join(' ');
  return {
    'type': 'quran', 'surah': 97, 'ayah': 1, 'surah_name_ar': 'القدر', 'surah_name_en': 'Al-Qadr', 'text': text, 'words': words, //
    'word_index': 3, 'word': words[3], 'role': 'اسم مجرور بـ«في»',
  };
}

Widget _area(Widget w) => SdArea(area: AppArea.nahw, child: w);

Widget _home({bool mine = false}) {
  final p = NahwPath.fromJson(nahwPathJson());
  return _area(NahwLevelsView(
    levels: mine ? nahwLevelsOf(p).take(2).toList() : nahwLevelsOf(p),
    all: nahwLevelsOf(p),
    path: p,
    hero: true,
    mine: mine,
    onMine: (_) {},
    onOpen: (_) {},
    onTest: (_) {},
    daily: demoSlState(),
    onDaily: () {},
    stage: NahwStageButton(name: nahwBandName('primary'), onTap: () {}),
    doors: NahwDoors(review: p.review, onReview: () {}, onGames: () {}, onTeachers: () {}),
  ));
}

NahwPathLevel _level() => NahwPath.fromJson(nahwPathJson()).levels[1];

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _k(String k) => find.byKey(ValueKey(k));

void main() {
  setUpAll(() async {
    _storage = await kitGoldenSetUp();
    loadNahwStrings();
  });

  Future<void> shot(WidgetTester t, String name, Widget Function() b, {bool scaffold = true, bool root = false, bool grow = true, Future<void> Function(WidgetTester)? act}) =>
      kitRender(t, 'u5_$name', b, storage: _storage, scaffold: scaffold, root: root, grow: grow, act: act);

  testWidgets('home', (t) => shot(t, 'home', _home));
  testWidgets('stage', (t) => shot(t, 'stage', () => Builder(
            builder: (c) => Center(
              child: TextButton(
                key: const ValueKey('go'),
                onPressed: () => showNahwStageSheet(c, bands: NahwPath.fromJson(nahwPathJson()).bands, value: 'primary', mine: 'primary'),
                child: const SizedBox(),
              ),
            ),
          ), root: true, grow: false, act: (t) => _tap(t, _k('go'))));
  testWidgets('reading', (t) => shot(t, 'reading', () {
        final l = NahwLesson.from(nahwJarrLesson(ayah: _ayah()));
        return _area(NahwReadingView(lesson: l, hero: NahwLessonHero(lesson: l, current: 'explain', onOpen: (_) {}), onStart: () {}));
      }));
  testWidgets('checked', (t) => shot(t, 'checked', () {
        final l = NahwLesson.from(nahwJarrLesson(reached: 1));
        return _area(NahwRoundView(
          hero: NahwLessonHero(lesson: l, current: 'practice', onOpen: (_) {}),
          exercise: l.exercises.first, index: 0, total: 3, score: 0, label: nahwStepName('practice'), //
          response: const NahwResponse(choice: 1), checked: true, onChanged: (_) {}, onCheck: () {}, onNext: () {}, onHide: () async {},
        ));
      }));
  testWidgets('intro', (t) => shot(t, 'test_intro', () => NahwTestPage(level: _level(), api: FakeNahwHub()), scaffold: false));
  testWidgets('question', (t) => shot(t, 'test_question', () => NahwTestPage(level: _level(), api: FakeNahwHub()), scaffold: false, act: (t) async {
        await _tap(t, _k('nahw.test.start'));
        await _tap(t, find.text('التشبيه'));
      }));
  for (final (name, result) in [('passed', nahwResultJson()), ('failed', nahwResultJson(score: 1, changed: true))]) {
    testWidgets(name, (t) => shot(t, 'test_$name', () => NahwTestPage(level: _level(), api: FakeNahwHub()..result = result, onReview: () {}), scaffold: false, act: (t) async {
          await _tap(t, _k('nahw.test.start'));
          await _tap(t, find.text('التشبيه'));
          await _tap(t, _k('nahw.next'));
          await _tap(t, _k('nahw.fix.2.word.3'));
          await _tap(t, _k('nahw.fix.2.option.2'));
          await _tap(t, _k('nahw.next'));
          await _tap(t, _k('nahw.skip'));
        }));
  }
  testWidgets('review', (t) => shot(t, 'review', () => NahwReviewPage(api: FakeNahwHub()), scaffold: false));
  testWidgets('session', (t) => shot(t, 'review_session', () => NahwReviewPage(api: FakeNahwHub()), scaffold: false, act: (t) => _tap(t, _k('nahw.review.start'))));
}
