// v5 G7: the learning paths (lib/features/games/paths/). The map (stage order and locks, the juz roll-up, the
// reviews due), the memorise page (the highlight follows the playing ayah, speed and repeat go through GameAudio,
// the text is read-only and in the Quran role), the recite page (the self-check without a microphone, a take with
// one), the entry cards, and "no overflow" for every screen.
//
// The ayat are the fixture's (copied by script from the vendored Tanzil file): no test types Quran text.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/display/app_fonts.dart';
import 'package:flutter_education_app/features/games/bases/stage_kit.dart' show kQuranScale;
import 'package:flutter_education_app/features/games/core/game_audio.dart';
import 'package:flutter_education_app/features/games/core/recitation_cache.dart';
import 'package:flutter_education_app/features/games/paths/memorize_stage.dart';
import 'package:flutter_education_app/features/games/paths/path_kit.dart';
import 'package:flutter_education_app/features/games/paths/path_player.dart';
import 'package:flutter_education_app/features/games/paths/path_recorder.dart';
import 'package:flutter_education_app/features/games/paths/paths_api.dart';
import 'package:flutter_education_app/features/games/paths/paths_entry.dart';
import 'package:flutter_education_app/features/games/paths/quran_path_page.dart';
import 'package:flutter_education_app/features/games/paths/recite_stage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';
import 'v4_quran_font_test.dart' show hardAyat;

class FakeVoice implements AudioVoice, RatedVoice {
  final plays = <({AudioRef ref, int startMs})>[];
  final rates = <double>[];
  int stops = 0;
  final pos = StreamController<int>.broadcast();
  final done = StreamController<void>.broadcast();

  @override
  Future<void> play(AudioRef ref, {int startMs = 0, double volume = 1}) async => plays.add((ref: ref, startMs: startMs));
  @override
  Future<void> setRate(double rate) async => rates.add(rate);
  @override
  Future<void> setVolume(double v) async {}
  @override
  Future<void> stop() async => stops++;
  @override
  Stream<int> get positionMs => pos.stream;
  @override
  Stream<int> get durationMs => const Stream<int>.empty();
  @override
  Stream<void> get completed => done.stream;
  @override
  Future<void> dispose() async {}
}

class NoCache extends RecitationCache {
  NoCache() : super(root: () async => Directory.systemTemp, fetch: (u, f) async {});
  @override
  Future<File?> cached(String reciter, String url) async => null;
  @override
  Future<File?> ensure(String reciter, String url) async => null;
}

class FakeRecorder implements PathRecorder {
  FakeRecorder({this.allow = true});
  final bool allow;
  final started = <String>[];
  int stopped = 0;

  @override
  Future<bool> start(String name) async {
    if (allow) started.add(name);
    return allow;
  }

  @override
  Future<String?> stop() async {
    stopped++;
    return '/tmp/${started.last}.m4a';
  }

  @override
  Future<void> dispose() async {}
}

class FakePathsApi extends PathsApi {
  FakePathsApi({this.quran, this.nahw, this.one, this.fail, this.pass = true}) : super(api: ApiClient());
  final bool pass;
  final PathList? quran, nahw;
  final PathDetail? one;
  final Object? fail;
  final kinds = <String>[];
  final done = <({int id, int stage, String clientId, List<int>? checks})>[];

  @override
  Future<PathList> list({String kind = 'quran'}) async {
    kinds.add(kind);
    if (fail != null) throw fail!;
    return (kind == 'nahw' ? nahw : quran)!;
  }

  @override
  Future<PathDetail> detail(int id, {String? reciter}) async => one!;

  @override
  Future<StageDoneResult> stageDone(int id, int stage, {required String clientId, List<int>? selfCheck}) async {
    done.add((id: id, stage: stage, clientId: clientId, checks: selfCheck));
    return StageDoneResult(stage: 2, passed: pass, stageStars: pass ? 2 : 0, stageReached: 2, stars: 5, starsMax: 12);
  }
}

/// The basmala as the server stores it (ayah 1:1 of the fixture).
String basmalaText() => hardAyat().firstWhere((a) => a.$1 == 1 && a.$2 == 1).$3;

/// Surah 112 of the fixture, as `GET /games/paths/{id}` answers it (one surah file, a window per ayah). The Tanzil
/// file writes the basmala in front of ayah 1; the server stores ayah 1 without it (the split rule) and sends the
/// basmala on its own, so the fixture line is cut the same way here.
List<(int, int, String)> ikhlas() {
  final b = basmalaText();
  return [
    for (final a in hardAyat())
      if (a.$1 == 112) (a.$1, a.$2, a.$2 == 1 && a.$3.startsWith('$b ') ? a.$3.substring(b.length + 1) : a.$3),
  ];
}

Map<String, dynamic> stage(int n, String key, {bool locked = false, bool passed = false, int stars = 0, int? gameId}) =>
    {'stage': n, 'key': key, 'game_id': gameId ?? 900 + n, 'template': n > 2 ? 'verse_builder' : null, 'locked': locked, 'passed': passed, 'stars': stars};

