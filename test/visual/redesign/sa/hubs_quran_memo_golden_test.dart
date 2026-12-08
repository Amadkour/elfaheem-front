// Review renders of the Quran hub's second half (U3b): today's ayat and a memorising step, the tests (chooser, every kind,
// result), the review and Learn. 390x844 and 1360x900, next to D:/platform/redesign-ref/ref/student/128_* … 134_*.
// Not a CI suite.
//
//   flutter test test/visual/redesign/sa/hubs_quran_memo_golden_test.dart --update-goldens [--plain-name today]
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/hubs/hubs_json.dart' show HubText;
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/hubs/reminders_hub.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/quran/learn/quran_learn_page.dart';
import 'package:flutter_education_app/features/quran/memo/plan_text.dart';
import 'package:flutter_education_app/features/quran/memo/quran_review_session.dart';
import 'package:flutter_education_app/features/quran/memo/quran_test_session.dart';
import 'package:flutter_education_app/features/quran/memo/quran_today_session.dart';
import 'package:flutter_education_app/features/quran/reader/quran_place.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_test/flutter_test.dart';

import '../kit_golden_harness.dart';

late StorageService _storage;
Object? _json(String f) => jsonDecode(File('test/fixtures/hubs/$f').readAsStringSync());
final _index = QuranSurahIndex.fromJson((_json('quran_reader.json')! as Map)['surahs']);
final _bodies = [for (final x in _json('quran.json')! as List) (x as Map)['body']];
final _names = quranNames(_index);
final _base = QuranToday.fromJson(_bodies[6]);
final _today = QuranToday(plans: _base.plans, dueTotal: 12, learnedToday: 2, basmala: _base.basmala);

/// [kinds] = which of the four questions.
QuranTestDraw _draw(List<int> kinds) =>
    QuranTestDraw.fromJson({'token': 't', 'questions': [for (final k in kinds) _bodies[9 + k]]});

const _result = QuranTestResult(score: 2, total: 3, results: [
  QuranTestAnswer(key: 'missing_word:112:1', kind: 'missing_word', right: true, correctIndex: 1, correctText: 'هُوَ'),
  QuranTestAnswer(key: 'next_ayah:112:1', kind: 'next_ayah', correctIndex: 0, correctText: 'ٱللَّهُ ٱلصَّمَدُ'),
  QuranTestAnswer(key: 'order:112:1', kind: 'order', skipped: true, excluded: true),
  QuranTestAnswer(key: 'which_surah:112:4', kind: 'which_surah', right: true, correctIndex: 2, correctSurah: (number: 112, name: HubText('الإخلاص', 'Al-Ikhlaas'))),
]);

Widget _area(Widget child, String title) => SdArea(
      area: AppArea.quran,
      child: Builder(builder: (context) => Scaffold(backgroundColor: Colors.transparent, appBar: ScreenAppBar(title: title), body: child)),
    );

void _f() {}

Widget _session(List<int> kinds) => _area(
    QuranTestSession(draw: _draw(kinds), submit: (_) async => _result, surahName: _names, onAgain: _f, onChoose: _f, onLeave: _f, onRead: (_) {}),
    'hub_q_test'.tr);

