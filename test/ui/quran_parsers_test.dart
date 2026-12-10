// The Quran models against answers that are not what was promised: every field of every REAL payload
// (test/fixtures/hubs/quran.json, quran_reader.json) is replaced, one at a time, by a null, a wrong type, an empty
// list … or left out, and the parser must still answer a model: a broken field is a default, never a crash on the
// student's screen. And what a good answer means: places, the reading place kept per person, the plan in words.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/offline/sync/local_db.dart';
import 'package:flutter_education_app/core/offline/sync/outbox.dart';
import 'package:flutter_education_app/core/offline/sync/sync_status.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/quran/memo/plan_text.dart';
import 'package:flutter_education_app/features/quran/reader/quran_meanings.dart';
import 'package:flutter_education_app/features/quran/reader/quran_place.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'quran_test_kit.dart';

final List<Object?> _bodies = [for (final x in jsonDecode(File('test/fixtures/hubs/quran.json').readAsStringSync()) as List) (x as Map)['body']];

/// What a field may wrongly be.
const List<Object?> _odd = [
  null,
  '',
  'x',
  '12',
  -1,
  0,
  3.7,
  9007199254740993,
  true,
  false,
  <Object?>[],
  <String, Object?>{},
  [null],
  [1, 'a', <String, Object?>{}, null, <Object?>[]],
  {'a': null, 'surah': 'x', 'ayah': <Object?>[]},
];

Object? _copy(Object? v) => jsonDecode(jsonEncode(v));

/// Every path into [v] (maps by key, lists by their first two and last places).
Iterable<List<Object>> _paths(Object? v, [List<Object> at = const []]) sync* {
  if (v is Map) {
    for (final k in v.keys) {
      yield [...at, k as Object];
      yield* _paths(v[k], [...at, k]);
    }
  } else if (v is List) {
    for (final i in {0, 1, v.length - 1}.where((i) => i >= 0 && i < v.length)) {
      yield [...at, i];
      yield* _paths(v[i], [...at, i]);
    }
  }
}

/// [root] with what is at [path] replaced by [value] ([remove]: left out).
Object? _with(Object? root, List<Object> path, Object? value, {bool remove = false}) {
  final out = _copy(root);
  Object? node = out;
  for (final p in path.take(path.length - 1)) {
    node = p is int ? (node! as List)[p] : (node! as Map)[p];
  }
  final last = path.last;
  if (node is List) {
    remove ? node.removeAt(last as int) : node[last as int] = value;
  } else if (node is Map) {
    remove ? node.remove(last) : node[last] = value;
  }
  return out;
}

/// Parses [body] broken in every way; [use] reads what a screen reads. Answers how many answers were tried.
int _fuzz(String name, Object? body, void Function(Object? v) use) {
  var n = 0;
  void one(Object? v, String what) {
    n++;
    try {
      use(v);
    } catch (e, s) {
      fail('$name: $what → $e\n${s.toString().split('\n').take(6).join('\n')}');
    }
  }

  for (final v in _odd) {
    one(v, 'the whole answer is ${jsonEncode(v)}');
  }
  one(body, 'the real answer');
  for (final path in _paths(body)) {
    one(_with(body, path, null, remove: true), '${path.join('.')} is missing');
    for (final v in _odd) {
      one(_with(body, path, v), '${path.join('.')} = ${jsonEncode(v)}');
    }
  }
  return n;
}

String _names(int n) => 'S$n';