Map<String, dynamic> pathJson(int id, {int juz = 30, int surah = 112, int reached = 1, bool done = false, bool due = false, String? dueAt}) => {
      'id': id,
      'key': 'quran-$surah',
      'kind': 'quran',
      'title_ar': 'سورة رقم $surah',
      'title_en': 'Surah number $surah',
      'ref': {'surah': surah, 'from_ayah': 1, 'to_ayah': 4, 'scope': 'surah'},
      'juz': juz,
      'sort': id,
      'ayat': 4,
      'stage_reached': done ? 4 : reached,
      'stars': done ? 12 : 3 * reached,
      'stars_max': 12,
      'done': done,
      'box': done ? 1 : 0,
      'review_due_at': dueAt,
      'review_due': due,
      'stages': [
        for (final (i, k) in const ['memorize', 'recite', 'complete', 'mastery'].indexed)
          stage(i + 1, k, passed: done || i < reached, locked: !done && i > reached, stars: done || i < reached ? 3 : 0),
      ],
    };

Map<String, dynamic> listJson({int more = 0}) => {
      'kind': 'quran',
      'review_due': 1,
      'items': [
        pathJson(1, juz: 29, surah: 67),
        pathJson(2, juz: 30, surah: 112, reached: 1),
        pathJson(3, juz: 30, surah: 113, done: true, due: true, dueAt: '2026-11-30T08:00:00'),
        pathJson(4, juz: 30, surah: 114, done: true, dueAt: '2026-12-20T08:00:00+00:00'),
        for (var i = 0; i < more; i++) pathJson(10 + i, juz: 30, surah: 80 + i, reached: i % 4),
      ],
      'juz': [
        {'juz': 29, 'stars': 3, 'stars_max': 12, 'done': 0, 'total': 1},
        {'juz': 30, 'stars': 27, 'stars_max': 36, 'done': 2, 'total': 3},
      ],
    };

Map<String, dynamic> nahwJson() => {
      'kind': 'nahw',
      'review_due': 0,
      'juz': <Object>[],
      'items': [
        for (var i = 0; i < 5; i++)
          {
            'id': 50 + i,
            'key': 'nahw-${7 + i}',
            'kind': 'nahw',
            'title_ar': 'المبتدأ والخبر في الجملة الاسمية $i',
            'title_en': 'The subject and the predicate of a nominal sentence $i',
            'ref': {'lesson_id': 7 + i, 'level_id': 1, 'level_key': 'a1'},
            'stage_reached': i % 4,
            'stars': i % 4,
            'stars_max': 3,
            'done': i % 4 == 3,
            'lesson': {'id': 7 + i, 'level_id': 1},
            'stages': [
              {'stage': 1, 'key': 'example', 'count': 2, 'skipped': false, 'locked': false, 'passed': i % 4 >= 1, 'stars': i % 4 >= 1 ? 3 : 0, 'game_id': null, 'template': null},
              {'stage': 2, 'key': 'practice', 'count': 0, 'skipped': i == 4, 'locked': i % 4 < 1, 'passed': i % 4 >= 2, 'stars': 2, 'game_id': null, 'template': null},
              {'stage': 3, 'key': 'test', 'count': 4, 'skipped': false, 'locked': i % 4 < 2, 'passed': i % 4 >= 3, 'stars': 1, 'game_id': null, 'template': null},
            ],
          },
      ],
    };

PathDetail detail({bool audio = true, List<(int, int, String)>? ayat, bool basmala = true}) {
  final rows = ayat ?? ikhlas();
  return PathDetail.fromJson({
    ...pathJson(2),
    'ayat': [
      for (final (i, a) in rows.indexed)
        {
          'surah': a.$1,
          'ayah': a.$2,
          'text': a.$3,
          'words': a.$3.split(' '),
          'juz': 30,
          'checksum': 'x',
          'audio': audio ? {'url': 'https://cdn.example/r/112.mp3', 'start_ms': i * 4000, 'end_ms': i * 4000 + 3900, 'reciter': 'husary'} : null,
        },
    ],
    'ayat_count': rows.length,
    'basmala': basmala ? basmalaText() : null,
    'surah': {'number': 112, 'name_ar': 'الإخلاص', 'name_en': 'Al-Ikhlas', 'ayat': 4},
    'reciter': {'key': 'husary', 'name_ar': 'الحصري', 'name_en': 'Al-Husary'},
    'attribution': {'text': 'Tanzil.net', 'url': 'https://tanzil.net'},
  });
}

Color? rowColor(WidgetTester tester, int i) =>
    (tester.widget<AnimatedContainer>(find.byKey(ValueKey('v5.path.ayah.row.$i'))).decoration as BoxDecoration?)?.color;

/// Lets the audio's own futures run, then draws. (GameAudio awaits `StreamSubscription.cancel()`, whose future
/// belongs to the root zone: under the test's fake clock it only completes inside `runAsync`.)
Future<void> settle(WidgetTester tester, [int n = 4]) async {
  for (var i = 0; i < n; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 4)));
    await tester.pump(const Duration(milliseconds: 60));
  }
}

/// The drawn text of an ayah (the [AyahText] with [key]): its spans, not the number mark.
Text ayahText(WidgetTester tester, String key) => tester.widget<Text>(
    find.descendant(of: find.byKey(ValueKey(key)), matching: find.byWidgetPredicate((w) => w is Text && w.textSpan != null)));