Future<void> _tap(WidgetTester t, String k) async {
  final f = find.byKey(ValueKey(k));
  await t.ensureVisible(f);
  await t.pump(const Duration(milliseconds: 300));
  await t.tap(f);
  await t.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(() async {
    _storage = await kitGoldenSetUp();
    for (final f in Directory('docs/hubs/strings').listSync().whereType<File>()) {
      if (f.path.endsWith('.json')) translation.addAll(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
    }
  });

  testWidgets('today', (t) async {
    await kitRender(
        t,
        'u3b_today',
        () => _area(QuranTodayView(today: _today, surahName: _names, onStart: (_) {}, onReview: _f, onTest: _f, onPlans: _f), 'hub_q_today'.tr),
        storage: _storage);
    Widget memo() => QuranMemoSession(ayat: _base.plans.first.ayat, basmala: _base.basmala, api: QuranHubApi(), index: _index);
    await kitRender(t, 'u3b_memo_1', memo, storage: _storage, modes: [false]);
    await kitRender(t, 'u3b_memo_3', memo, storage: _storage, langs: ['ar'], act: (t) async {
      await _tap(t, 'v5.path.memorized');
      await _tap(t, 'v5.path.memorized');
    });
  });

  testWidgets('test', (t) async {
    await kitRender(
        t,
        'u3b_test_pick',
        () => _area(
            QuranTestPicker(index: _index, due: 12, learnedToday: 2, plans: QuranHubProgress.fromJson(_bodies[16]).plans, onStart: (_, _) {}),
            'hub_q_test'.tr),
        storage: _storage);
    for (final (i, k) in ['word', 'next', 'order', 'surah'].indexed) {
      await kitRender(t, 'u3b_test_$k', () => _session([i, 1, 2]), storage: _storage, langs: i == 0 ? ['ar', 'en'] : ['ar'], modes: i == 0 ? [false, true] : [false],
          act: (t) async {
        for (final o in i == 2 ? [3, 2] : [1]) {
          await _tap(t, 'quran.q.option.$o');
        }
      });
    }
    await kitRender(t, 'u3b_test_result', () => _session([0, 1, 2, 3]), storage: _storage, act: (t) async {
      await _tap(t, 'quran.q.option.1');
      await _tap(t, 'quran.q.next');
      await _tap(t, 'quran.q.option.2');
      await _tap(t, 'quran.q.next');
      await _tap(t, 'quran.q.skip');
      await _tap(t, 'quran.q.option.2');
      await _tap(t, 'quran.q.next');
    });
  });

  testWidgets('review', (t) async {
    final p = QuranHubProgress.fromJson({
      ..._bodies[16] as Map<String, dynamic>,
      'surahs': const [
        {'surah': 67, 'card_ayahs': 12, 'due': 5, 'weak': 3},
        {'surah': 112, 'card_ayahs': 4, 'due': 0, 'weak': 1},
        {'surah': 113, 'card_ayahs': 5, 'due': 0, 'weak': 0},
      ],
      'cards': const {'total': 21, 'due': 5, 'weak': 4},
    });
    await kitRender(
        t, 'u3b_review', () => _area(QuranReviewView(own: p, surahName: _names, onStart: _f, onSurah: (_) {}, onTest: _f), 'hub_q_review_title'.tr),
        storage: _storage);
  });

  testWidgets('learn', (t) async {
    // placeholders, not facts: the real notes are the team's
    List<QuranNote> notes() => AppConfig.lang == 'ar'
        ? const [
            QuranNote(id: 1, refNo: 67, title: 'عنوان المعلومة', body: 'نص تجريبي يكتبه الفريق هنا، ويظهر كما أُرسل تماماً.', sourceRef: 'اسم الكتاب، رقم الصفحة'),
            QuranNote(id: 2, refNo: 67, ayahFrom: 2, ayahTo: 4, kind: 'tajweed', title: 'عنوان الحكم', body: 'نص تجريبي لحكم من أحكام القراءة.'),
          ]
        : const [
            QuranNote(id: 1, refNo: 67, title: 'Note title', body: 'Sample text the team writes here, shown exactly as it was sent.', sourceRef: 'Book name, page number'),
            QuranNote(id: 2, refNo: 67, ayahFrom: 2, ayahTo: 4, kind: 'tajweed', title: 'Rule title', body: 'Sample text of a reading rule.'),
          ];
    await kitRender(
        t,
        'u3b_learn',
        () => _area(QuranNotesView(place: const QuranPlace.surah(67), index: _index, notes: notes(), onChange: _f, onRead: _f), 'hub_q_learn'.tr),
        storage: _storage);
  });
}