void main() {
  setUpAll(loadQuranStrings);
  setUp(() {
    AppConfig.lang = 'en';
    QuranReading.clear();
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(QuranReading.clear);

  group('odd answers never throw', () {
    test('the surah index', () {
      final n = _fuzz('surahs', _bodies[1], (v) {
        final x = QuranSurahIndex.fromJson(v);
        for (final s in x.surahs) {
          s.name.text;
          quranSurahFacts(s);
        }
        x.surah(1);
        quranPlaceTitle(const QuranPlace.surah(1), x);
        quranStoppedText(const QuranPlace(QuranReadBy.page, 3, surah: 2, ayah: 7), x);
        quranNames(x)(2);
      });
      expect(n, greaterThan(200));
    });

    test('a surah and a page (with and without audio)', () {
      for (final (name, body) in [('surah', _bodies[2]), ('page', _bodies[3]), ('reader surah_112', quranFx['surah_112']), ('reader page_604', quranFx['page_604'])]) {
        _fuzz(name, body, (v) {
          final p = QuranPassage.fromJson(v);
          for (final a in p.ayat) {
            a.ref;
            a.audio?.url;
            a.card?.box;
          }
          p.surah?.name.text;
          p.reciter?.name.text;
          p.attribution?.text;
        });
      }
      // every ayah with its audio, as a passage asked for with a reciter
      final withAudio = _copy(quranFx['surah_112'])! as Map;
      for (final a in withAudio['ayat'] as List) {
        (a as Map)['audio'] = {'url': 'https://a.test/x.mp3', 'start_ms': 0, 'end_ms': 4000, 'reciter': 'a'};
      }
      withAudio['reciter'] = {'key': 'a', 'name_ar': 'ا', 'name_en': 'A'};
      _fuzz('surah with audio', withAudio, (v) {
        for (final a in QuranPassage.fromJson(v).ayat) {
          a.audio?.url;
          a.audio?.wholeFile;
        }
      });
    });

    test('the hub switch, a plan, today, learned, a card', () {
      _fuzz('hub', _bodies[4], (v) => QuranHubState.fromJson(v).reminderKinds.length);
      _fuzz('plan', _bodies[5], (v) {
        final p = QuranMemoPlan.fromJson(v);
        quranPlanTitle(p, _names);
        quranPlanPlace(p);
        QuranMemoPlan.listFrom([v, v]);
        QuranMemoPlan.listFrom(v);
      });
      _fuzz('today', _bodies[6], (v) {
        final d = QuranToday.fromJson(v);
        for (final p in d.plans) {
          quranPlanTitle(p.plan, _names);
          p.ayat.length;
        }
        for (final a in d.due) {
          a.card?.dueAt;
        }
      });
      _fuzz('card', _bodies[8], (v) => QuranMemoCard.from(v)?.box);
    });

    test('a test: the four kinds, the draw, the result', () {
      for (final i in [9, 10, 11, 12]) {
        _fuzz('question $i', _bodies[i], (v) {
          final draw = QuranTestDraw.fromJson({'token': 'T', 'questions': [v]});
          for (final q in draw.questions) {
            q.supported;
          }
        });
      }
      _fuzz('draw', _bodies[13], (v) {
        final d = QuranTestDraw.fromJson(v);
        for (final q in d.questions) {
          expect(q.supported, isTrue, reason: 'a question the app cannot draw is left out, not shown broken');
        }
      });
      _fuzz('result', _bodies[15], (v) {
        final r = QuranTestResult.fromJson(v);
        for (final a in r.results) {
          a.toString();
        }
      });
    });

    test('progress', () {
      _fuzz('progress', _bodies[16], (v) {
        final p = QuranHubProgress.fromJson(v);
        p.byBox.length;
        for (final pl in p.plans) {
          quranPlanTitle(pl, _names);
        }
      });
    });

    test('meanings, an explanation, a source', () {
      final meanings = {
        'items': [
          {'surah': 112, 'ayah': 1, 'brief': 'b', 'words': 'w: m'},
          {'surah': 112, 'ayah': 2, 'brief': 'b2', 'words': null},
        ],
        'sources': {
          'brief': {'name_ar': 'ا', 'name_en': 'A', 'publisher_ar': 'ن', 'publisher_en': 'P', 'via': 'QuranEnc.com'},
          'words': {'name_ar': 'ب', 'name_en': 'B'},
        },
      };
      _fuzz('meanings', meanings, (v) {
        final m = QuranMeanings.fromJson(v);
        m.of(112, 1)?.brief;
        m.brief?.line;
        m.words?.line;
      });
      final tafsir = {
        'surah': 112,
        'ayah': 1,
        'full': 'f',
        'brief': 'b',
        'words': 'w',
        'sources': {
          'full': {'name_ar': 'ا', 'name_en': 'A', 'publisher_en': 'P'},
          'words': {'name_en': 'B'},
        },
      };
      _fuzz('tafsir', tafsir, (v) {
        final t = QuranTafsir.fromJson(v);
        for (final s in t.sources) {
          s.line;
        }
      });
    });

    test('a kept reading place', () {
      _fuzz('place', const QuranPlace(QuranReadBy.page, 604, surah: 112, ayah: 3).toJson(), (v) {
        final p = QuranPlace.from(v);
        if (p != null) {
          expect(p.number, greaterThan(0));
          p.neighbour(1);
          p.neighbour(-1);
        }
      });
    });
  });

  group('what a good answer means', () {
    test('meanings: an ayah with nothing to say is left out; texts are trimmed, the map is by surah:ayah', () {
      final m = QuranMeanings.fromJson({
        'items': [
          {'surah': 2, 'ayah': 1, 'brief': '  the meaning  ', 'words': ' '},
          {'surah': 2, 'ayah': 2, 'brief': null, 'words': ''},
          {'surah': '2', 'ayah': 3, 'brief': 'a string is not a surah number'},
          {'surah': 2, 'ayah': 4, 'words': 'w: m'},
        ],
        'sources': {'brief': {'name_ar': 'المختصر', 'name_en': '', 'publisher_ar': 'مركز', 'via': 'QuranEnc.com'}},
      });
      expect(m.items.keys, ['2:1', '2:4']);
      expect(m.of(2, 1)!.brief, 'the meaning');
      expect(m.of(2, 1)!.words, isNull);
      expect(m.of(2, 2), isNull);
      expect(m.of(2, 4)!.brief, isNull);
      // the source falls back to the other language, and is one line
      expect(m.brief!.name, 'المختصر');
      expect(m.brief!.line, 'المختصر — مركز (QuranEnc.com)');
      expect(m.words, isNull);
    });

    test('an explanation names the works it shows, and only those', () {
      final both = QuranTafsir.fromJson({
        'surah': 2, 'ayah': 255, 'full': 'f', 'words': 'w',
        'sources': {'full': {'name_en': 'Full'}, 'words': {'name_en': 'Words'}, 'brief': {'name_en': 'Brief'}},
      });
      expect([for (final s in both.sources) s.name], ['Full', 'Words']);
      final noWords = QuranTafsir.fromJson({'surah': 2, 'ayah': 255, 'full': 'f', 'sources': {'full': {'name_en': 'Full'}, 'words': {'name_en': 'Words'}}});
      expect([for (final s in noWords.sources) s.name], ['Full'], reason: 'no words shown = their work is not named');
      expect(QuranTafsir.fromJson(null).full, '');
    });

    test('a source line in both languages', () {
      const j = {'name_ar': 'التفسير الميسر', 'name_en': 'Al-Muyassar', 'publisher_ar': 'مجمع الملك فهد', 'publisher_en': 'King Fahd Complex', 'via': 'QuranEnc.com'};
      AppConfig.lang = 'ar';
      expect(QuranSource.fromJson(j).line, 'التفسير الميسر — مجمع الملك فهد (QuranEnc.com)');
      AppConfig.lang = 'en';
      expect(QuranSource.fromJson(j).line, 'Al-Muyassar — King Fahd Complex (QuranEnc.com)');
      expect(QuranSource.fromJson(const {'name_en': 'Only a name'}).line, 'Only a name');
    });

    test('a place: its json round trip, the ends of the mushaf, and what is not a place', () {
      for (final p in [
        const QuranPlace.surah(1),
        const QuranPlace.surah(114, ayah: 6),
        const QuranPlace.page(604),
        const QuranPlace.juz(30),
        const QuranPlace(QuranReadBy.page, 3, surah: 2, ayah: 17),
        const QuranPlace(QuranReadBy.juz, 1, surah: 1, ayah: 1),
      ]) {
        expect(QuranPlace.from(jsonDecode(jsonEncode(p.toJson()))), p);
      }
      for (final bad in [
        {'by': 'surah', 'number': 0},
        {'by': 'surah', 'number': 115},
        {'by': 'page', 'number': 605},
        {'by': 'juz', 'number': 31},
        {'by': 'juz', 'number': -1},
        {'by': 'hizb', 'number': 1},
        {'number': 5},
        {'by': 'surah'},
      ]) {
        expect(QuranPlace.from(bad), isNull, reason: '$bad');
      }
      for (final by in QuranReadBy.values) {
        final last = switch (by) { QuranReadBy.surah => 114, QuranReadBy.page => 604, QuranReadBy.juz => 30 };
        expect(QuranPlace(by, 1).neighbour(-1), isNull, reason: 'nothing before the first $by');
        expect(QuranPlace(by, last).neighbour(1), isNull, reason: 'nothing after the last $by');
        expect(QuranPlace(by, 1).neighbour(1), QuranPlace(by, 2));
        expect(QuranPlace(by, last).neighbour(-1), QuranPlace(by, last - 1));
        // the neighbour starts at its beginning, not at the ayah of the place before
        expect(QuranPlace(by, 5, surah: 2, ayah: 9).neighbour(1), QuranPlace(by, 6));
      }
      expect(const QuranPlace.page(600).neighbour(1, pages: 600), isNull, reason: 'a mushaf with another page count');
      expect(const QuranPlace.surah(2).at(2, 255), const QuranPlace.surah(2, ayah: 255));
      expect(const QuranPlace.surah(2, ayah: 1) == const QuranPlace.surah(2, ayah: 2), isFalse);
    });

    test('a place in words, both languages', () {
      AppConfig.lang = 'en';
      expect(quranPlaceTitle(const QuranPlace.page(604), null), 'hub_q_page_n'.tr.replaceAll('{n}', '604'));
      expect(quranPlaceTitle(const QuranPlace.surah(112), quranFxIndex), contains(quranFxIndex.surah(112)!.name.en));
      expect(quranPlaceTitle(const QuranPlace.surah(112), null), contains('112'), reason: 'the number while the names are not loaded');
      final stopped = quranStoppedText(const QuranPlace(QuranReadBy.page, 604, surah: 112, ayah: 3), quranFxIndex);
      expect(stopped, contains('604'));
      expect(stopped, contains(quranFxIndex.surah(112)!.name.en));
      expect(stopped, contains('3'));
      AppConfig.lang = 'ar';
      expect(quranPlaceTitle(const QuranPlace.surah(112), quranFxIndex), contains(quranFxIndex.surah(112)!.name.ar));
      expect(quranAyatText(1), 'آية واحدة');
      expect(quranAyatText(2), 'آيتان');
      expect(quranAyatText(7), contains('آيات'));
      expect(quranAyatText(11), contains('آية'));
    });

    test('a plan in words and where reading it goes on', () {
      AppConfig.lang = 'en';
      QuranMemoPlan plan(String scope, int a, int b, {({int surah, int ayah})? next}) => QuranMemoPlan(id: 1, scope: scope, fromNo: a, toNo: b, next: next);
      expect(quranPlanTitle(plan('surah', 67, 67), _names), quranSurahTitle('S67'));
      expect(quranPlanTitle(plan('surah', 112, 114), _names), allOf(contains('S112'), contains('S114')));
      expect(quranPlanTitle(plan('pages', 1, 5), _names), allOf(contains('1'), contains('5')));
      expect(quranPlanTitle(plan('juz', 30, 30), _names), 'hub_q_juz_n'.tr.replaceAll('{n}', '30'));
      expect(quranPlanTitle(plan('nonsense', 3, 3), _names), isNotEmpty, reason: 'an unknown scope still has a name');
      expect(quranPlanPlace(plan('surah', 67, 67, next: (surah: 67, ayah: 12))), const QuranPlace.surah(67, ayah: 12));
      expect(quranPlanPlace(plan('pages', 5, 9)), const QuranPlace.page(5));
      expect(quranPlanPlace(plan('juz', 29, 30)), const QuranPlace.juz(29));
      expect(quranPlanPlace(plan('surah', 110, 114)), const QuranPlace.surah(110));
    });

    test('a test draw keeps only questions the app can draw; the answers\' shape per kind', () {
      final qs = [for (final i in [9, 10, 11, 12]) _bodies[i]];
      final draw = QuranTestDraw.fromJson({
        'token': 'T',
        'questions': [
          ...qs,
          {'key': 'future:1:1', 'kind': 'a_kind_from_the_future', 'surah': 1, 'ayah': 1},
          {'key': 'missing_word:1:1', 'kind': 'missing_word', 'surah': 1, 'ayah': 1, 'words': <String>[], 'index': 0, 'options': <String>[]},
          {'key': 'next_ayah:1:1', 'kind': 'next_ayah', 'surah': 1, 'ayah': 1, 'options': ['only one']},
        ],
      });
      expect(draw.token, 'T');
      expect([for (final q in draw.questions) q.kind], ['missing_word', 'next_ayah', 'order', 'which_surah']);
      expect(QuranTestDraw.fromJson(const {'token': 'T', 'questions': []}).questions, isEmpty);
    });
  });

  group('whose reading place', () {
    late LocalDb db;
    void person(int id) => Outbox.instance = Outbox(open: () async => db, userId: () async => id, available: () => true, status: SyncStatus());
    Future<void> written() => Future<void>.delayed(const Duration(milliseconds: 20));

    setUp(() {
      db = MemoryLocalDb();
      final before = Outbox.instance;
      addTearDown(() => Outbox.instance = before);
      person(3);
    });

    test('in memory it is one person\'s: another id reads nothing, and writing as another drops the first', () {
      QuranReading.stoppedAt('3', const QuranPlace.surah(67, ayah: 5));
      QuranReading.keepSize('3', 4);
      QuranReading.keepPaper('3', QuranPaper.cream);
      expect(QuranReading.placeOf('3'), const QuranPlace.surah(67, ayah: 5));
      expect(QuranReading.sizeOf('3'), 4);
      expect(QuranReading.paperOf('3'), QuranPaper.cream);
      for (final other in ['4', '30', '03', ' 3', '', null]) {
        expect(QuranReading.placeOf(other), isNull, reason: '"$other"');
        expect(QuranReading.sizeOf(other), isNull, reason: '"$other"');
        expect(QuranReading.paperOf(other), isNull, reason: '"$other"');
      }
      QuranReading.keepSize('4', 1);
      expect(QuranReading.sizeOf('4'), 1);
      expect(QuranReading.placeOf('4'), isNull, reason: 'the first person\'s place did not become the second\'s');
      expect(QuranReading.paperOf('4'), isNull);
      expect(QuranReading.placeOf('3'), isNull, reason: 'one owner at a time');
    });

    test('a guest (no owner) keeps nothing and breaks nothing', () {
      QuranReading.stoppedAt(null, const QuranPlace.surah(2));
      QuranReading.keepSize(null, 3);
      QuranReading.keepPaper(null, QuranPaper.dark);
      expect(QuranReading.placeOf(null), isNull);
      expect(QuranReading.sizeOf(null), isNull);
      expect(QuranReading.paperOf(null), isNull);
    });

    test('a restart brings back the place, the size, the colour and the hidden meanings: to the same person only', () async {
      QuranReading.stoppedAt('3', const QuranPlace(QuranReadBy.page, 604, surah: 112, ayah: 3));
      QuranReading.keepSize('3', 7);
      QuranReading.keepPaper('3', QuranPaper.dusk);
      QuranReading.keepMeaningOff(true);
      await written();
      QuranReading.clear(); // the app was closed
      expect(QuranReading.meaningOff, isFalse);
      await QuranReading.restore('3');
      expect(QuranReading.placeOf('3'), const QuranPlace(QuranReadBy.page, 604, surah: 112, ayah: 3));
      expect(QuranReading.sizeOf('3'), 7);
      expect(QuranReading.paperOf('3'), QuranPaper.dusk);
      expect(QuranReading.meaningOff, isTrue);
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty, reason: 'never in the shared preferences');

      // the next person on this device
      QuranReading.clear();
      person(4);
      await QuranReading.restore('4');
      expect(QuranReading.placeOf('4'), isNull);
      expect(QuranReading.sizeOf('4'), isNull);
      expect(QuranReading.paperOf('4'), isNull);
      expect(QuranReading.meaningOff, isFalse, reason: 'a choice the second person never made');
    });

    test('what happened in this run is newer than what was kept', () async {
      QuranReading.stoppedAt('3', const QuranPlace.surah(2, ayah: 1));
      QuranReading.keepSize('3', 2);
      await written();
      QuranReading.clear();
      QuranReading.stoppedAt('3', const QuranPlace.surah(36, ayah: 4));
      await QuranReading.restore('3');
      expect(QuranReading.placeOf('3'), const QuranPlace.surah(36, ayah: 4), reason: 'not overwritten by the older place');
      expect(QuranReading.sizeOf('3'), 2, reason: 'what was not touched in this run comes back');
    });

    test('a kept size or colour that is not one of ours is ignored', () async {
      QuranReading.keepSize('3', 999);
      await written();
      QuranReading.clear();
      await QuranReading.restore('3');
      expect(QuranReading.sizeOf('3'), isNull);
      QuranReading.keepSize('3', -2);
      await written();
      QuranReading.clear();
      await QuranReading.restore('3');
      expect(QuranReading.sizeOf('3'), isNull);
    });

    test('showing the meanings again is kept too', () async {
      QuranReading.keepMeaningOff(true);
      await written();
      QuranReading.keepMeaningOff(false);
      await written();
      QuranReading.clear();
      await QuranReading.restore('3');
      expect(QuranReading.meaningOff, isFalse);
    });

    test('the sizes are the reader\'s nine, rising, up to 72; the two starts are steps of it', () {
      expect(QuranTextSize.steps, [18, 22, 26, 30, 36, 44, 52, 60, 72]);
      expect(QuranTextSize.phone < QuranTextSize.wide, isTrue);
      expect(QuranTextSize.wide < QuranTextSize.steps.length, isTrue);
    });
  });
}