void phone(WidgetTester tester, [Size size = const Size(420, 900)]) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);

  late FakeVoice voice;
  final audio = GameAudio.instance;

  setUp(() async {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
    await audio.reset();
    voice = FakeVoice();
    audio
      ..voiceFactory = (() => voice)
      ..cache = NoCache();
  });
  tearDown(() => audio.reset());

  group('models', () {
    test('the list: stages, the juz roll-up, a zone-less review stamp is UTC', () {
      final l = PathList.fromJson(listJson());
      expect(l.reviewDue, 1);
      expect(l.items.length, 4);
      expect([for (final s in l.items[1].stages) s.key], ['memorize', 'recite', 'complete', 'mastery']);
      expect([for (final s in l.items[1].stages) s.locked], [false, false, true, true]);
      expect(l.items[1].nextStage!.key, 'recite');
      expect(l.items[2].reviewDueAt, DateTime.utc(2026, 11, 30, 8));
      expect(l.items[3].reviewDueAt, DateTime.utc(2026, 12, 20, 8));
      expect(l.juz.last.stars, 27);
      expect(l.juz.last.progress, closeTo(0.75, 0.001));
    });

    test('a Nahw path names its lesson; a skipped stage is not the next one', () {
      final l = PathList.fromJson(nahwJson());
      expect(l.items.first.lessonId, 7);
      expect(l.items.first.nextStage!.key, 'example');
      expect(l.items[4].stages[1].skipped, isTrue);
    });

    test('the detail keeps every ayah text byte for byte', () {
      final d = detail();
      expect([for (final a in d.ayat) a.text], [for (final a in ikhlas()) a.$3]);
      expect(d.ayat[1].audio!.startMs, 4000);
      expect(d.ayat[1].audio!.ref, '112:2');
      expect(d.attributionText, 'Tanzil.net');
      expect(d.reciterKey, 'husary');
    });

    test('the hide-words mode only ever splits the text at its own spaces', () {
      for (final (_, _, text) in hardAyat()) {
        for (var level = 0; level <= kHideAll; level++) {
          final spans = AyahText.spans(text, hide: level, faded: const TextStyle());
          expect(spans.map((s) => s.toPlainText()).join(), text);
        }
      }
      expect(ayahWordHidden(0, 3), isFalse);
      expect(ayahWordHidden(0, kHideAll), isTrue);
      expect([for (var i = 0; i < 6; i++) ayahWordHidden(i, 1)].where((h) => h).length, 2);
    });
  });

  group('the map', () {
    testWidgets('stages in order with their locks; juz 30 first; the juz roll-up; the reviews due', (tester) async {
      phone(tester, const Size(420, 2400));
      final staged = <String>[];
      final reviewed = <int>[];
      await tester.pumpWidget(layoutHost(
        QuranPathView(
          data: PathList.fromJson(listJson()),
          onStage: (p, s) => staged.add('${p.id}:${s.key}'),
          onReview: (p) => reviewed.add(p.id),
        ),
        scale: 1,
      ));
      await settle(tester);

      // surah 112: memorise passed, recite open, the two levels locked
      final card = find.byKey(const ValueKey('v5.path.card.2'));
      final nodes = tester.widgetList<PathStageNode>(find.descendant(of: card, matching: find.byType(PathStageNode))).toList();
      expect([for (final n in nodes) n.stage.key], ['memorize', 'recite', 'complete', 'mastery']);
      expect([for (final n in nodes) n.stage.locked], [false, false, true, true]);
      expect(find.descendant(of: card, matching: find.byIcon(Icons.lock_rounded)), findsNWidgets(2));
      expect(find.descendant(of: card, matching: find.byIcon(Icons.mic_rounded)), findsOneWidget);
      // the rail runs with the reading direction: stage 1 leads
      final x1 = tester.getCenter(find.descendant(of: card, matching: find.byKey(const ValueKey('v5.path.stage.1')))).dx;
      final x4 = tester.getCenter(find.descendant(of: card, matching: find.byKey(const ValueKey('v5.path.stage.4')))).dx;
      expect(x1, lessThan(x4));

      await tester.tap(find.descendant(of: card, matching: find.byKey(const ValueKey('v5.path.stage.2'))));
      await tester.tap(find.descendant(of: card, matching: find.byKey(const ValueKey('v5.path.stage.4'))));
      expect(staged, ['2:recite', '2:mastery']);

      // juz 30 above juz 29, each with its totals
      final j30 = find.byKey(const ValueKey('v5.path.juz.30')), j29 = find.byKey(const ValueKey('v5.path.juz.29'));
      expect(tester.getTopLeft(j30).dy, lessThan(tester.getTopLeft(j29).dy));
      expect(find.descendant(of: j30, matching: find.text('27 / 36')), findsOneWidget);
      expect(find.descendant(of: j30, matching: find.text('2 of 3 complete')), findsOneWidget);
      expect(find.descendant(of: j29, matching: find.text('3 / 12')), findsOneWidget);

      // spaced repetition: only the passage whose day came, above the juz
      final review = find.byKey(const ValueKey('v5.path.review'));
      expect(review, findsOneWidget);
      expect(tester.getTopLeft(review).dy, lessThan(tester.getTopLeft(j30).dy));
      expect(find.descendant(of: review, matching: find.text('Surah number 113')), findsOneWidget);
      expect(find.descendant(of: review, matching: find.text('Surah number 114')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('v5.path.review.3')));
      expect(reviewed, [3]);
      // a finished passage that is not due yet says when it comes back
      expect(find.textContaining('Next review'), findsOneWidget);
    });

    testWidgets('no review section when nothing is due', (tester) async {
      final j = listJson();
      (j['items'] as List)[2] = pathJson(3, surah: 113, done: true, dueAt: '2027-01-01T00:00:00');
      await tester.pumpWidget(layoutHost(QuranPathView(data: PathList.fromJson(j)), scale: 1));
      await settle(tester);
      expect(find.byKey(const ValueKey('v5.path.review')), findsNothing);
    });

    testWidgets('a stage reads as stage, name, state and stars', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(layoutHost(
        PathStageRail(stages: PathList.fromJson(listJson()).items[1].stages, onStage: (_) {}),
        scale: 1,
      ));
      await settle(tester);
      expect(find.bySemanticsLabel('Stage 1, Memorise, done, 3 of 3 stars'), findsOneWidget);
      expect(find.bySemanticsLabel('Stage 2, Recite, open'), findsOneWidget);
      expect(find.bySemanticsLabel('Stage 3, Complete, locked'), findsOneWidget);
      // every stage is a 48 dp target
      for (final e in find.byType(PathStageNode).evaluate()) {
        expect(e.size!.height, greaterThanOrEqualTo(48));
        expect(e.size!.width, greaterThanOrEqualTo(48));
      }
      handle.dispose();
    });

    testWidgets('the page: the Quran tab first, the Nahw tab loads on demand, a switched-off feature says so', (tester) async {
      phone(tester);
      final api = FakePathsApi(quran: PathList.fromJson(listJson()), nahw: PathList.fromJson(nahwJson()));
      await tester.pumpWidget(layoutHost(LearningPathsPage(api: api, showNahw: true), scale: 1, scaffold: false));
      await settle(tester);
      expect(api.kinds, ['quran']);
      expect(find.byKey(const ValueKey('v5.path.quran')), findsOneWidget);
      await tester.tap(find.text(translate('v5_path_tab_nahw')));
      await settle(tester);
      expect(api.kinds, ['quran', 'nahw']);
      expect(find.byKey(const ValueKey('v5.path.nahw.50')), findsOneWidget);

      final off = FakePathsApi(fail: const ApiException(statusCode: 403, message: 'off', code: 'feature_disabled'));
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(layoutHost(LearningPathsPage(api: off, showNahw: true), scale: 1, scaffold: false));
      await settle(tester);
      expect(find.text(translate('v5_path_off')), findsOneWidget);
      expect(find.text(translate('v5_path_tab_nahw')), findsNothing);
    });
  });

  group('memorise', () {
    Future<PathPlayer> open(WidgetTester tester, {PathDetail? d, VoidCallback? onDone}) async {
      phone(tester, const Size(420, 1400));
      final det = d ?? detail();
      final player = PathPlayer()..load(det.ayat, reciter: det.reciterKey);
      addTearDown(player.dispose);
      await tester.pumpWidget(layoutHost(MemorizeView(detail: det, player: player, onDone: onDone, canDownload: false), scale: 1));
      await settle(tester);
      return player;
    }

    testWidgets('the highlight follows the playing ayah', (tester) async {
      final player = await open(tester);
      expect(player.current, isNull);
      expect(rowColor(tester, 0)!.a, 0);

      await tester.tap(find.byKey(const ValueKey('v5.path.play')));
      await settle(tester);
      expect(player.playing, isTrue);
      expect(voice.plays.single.startMs, 0);
      expect(rowColor(tester, 0)!.a, greaterThan(0));
      expect(rowColor(tester, 1)!.a, 0);

      // the reciter's clock passes the first ayah's end_ms: the second one is highlighted
      voice.pos.add(3900);
      await settle(tester);
      expect(player.current, 1);
      expect(voice.plays.last.startMs, 4000);
      expect(rowColor(tester, 0)!.a, 0);
      expect(rowColor(tester, 1)!.a, greaterThan(0));

      voice.pos.add(7900);
      await settle(tester);
      expect(player.current, 2);

      // pause keeps the place; play goes on from it
      await tester.tap(find.byKey(const ValueKey('v5.path.play')));
      await settle(tester);
      expect(player.playing, isFalse);
      expect(audio.recitationActive.value, isFalse);
      await tester.tap(find.byKey(const ValueKey('v5.path.play')));
      await settle(tester);
      expect(voice.plays.last.startMs, 8000);

      // the last ayah ends: the page is at rest again
      voice.pos.add(11900);
      await settle(tester);
      voice.pos.add(15900);
      await settle(tester);
      expect(player.playing, isFalse);
    });

    testWidgets('a tap on an ayah plays that ayah', (tester) async {
      final player = await open(tester);
      await tester.tap(find.byKey(const ValueKey('v5.path.ayah.2')));
      await settle(tester);
      expect(player.current, 2);
      expect(voice.plays.single.startMs, 8000);
      expect(rowColor(tester, 2)!.a, greaterThan(0));
    });

    testWidgets('speed and repeat go through the shared audio', (tester) async {
      final player = await open(tester);
      await tester.tap(find.byKey(const ValueKey('v5.path.play')));
      await settle(tester);

      await tester.tap(find.byKey(const ValueKey('v5.path.speed')));
      await settle(tester);
      expect(audio.recitationSpeed.value, 1.25);
      expect(voice.rates.last, 1.25);
      expect(find.text('1.25×'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('v5.path.speed')));
      await settle(tester);
      expect(audio.recitationSpeed.value, 0.75);

      await tester.tap(find.byKey(const ValueKey('v5.path.repeat')));
      await settle(tester);
      expect(audio.recitationRepeat.value, 3);
      expect(find.text('3×'), findsOneWidget);
      // three passes of the first ayah before the second
      voice.pos.add(3900);
      await settle(tester);
      expect(player.current, 0);
      expect(audio.currentRepeat, 1);
      voice.pos.add(3900);
      await settle(tester);
      voice.pos.add(3900);
      await settle(tester);
      expect(player.current, 1);

      await tester.tap(find.byKey(const ValueKey('v5.path.repeat')));
      await settle(tester);
      expect(audio.recitationRepeat.value, 5);
      // ∞: the one ayah, again and again
      await tester.tap(find.byKey(const ValueKey('v5.path.repeat')));
      await settle(tester);
      expect(player.repeat, PathPlayer.loopForever);
      expect(find.text('∞'), findsOneWidget);
      expect(audio.playlist.length, 1);
      expect(audio.playlist.single.startMs, 4000);
      expect(player.current, 1);
    });

    testWidgets('the text is the server\'s, read-only and in the Quran role, also with words hidden', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester);
      final rows = ikhlas();
      for (var i = 0; i < rows.length; i++) {
        final text = ayahText(tester, 'v5.path.ayah.$i');
        expect(text.textSpan!.toPlainText(includePlaceholders: false), rows[i].$3);
        expect(text.style!.fontFamily, AppFonts.quranFamily);
        expect(text.style!.fontSize, 22 * kQuranScale);
        expect(text.style!.fontWeight, FontWeight.w400);
        expect(text.textDirection, TextDirection.rtl);
      }
      expect(find.byType(EditableText), findsNothing);
      expect(find.byType(SelectableText), findsNothing);
      expect(find.byType(TextField), findsNothing);
      // the classic mark closes each ayah, drawn (never typed into the text)
      expect(find.byType(AyahMarker), findsNWidgets(rows.length));
      expect(find.text(ayahDigits(3)), findsOneWidget);
      // a screen reader reads the ayah itself
      expect(find.bySemanticsLabel('Ayah 2. ${rows[1].$3}'), findsOneWidget);
      expect(find.text('Quran text: Tanzil.net'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('v5.path.hide')));
      await settle(tester);
      final hidden = ayahText(tester, 'v5.path.ayah.0');
      expect(hidden.textSpan!.toPlainText(includePlaceholders: false), rows[0].$3);
      final faded = <TextSpan>[];
      hidden.textSpan!.visitChildren((s) {
        if (s is TextSpan && s.style?.color != null && s.style!.color!.a == 0) faded.add(s);
        return true;
      });
      expect(faded, isNotEmpty);
      expect(find.bySemanticsLabel('Ayah 1, words hidden'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('the basmala heads the opening of a surah: a header, not an ayah; absent when the server sends none', (tester) async {
      final rows = ikhlas();
      expect(rows.first.$3.startsWith(basmalaText()), isFalse, reason: 'ayah 1 is the split form');
      final player = await open(tester);
      final head = tester.widget<Text>(find.byKey(const ValueKey('v5.path.basmala')));
      expect(head.data, basmalaText());
      expect(head.style!.fontFamily, AppFonts.quranFamily);
      expect(head.textDirection, TextDirection.rtl);
      // above ayah 1, with no number of its own, and ayah 1 is still exactly the server's ayah 1
      expect(tester.getCenter(find.byType(BasmalaHeader)).dy, lessThan(tester.getCenter(find.byKey(const ValueKey('v5.path.ayah.0'))).dy));
      expect(find.descendant(of: find.byType(BasmalaHeader), matching: find.byType(AyahMarker)), findsNothing);
      expect(find.byType(AyahMarker), findsNWidgets(rows.length));
      expect(ayahText(tester, 'v5.path.ayah.0').textSpan!.toPlainText(includePlaceholders: false), rows[0].$3);
      // not playable, not highlighted, not faded by the hide-words mode
      await tester.tap(find.byKey(const ValueKey('v5.path.basmala')), warnIfMissed: false);
      await settle(tester);
      expect(player.playing, isFalse);
      expect(voice.plays, isEmpty);
      for (var i = 0; i < kHideLevels; i++) {
        await tester.tap(find.byKey(const ValueKey('v5.path.hide')));
        await settle(tester, 1);
        final t = tester.widget<Text>(find.byKey(const ValueKey('v5.path.basmala')));
        expect(t.data, basmalaText());
        expect(t.style!.color!.a, 1);
      }

      await tester.pumpWidget(const SizedBox());
      await open(tester, d: detail(basmala: false));
      expect(find.byKey(const ValueKey('v5.path.basmala')), findsNothing);
      expect(find.byType(BasmalaHeader), findsNothing);
      expect(ayahText(tester, 'v5.path.ayah.0').textSpan!.toPlainText(includePlaceholders: false), rows[0].$3);
    });

    testWidgets('no recitation on the server: the text and the stage still work, the player rests', (tester) async {
      var done = 0;
      final player = await open(tester, d: detail(audio: false), onDone: () => done++);
      expect(player.hasAudio, isFalse);
      expect(find.text(translate('v5_path_no_audio')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('v5.path.play')), warnIfMissed: false);
      await settle(tester);
      expect(voice.plays, isEmpty);
      await tester.ensureVisible(find.byKey(const ValueKey('v5.path.memorized')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('v5.path.memorized')));
      expect(done, 1);
    });

    testWidgets('the page sends stage 1 done without a self-check', (tester) async {
      phone(tester, const Size(420, 1400));
      final api = FakePathsApi(one: detail());
      await tester.pumpWidget(layoutHost(MemorizeStagePage(pathId: 2, api: api), scale: 1, scaffold: false));
      await settle(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('v5.path.memorized')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('v5.path.memorized')));
      await settle(tester);
      expect(api.done.single.id, 2);
      expect(api.done.single.stage, 1);
      expect(api.done.single.checks, isNull);
      expect(api.done.single.clientId.length, inInclusiveRange(8, 36));
    });
  });

  group('recite', () {
    Future<List<List<int>>> open(WidgetTester tester, {PathRecorder? recorder, FakeVoice? mine}) async {
      phone(tester, const Size(420, 1400));
      final det = detail();
      final player = PathPlayer()..load(det.ayat, reciter: det.reciterKey);
      addTearDown(player.dispose);
      final sent = <List<int>>[];
      await tester.pumpWidget(layoutHost(
        ReciteView(
          detail: det,
          player: player,
          recorder: recorder,
          voice: mine == null ? null : () => mine,
          onSubmit: (c) async {
            sent.add(c);
            return StageDoneResult(stage: 2, passed: true, stageStars: 2, stageReached: 2, stars: 5, starsMax: 12, reviewDueAt: DateTime.utc(2026, 12, 2));
          },
        ),
        scale: 1,
      ));
      await settle(tester);
      return sent;
    }

    testWidgets('without a microphone: listen, then the self-check, one mark per ayah in order', (tester) async {
      final sent = await open(tester);
      expect(find.byKey(const ValueKey('v5.path.recite.record')), findsNothing);
      expect(tester.widget<Text>(find.byKey(const ValueKey('v5.path.recite.hint'))).data, translate('v5_path_recite_hint'));
      expect(find.text('Ayah 1 of 4'), findsOneWidget);

      // the reciter plays this ayah only
      await tester.tap(find.byKey(const ValueKey('v5.path.recite.listen')));
      await settle(tester);
      expect(voice.plays.single.startMs, 0);
      expect(audio.playlist.length, 1);

      for (final v in [1, 0, 1, 1]) {
        await tester.tap(find.byKey(ValueKey(v == 1 ? 'v5.path.recite.got' : 'v5.path.recite.needs')));
        await settle(tester);
      }
      expect(find.byKey(const ValueKey('v5.path.recite.summary')), findsOneWidget);
      expect(find.text(ltrCount('3 / 4')), findsOneWidget);
      // the ayah that needs work can be opened again
      expect(find.byKey(const ValueKey('v5.path.recite.revisit.1')), findsOneWidget);
      expect(sent, isEmpty);

      await tester.tap(find.byKey(const ValueKey('v5.path.recite.send')));
      await settle(tester);
      expect(sent, [
        [1, 0, 1, 1],
      ]);
      expect(find.byKey(const ValueKey('v5.path.recite.result')), findsOneWidget);
      expect(find.text(translate('v5_path_result_pass')), findsOneWidget);
    });

    testWidgets('the ayah is the server\'s text in the Quran role; the eye fades it without changing it', (tester) async {
      await open(tester);
      final rows = ikhlas();
      Text ayah() => ayahText(tester, 'v5.path.recite.ayah.0');
      expect(ayah().textSpan!.toPlainText(includePlaceholders: false), rows[0].$3);
      expect(ayah().style!.fontFamily, AppFonts.quranFamily);
      // the surah's opening sits over its first ayah and stays when the text is hidden
      expect(tester.widget<Text>(find.byKey(const ValueKey('v5.path.basmala'))).data, basmalaText());
      await tester.tap(find.byKey(const ValueKey('v5.path.recite.eye')));
      await settle(tester);
      expect(ayah().textSpan!.toPlainText(includePlaceholders: false), rows[0].$3);
      expect(tester.widget<Text>(find.byKey(const ValueKey('v5.path.basmala'))).style!.color!.a, 1);
      // it is not an ayah: the self-check still has one mark per ayah, and the second ayah has no header
      expect(find.text('Ayah 1 of 4'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('v5.path.recite.got')));
      await settle(tester);
      expect(find.byKey(const ValueKey('v5.path.basmala')), findsNothing);
      expect(find.byType(EditableText), findsNothing);
    });

    testWidgets('with a microphone: record, stop, hear the take beside the reciter, then self-check', (tester) async {
      final rec = FakeRecorder();
      final mine = FakeVoice();
      final sent = await open(tester, recorder: rec, mine: mine);
      expect(tester.widget<Text>(find.byKey(const ValueKey('v5.path.recite.hint'))).data, translate('v5_path_recite_hint_mic'));

      await tester.tap(find.byKey(const ValueKey('v5.path.recite.record')));
      await settle(tester);
      expect(rec.started, ['v5_recite_0']);
      expect(find.byKey(const ValueKey('v5.path.recite.recording')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('v5.path.recite.stop')));
      await settle(tester);
      expect(rec.stopped, 1);

      await tester.tap(find.byKey(const ValueKey('v5.path.recite.mine')));
      await settle(tester);
      expect(mine.plays.single.ref.path, '/tmp/v5_recite_0.m4a');
      expect(find.byKey(const ValueKey('v5.path.recite.listen')), findsOneWidget);
      // nothing is judged for the learner: no mark until they choose
      expect(sent, isEmpty);
      await tester.tap(find.byKey(const ValueKey('v5.path.recite.got')));
      await settle(tester);
      expect(find.text('Ayah 2 of 4'), findsOneWidget);
      expect(find.byKey(const ValueKey('v5.path.recite.record')), findsOneWidget);
    });

    testWidgets('a refused microphone falls back to the plain self-check', (tester) async {
      await open(tester, recorder: FakeRecorder(allow: false));
      await tester.tap(find.byKey(const ValueKey('v5.path.recite.record')));
      await settle(tester);
      expect(find.byKey(const ValueKey('v5.path.recite.record')), findsNothing);
      expect(find.byKey(const ValueKey('v5.path.recite.recording')), findsNothing);
      expect(tester.widget<Text>(find.byKey(const ValueKey('v5.path.recite.hint'))).data, translate('v5_path_recite_hint'));
      expect(find.byKey(const ValueKey('v5.path.recite.got')), findsOneWidget);
    });

    Future<void> tapKey(WidgetTester tester, String key) async {
      await tester.ensureVisible(find.byKey(ValueKey(key)));
      await tester.pump();
      await tester.tap(find.byKey(ValueKey(key)));
      await settle(tester);
    }

    testWidgets('fix 3: Try again is a new attempt: a new client id after every answered send', (tester) async {
      phone(tester, const Size(420, 1400));
      final api = FakePathsApi(one: detail(), pass: false);
      await tester.pumpWidget(layoutHost(ReciteStagePage(pathId: 2, api: api), scale: 1, scaffold: false));
      await settle(tester);
      for (var round = 0; round < 2; round++) {
        for (var i = 0; i < 4; i++) {
          await tapKey(tester, 'v5.path.recite.needs');
        }
        await tapKey(tester, 'v5.path.recite.send');
        expect(find.byKey(const ValueKey('v5.path.recite.result')), findsOneWidget);
        if (round == 0) {
          await tester.ensureVisible(find.text(translate('v5_path_try_again')));
          await tester.pump();
          await tester.tap(find.text(translate('v5_path_try_again')));
          await settle(tester);
          expect(find.text('Ayah 1 of 4'), findsOneWidget);
        }
      }
      expect(api.done.length, 2);
      expect(api.done[0].clientId, isNot(api.done[1].clientId));
    });

    testWidgets('fix 7: a passage with no ayat is an error state, never a crash', (tester) async {
      phone(tester, const Size(420, 1400));
      final api = FakePathsApi(one: detail(ayat: const []));
      await tester.pumpWidget(layoutHost(ReciteStagePage(pathId: 2, api: api), scale: 1, scaffold: false));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('v5.path.recite.gone')), findsOneWidget);
      expect(find.text(translate('v5_path_gone')), findsOneWidget);

      final d = detail(ayat: const []);
      final player = PathPlayer()..load(d.ayat);
      addTearDown(player.dispose);
      await tester.pumpWidget(layoutHost(ReciteView(detail: d, player: player), scale: 1));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('v5.path.recite.gone')), findsOneWidget);
    });

    testWidgets('fix 19: an ayah opened from the summary goes back to the summary after its check', (tester) async {
      await open(tester);
      for (final v in [1, 0, 1, 1]) {
        await tapKey(tester, v == 1 ? 'v5.path.recite.got' : 'v5.path.recite.needs');
      }
      expect(find.byKey(const ValueKey('v5.path.recite.summary')), findsOneWidget);
      await tapKey(tester, 'v5.path.recite.revisit.1');
      expect(find.text('Ayah 2 of 4'), findsOneWidget);
      await tapKey(tester, 'v5.path.recite.got');
      expect(find.byKey(const ValueKey('v5.path.recite.summary')), findsOneWidget);
      expect(find.text(ltrCount('4 / 4')), findsOneWidget);
    });

    test('no recorder under a test binding (and none on a desktop build)', () {
      expect(defaultPathRecorder(), isNull);
    });
  });

  group('reader modes', () {
    testWidgets('read with the reciter: he waits after each ayah, then recites the next; a pause ends the wait', (tester) async {
      final d = detail();
      final player = PathPlayer()..load(d.ayat, reciter: d.reciterKey);
      addTearDown(player.dispose);
      player.setEcho(true);
      expect(player.echo, isTrue);
      await tester.runAsync(() => player.play(0));
      await settle(tester);
      expect((player.current, player.playing, player.waiting), (0, true, false));
      // the ayah ends (after the guard against a pass that played nothing)
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 320)));
      voice.pos.add(3950);
      await settle(tester);
      expect((player.current, player.playing, player.waiting), (0, true, true), reason: 'the learner\'s turn');
      final n = voice.plays.length;
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1700)));
      await tester.pump(const Duration(seconds: 2));
      await settle(tester);
      expect((player.current, player.waiting), (1, false));
      expect(voice.plays.length, greaterThan(n));
      // a pause inside the wait: nothing plays later
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 320)));
      voice.pos.add(7950);
      await settle(tester);
      expect(player.waiting, isTrue);
      await tester.runAsync(() => player.pause());
      final m = voice.plays.length;
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1700)));
      await tester.pump(const Duration(seconds: 2));
      expect((player.playing, player.waiting, player.current), (false, false, 1));
      expect(voice.plays.length, m);
    });

    test('passes: one of the choices, 1 by default', () {
      final p = PathPlayer();
      addTearDown(p.dispose);
      expect(p.passes, 1);
      p.setPasses(3);
      expect(p.passes, 3);
      p.setPasses(0);
      expect(p.passes, 3);
    });
  });

  group('entry', () {
    testWidgets('the cards open their path; with no handler there is no card', (tester) async {
      var quran = 0, nahw = 0;
      await tester.pumpWidget(layoutHost(PathEntryCards(onQuran: () => quran++, onNahw: () => nahw++), scale: 1));
      await tester.tap(find.byKey(const ValueKey('games.v5.path.quran')));
      await tester.tap(find.byKey(const ValueKey('games.v5.path.nahw')));
      expect((quran, nahw), (1, 1));
      await tester.pumpWidget(layoutHost(const PathEntryCards(), scale: 1));
      expect(find.byKey(const ValueKey('games.v5.path.quran')), findsNothing);
    });

    test('the kill switch', () {
      expect(gamesPathsOff(), isFalse);
      AppConfig.disableList = [kGamesPathsFeatureKey];
      expect(gamesPathsOff(), isTrue);
    });
  });

  group('layout', () {
    PathPlayer playerOf(PathDetail d) {
      final p = PathPlayer()..load(d.ayat, reciter: d.reciterKey);
      addTearDown(p.dispose);
      return p;
    }

    // a long passage: the fixture's whole run, the throne verse included
    final long = [for (final a in hardAyat()) if (a.$1 <= 2) a];

    testWidgets('the Quran map', (tester) async {
      await expectNoLayoutErrors(tester, () => QuranPathView(data: PathList.fromJson(listJson(more: 9)), onStage: (_, _) {}, onReview: (_) {}));
    });

    testWidgets('the Nahw list', (tester) async {
      await expectNoLayoutErrors(tester, () => NahwPathView(data: PathList.fromJson(nahwJson()), onOpen: (_) {}));
    });

    testWidgets('the page with its tabs', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => LearningPathsPage(api: FakePathsApi(quran: PathList.fromJson(listJson(more: 3)), nahw: PathList.fromJson(nahwJson())), showNahw: true),
        scaffold: false,
      );
    });

    testWidgets('memorise, a short surah and a long passage, with the highlight and words hidden', (tester) async {
      for (final rows in [ikhlas(), long]) {
        final d = detail(ayat: rows);
        await expectNoLayoutErrors(
          tester,
          () => MemorizeView(detail: d, player: playerOf(d)..step(1), onDone: () {}, canDownload: true),
          act: (t) async {
            await t.tap(find.byKey(const ValueKey('v5.path.hide')));
            await t.tap(find.byKey(const ValueKey('v5.path.repeat')));
          },
        );
      }
    });

    testWidgets('recite: the step with a microphone, a take, the summary and the result', (tester) async {
      final d = detail(ayat: long.sublist(0, 3));
      await expectNoLayoutErrors(
        tester,
        () => ReciteView(
          detail: d,
          player: playerOf(d),
          recorder: FakeRecorder(),
          voice: FakeVoice.new,
          onSubmit: (_) async => StageDoneResult(stage: 2, stageStars: 0, done: true, reviewDueAt: DateTime.utc(2026, 12, 2)),
        ),
        act: (t) async {
          await t.ensureVisible(find.byKey(const ValueKey('v5.path.recite.record')));
          await t.pump();
          await t.tap(find.byKey(const ValueKey('v5.path.recite.record')));
          await t.pump(const Duration(milliseconds: 100));
          await t.ensureVisible(find.byKey(const ValueKey('v5.path.recite.stop')));
          await t.pump();
          await t.tap(find.byKey(const ValueKey('v5.path.recite.stop')));
          await t.pump(const Duration(milliseconds: 100));
          for (var i = 0; i < 3; i++) {
            await t.ensureVisible(find.byKey(const ValueKey('v5.path.recite.needs')));
            await t.pump();
            await t.tap(find.byKey(const ValueKey('v5.path.recite.needs')));
            await t.pump(const Duration(milliseconds: 100));
          }
          expect(find.byKey(const ValueKey('v5.path.recite.summary')), findsOneWidget);
          await t.tap(find.byKey(const ValueKey('v5.path.recite.send')));
          await t.pump(const Duration(milliseconds: 100));
          expect(find.byKey(const ValueKey('v5.path.recite.result')), findsOneWidget);
        },
      );
    });

    testWidgets('recite without a microphone, and the entry cards', (tester) async {
      final d = detail();
      await expectNoLayoutErrors(tester, () => ReciteView(detail: d, player: playerOf(d)));
      await expectNoLayoutErrors(tester, () => PathEntryCards(onQuran: () {}, onNahw: () {}));
    });
  });
}
