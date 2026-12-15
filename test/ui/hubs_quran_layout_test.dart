// The Quran home's doors, the reader, the memorising plans and the student's own progress (hubs, U3a): no overflow on a
// phone and a wide window, ar / en, text 1.3, and what each must do. The text comes from test/fixtures/hubs/
// quran_reader.json (Tanzil, verbatim) and has to reach the screen character for character.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_buttons.dart' show AppIconButton;
import 'package:flutter_education_app/features/games/core/game_audio.dart';
import 'package:flutter_education_app/features/games/paths/path_kit.dart';
import 'package:flutter_education_app/features/games/paths/path_player.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/hubs/sources_page.dart' show QuranSourceLine;
import 'package:flutter_education_app/features/quran/memo/plan_list_page.dart';
import 'package:flutter_education_app/features/quran/memo/plan_sheet.dart';
import 'package:flutter_education_app/features/quran/memo/plan_text.dart';
import 'package:flutter_education_app/features/quran/memo/range_fields.dart';
import 'package:flutter_education_app/features/quran/quran_api.dart' show QuranApi;
import 'package:flutter_education_app/features/quran/quran_doors.dart';
import 'package:flutter_education_app/features/quran/quran_models.dart' show QuranFilters, QuranMeta, QuranTeacherList;
import 'package:flutter_education_app/features/quran/quran_progress.dart';
import 'package:flutter_education_app/features/profile/private/quran_settings_page.dart' show quranHubChanged;
import 'package:flutter_education_app/features/quran/quran_tab.dart';
import 'package:flutter_education_app/features/quran/reader/quran_index_page.dart';
import 'package:flutter_education_app/features/quran/reader/quran_meanings.dart';
import 'package:flutter_education_app/features/quran/reader/quran_place.dart';
import 'package:flutter_education_app/features/quran/reader/quran_reader_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import 'hubs_private_demo.dart' show ayahReminderJson;
import 'layout_harness.dart';

final Map<String, dynamic> _fx = jsonDecode(File('test/fixtures/hubs/quran_reader.json').readAsStringSync()) as Map<String, dynamic>;
final _index = QuranSurahIndex.fromJson(_fx['surahs']);
final _meta = QuranMeta.fromJson(jsonDecode(File('test/fixtures/quran_meta.json').readAsStringSync()));
QuranPassage _passage(String key) => QuranPassage.fromJson(_fx[key]);

const _reciters = [
  GameReciter(key: 'a', nameAr: 'محمود خليل الحصري (المصحف المعلم)', nameEn: 'Mahmoud Khalil Al-Husary (Teaching Mushaf)'),
  GameReciter(key: 'b', nameAr: 'محمد صديق المنشاوي', nameEn: 'Mohamed Siddiq Al-Minshawi'),
];

QuranMemoPlan _plan(int id, {String scope = 'surah', int from = 112, int to = 114, String state = 'active', int learned = 4, int goal = 2}) =>
    QuranMemoPlan(
      id: id,
      scope: scope,
      fromNo: from,
      toNo: to,
      state: state,
      dailyGoal: goal,
      ayatTotal: 15,
      ayatLearned: state == 'done' ? 15 : learned,
      percent: state == 'done' ? 100 : 26.7,
      next: state == 'done' ? null : (surah: 113, ayah: 1),
      daysLeft: state == 'active' ? 6 : null,
    );

class _Teachers extends QuranApi {
  @override
  Future<QuranTeacherList> teachers(QuranFilters f) async => const QuranTeacherList(items: [], total: 0);
}

/// The server in memory.
class _Hub extends QuranHubApi {
  _Hub({List<QuranMemoPlan>? plans}) : items = plans ?? [];

  /// What the next calls refuse with.
  ApiException? error;
  List<QuranMemoPlan> items;
  final log = <String>[];
  bool enabled = true;
  bool hubFails = false;

  @override
  Future<QuranHubState> hub() async => hubFails ? throw ApiException(statusCode: 500, message: 'x') : QuranHubState(enabled: enabled);
  @override
  Future<QuranHubProgress> progress() async => QuranHubProgress.fromJson(const {'surahs': [], 'juz': [], 'recent': [], 'total_ayahs': 6236});

  T _answer<T>(String call, T Function() f) {
    log.add(call);
    final e = error;
    if (e != null) throw e;
    return f();
  }

  @override
  Future<QuranSurahIndex> surahs() async => _index;
  @override
  Future<QuranPassage> surah(int n, {int? from, int? to, String? reciter}) async => _answer('surah $n ${reciter ?? ''}', () => _passage('surah_$n'));
  @override
  Future<QuranPassage> page(int p, {String? reciter}) async => _answer('page $p', () => _passage('page_$p'));
  @override
  Future<({List<QuranMemoPlan> items, int max})> plans({bool archived = false}) async => _answer('plans', () {
        if (!enabled) throw ApiException(statusCode: 403, code: 'quran_hub_off', message: 'off');
        return (items: items, max: 12);
      });
  @override
  Future<QuranHubState> saveHub({bool? enabled, int? reminderPerWeek, List<String>? reminderKinds, bool? notify, int? dailyGoalAyat}) async =>
      _answer('hub $enabled', () {
        this.enabled = enabled ?? this.enabled;
        return QuranHubState(enabled: this.enabled, chosen: true);
      });
  @override
  Future<QuranMemoPlan> createPlan({required String scope, required int fromNo, int? toNo, int? dailyGoal}) async =>
      _answer('create $scope $fromNo-$toNo $dailyGoal', () => _plan(9, scope: scope, from: fromNo, to: toNo!, goal: dailyGoal!, learned: 0));
  @override
  Future<QuranMemoPlan> updatePlan(int id, {int? dailyGoal, String? state}) async =>
      _answer('update $id $dailyGoal $state', () => _plan(id, goal: dailyGoal ?? 2, state: state ?? 'active'));
  @override
  Future<void> deletePlan(int id) async => _answer('delete $id', () {});
}

class _NoMeanings extends QuranMeaningsApi {
  @override
  Future<QuranMeanings> passage(String by, int number) async => const QuranMeanings();
}

Future<void> _frames(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pump(WidgetTester t, Widget w, {Size size = const Size(390, 844), bool scaffold = true}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  await t.pumpWidget(layoutHost(w, scale: 1, scaffold: scaffold));
  await _frames(t);
}

/// Takes the page down and lets a notice's timer end.
Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 10));
}

Future<void> _tap(WidgetTester t, String key) async {
  final f = find.byKey(ValueKey(key));
  await t.ensureVisible(f);
  await _frames(t, 4); // a list that still scrolls takes no taps
  await t.tap(f);
  await _frames(t);
}

Widget _reader(QuranPlace place, String key, {bool audio = true, ValueChanged<QuranPlace>? onGo, ValueChanged<QuranAyah>? onStopped, ValueChanged<int>? onPlay, bool focus = false, QuranPaper? paper, bool meanings = false, int? at, int? tafsirAt}) =>
    _ReaderHost(place, _passage(key), audio, onGo, onStopped, onPlay, focus: focus, paper: paper, meanings: meanings, at: at, tafsirAt: tafsirAt);

/// Stand-in texts (the real ones are the server's): long enough to wrap and to be cut.
QuranMeanings _meaningsOf(QuranPassage p) => QuranMeanings(
      items: {
        for (final a in p.ayat)
          a.ref: QuranMeaning(surah: a.surah, ayah: a.ayah, brief: 'meaning ${a.ref} ' * 30, words: a.ayah.isOdd ? 'word one: its meaning\nword two: its meaning' : null),
      },
      brief: const QuranSource(name: 'The short work', publisher: 'Its publisher', via: 'QuranEnc.com'),
    );

QuranTafsir _tafsirOf(QuranAyah a) => QuranTafsir(
      surah: a.surah,
      ayah: a.ayah,
      full: 'explanation ${a.ref} ' * 80,
      words: 'word one: its meaning',
      sources: const [QuranSource(name: 'The full work', publisher: 'Its publisher', via: 'QuranEnc.com')],
    );

class _ReaderHost extends StatefulWidget {
  const _ReaderHost(this.place, this.passage, this.audio, this.onGo, this.onStopped, this.onPlay, {this.focus = false, this.paper, this.meanings = false, this.at, this.tafsirAt});

  /// With meanings; [at] = the ayah stepped to, [tafsirAt] = the explanation open from the start.
  final bool meanings;
  final int? at, tafsirAt;
  final bool focus;
  final QuranPaper? paper;
  final QuranPlace place;
  final QuranPassage passage;
  final bool audio;
  final ValueChanged<QuranPlace>? onGo;
  final ValueChanged<QuranAyah>? onStopped;
  final ValueChanged<int>? onPlay;

  @override
  State<_ReaderHost> createState() => _ReaderHostState();
}

class _ReaderHostState extends State<_ReaderHost> {
  late final _player = PathPlayer()..load([for (final a in widget.passage.ayat) quranPathAyah(a)]);
  int? _step;
  late bool _focus = widget.focus;
  late QuranPaper? _paper = widget.paper;
  late int? _tafsirAt = widget.tafsirAt;

  @override
  void initState() {
    super.initState();
    final at = widget.at ?? widget.tafsirAt;
    for (var i = 0; at != null && i <= at; i++) {
      _player.step(1);
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => QuranReaderView(
        place: widget.place,
        passage: widget.passage,
        index: _index,
        player: _player,
        sizeStep: _step,
        onSize: (s) => setState(() => _step = s),
        paper: _paper,
        onPaper: (x) => setState(() => _paper = x),
        focus: _focus,
        onFocus: (x) => setState(() => _focus = x),
        meanings: widget.meanings ? _meaningsOf(widget.passage) : const QuranMeanings(),
        tafsirAt: _tafsirAt,
        tafsir: _tafsirAt == null ? null : _tafsirOf(widget.passage.ayat[_tafsirAt!]),
        tafsirResume: true,
        onTafsir: (i) => setState(() => _tafsirAt = i),
        onTafsirClose: () => setState(() => _tafsirAt = null),
        reciters: widget.audio ? _reciters : const [],
        reciter: 'a',
        onReciter: (_) {},
        onPlay: widget.onPlay ?? (_) {},
        onStopped: widget.onStopped,
        previous: widget.place.neighbour(-1),
        next: widget.place.neighbour(1),
        onGo: widget.onGo ?? (_) {},
      );
}

void main() {
  late Map<String, dynamic> mine;

  setUpAll(() {
    // the strings move into assets/translation.json at the merge
    mine = {
      for (final f in [File('docs/hubs/strings/new_u3a.json'), File('docs/hubs/strings/new_u3b.json'), File('assets/_quran_tab_strings.json'), File('assets/_memo_steps_strings.json')])
        if (f.existsSync()) ...jsonDecode(f.readAsStringSync()) as Map<String, dynamic>,
    };
    translation = {...jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>, ...mine};
  });
  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
    QuranReading.clear();
    SharedPreferences.setMockInitialValues({});
  });

  test('every key used has both languages', () {
    final used = <String>{};
    for (final f in Directory('lib/features/quran').listSync(recursive: true).whereType<File>()) {
      used.addAll(RegExp(r"'(hub_q_[a-z0-9_]+)'").allMatches(f.readAsStringSync()).map((m) => m[1]!));
    }
    for (final s in ['surah', 'pages', 'juz']) {
      used.add('hub_q_scope_$s');
    }
    for (final s in ['active', 'paused', 'done']) {
      used.add('hub_q_state_$s');
    }
    for (var b = 1; b <= 5; b++) {
      used.add('hub_q_box_$b');
    }
    // the old first step's words (Listen and read): the listening steps took its place (memo_steps.dart)
    used.addAll(['hub_q_step_0', 'hub_q_step_0_sub']);
    for (final k in ['missing_word', 'next_ayah', 'order', 'which_surah']) {
      used.addAll(['hub_q_kind_$k', 'hub_q_ask_$k']);
    }
    for (final d in ['read', 'memo', 'review', 'learn', 'games', 'teachers']) {
      used.add('hub_q_$d');
    }
    used.removeWhere((k) => k.endsWith('_'));
    final bad = [
      for (final k in used)
        if (translation[k] is! Map || '${translation[k]['ar'] ?? ''}'.isEmpty || '${translation[k]['en'] ?? ''}'.isEmpty) k,
    ];
    expect(bad, isEmpty);
    expect([for (final k in mine.keys) if (!used.contains(k)) k], isEmpty, reason: 'strings nobody uses');
  });

  group('home', () {
    testWidgets('doors and the switch fit', (t) async {
      void f() {}
      for (final n in [3, 4, 5, 6]) {
        await expectNoLayoutErrors(
            t,
            () => ListView(children: [
                  QuranDoors(
                      onRead: f, onMemorize: f, onTeachers: f, onGames: n > 3 ? f : null, onReview: n > 4 ? f : null, onLearn: n > 5 ? f : null, due: 1234),
                ]));
      }
      await expectNoLayoutErrors(t, () => ListView(children: [QuranHubOffCard(onTurnOn: f), QuranHubOffCard(onTurnOn: f, busy: true)]));
    });

    testWidgets('a door with nothing behind it is not drawn', (t) async {
      final seen = <String>[];
      await _pump(t, ListView(children: [QuranDoors(onRead: () => seen.add('read'), onTeachers: () => seen.add('teachers'))]));
      for (final d in ['memo', 'review', 'learn', 'games']) {
        expect(find.byKey(ValueKey('quran.door.$d')), findsNothing);
      }
      await _tap(t, 'quran.door.read');
      await _tap(t, 'quran.door.teachers');
      expect(seen, ['read', 'teachers']);
    });

    testWidgets('the switch turns the section on', (t) async {
      var on = 0;
      await _pump(t, ListView(children: [QuranHubOffCard(onTurnOn: () => on++)]));
      await _tap(t, 'quran.hub.switch');
      expect(on, 1);
    });

    group('the tab', () {
      late FakeApi fake;
      setUp(() {
        mockRequestPlugins();
        fake = FakeApi({}, latency: Duration.zero)..install();
      });
      tearDown(() => fake.uninstall());

      Finder door(String d) => find.byKey(ValueKey('quran.door.$d'));

      testWidgets('off: reading and teachers stay, the switch brings the rest, nothing is written down', (t) async {
        final hub = _Hub()..enabled = false;
        await _pump(t, QuranTab(api: _Teachers(), hub: hub), scaffold: false);
        expect(find.byType(QuranHubOffCard), findsOneWidget);
        expect(door('read'), findsOneWidget);
        expect(door('teachers'), findsOneWidget);
        expect(door('memo'), findsNothing);
        expect(door('games'), findsNothing);
        final before = (await SharedPreferences.getInstance()).getKeys();
        await _tap(t, 'quran.hub.switch');
        expect(hub.log, ['hub true']);
        expect(find.byType(QuranHubOffCard), findsNothing);
        expect(door('memo'), findsOneWidget);
        expect(door('games'), findsOneWidget);
        expect(door('review'), findsOneWidget);
        expect(door('learn'), findsOneWidget);
        expect((await SharedPreferences.getInstance()).getKeys(), before);
        await _close(t);
      });

      testWidgets('the reminder sits under the doors; a change made elsewhere reads the hub again', (t) async {
        fake.routes['GET /api/v1/me/reminder/next'] = (_) => {'state': 'ready', 'reminder': ayahReminderJson(seen: true)};
        final hub = _Hub();
        await _pump(t, QuranTab(api: _Teachers(), hub: hub), scaffold: false);
        final card = find.byKey(const ValueKey('home.reminder'));
        expect(card, findsOneWidget);
        expect(find.byType(QuranHubOffCard), findsNothing);
        hub.enabled = false;
        quranHubChanged();
        await _frames(t);
        expect(card, findsNothing);
        expect(find.byType(QuranHubOffCard), findsOneWidget);
        hub.enabled = true;
        quranHubChanged();
        await _frames(t);
        expect(card, findsOneWidget);
        await _close(t);
        quranHubChanged(); // a page that is gone does not listen
      });

      testWidgets('the state failed to load: the doors are there, no switch', (t) async {
        await _pump(t, QuranTab(api: _Teachers(), hub: _Hub()..hubFails = true), scaffold: false);
        expect(find.byType(QuranHubOffCard), findsNothing);
        expect(door('memo'), findsOneWidget);
        await _close(t);
      });

      testWidgets('a platform switch hides its door', (t) async {
        AppConfig.disableList = ['quran.memorize', 'student_tab_games'];
        addTearDown(() => AppConfig.disableList = []);
        await _pump(t, QuranTab(api: _Teachers(), hub: _Hub()), scaffold: false);
        expect(door('read'), findsOneWidget);
        expect(door('memo'), findsNothing);
        expect(door('games'), findsNothing);
        await _close(t);
      });
    });
  });

  group('contents', () {
    testWidgets('the three tabs fit', (t) async {
      for (final tab in QuranReadBy.values) {
        await expectNoLayoutErrors(
            t,
            () => QuranIndexView(
                key: ValueKey(tab), index: _index, onOpen: (_) {}, initialTab: tab, stopped: const QuranPlace(QuranReadBy.page, 604, surah: 112, ayah: 3)));
      }
    });

    test('search: the number, English, and Arabic without its marks', () {
      List<int> find(String q) => [for (final s in quranFindSurahs(_index.surahs, q)) s.number];
      expect(find('112'), [112]);
      expect(find('ikhl'), [112]);
      expect(find('الاخلاص'), contains(112));
      expect(find('اخلاص'), [112]);
      expect(find('zzz'), isEmpty);
      expect(find('  '), hasLength(114));
    });

    testWidgets('opens a surah, a page in range only, and where the person stopped', (t) async {
      final opened = <QuranPlace>[];
      const stopped = QuranPlace(QuranReadBy.surah, 67, surah: 67, ayah: 9);
      await _pump(t, QuranIndexView(index: _index, onOpen: opened.add, stopped: stopped));
      await _tap(t, 'quran.index.continue');
      await _tap(t, 'quran.index.surah.2');
      expect(opened, [stopped, const QuranPlace.surah(2)]);
      opened.clear();

      await _pump(t, QuranIndexView(key: UniqueKey(), index: _index, onOpen: opened.add, initialTab: QuranReadBy.page));
      await t.enterText(find.descendant(of: find.byKey(const ValueKey('quran.index.page.no')), matching: find.byType(EditableText)), '605');
      await _tap(t, 'quran.index.page.open');
      expect(opened, isEmpty);
      await t.enterText(find.descendant(of: find.byKey(const ValueKey('quran.index.page.no')), matching: find.byType(EditableText)), '٦٠٤');
      await _tap(t, 'quran.index.page.open');
      expect(opened, [const QuranPlace.page(604)]);
      await _close(t);
    });
  });

  group('reader', () {
    testWidgets('a surah, a page and a continued surah fit', (t) async {
      await expectNoLayoutErrors(t, () => _reader(const QuranPlace.surah(112), 'surah_112'));
      await expectNoLayoutErrors(t, () => _reader(const QuranPlace.page(604), 'page_604', audio: false));
      await expectNoLayoutErrors(t, () => _reader(const QuranPlace.surah(67, ayah: 20), 'surah_67'));
      // focus, and every page colour
      await expectNoLayoutErrors(t, () => _reader(const QuranPlace.surah(112), 'surah_112', focus: true, paper: QuranPaper.dark));
      for (final x in QuranPaper.values) {
        await expectNoLayoutErrors(t, () => _reader(const QuranPlace.page(604), 'page_604', paper: x));
      }
    });

    testWidgets('the ayah stepped to wears its meaning; a tap opens the explanation, which stays until Continue', (t) async {
      await _pump(t, _reader(const QuranPlace.surah(112), 'surah_112', meanings: true), size: const Size(390, 2400));
      expect(find.byKey(const ValueKey('quran.read.meaning')), findsNothing, reason: 'no ayah is being recited');
      await _tap(t, 'quran.read.ayah.next');
      expect(find.byKey(const ValueKey('quran.read.meaning')), findsOneWidget);
      expect(find.byKey(const ValueKey('quran.read.beside')), findsNothing, reason: 'under the ayah on a phone');
      expect(find.byKey(const ValueKey('quran.read.tafsir')), findsNothing);
      await _tap(t, 'quran.read.meaning');
      expect(find.byKey(const ValueKey('quran.read.tafsir')), findsOneWidget);
      expect(find.textContaining('The full work'), findsOneWidget, reason: 'the source is named');
      expect(find.text('hub_q_tafsir_continue'.tr), findsOneWidget);
      await _tap(t, 'quran.read.tafsir.done');
      expect(find.byKey(const ValueKey('quran.read.tafsir')), findsNothing);
      await _close(t);
    });

    testWidgets('a wide focus: the meaning and the explanation stand beside the text; the size goes up to 72', (t) async {
      await _pump(t, _reader(const QuranPlace.surah(112), 'surah_112', meanings: true, focus: true, at: 1), size: const Size(1400, 900));
      expect(find.descendant(of: find.byKey(const ValueKey('quran.read.beside')), matching: find.byKey(const ValueKey('quran.read.meaning'))), findsOneWidget);
      await _tap(t, 'quran.read.meaning');
      expect(find.descendant(of: find.byKey(const ValueKey('quran.read.beside')), matching: find.byKey(const ValueKey('quran.read.tafsir'))), findsOneWidget);
      await _tap(t, 'quran.read.tafsir.done');
      await _tap(t, 'quran.read.ayah.0'); // the controls
      for (var i = 0; i < QuranTextSize.steps.length; i++) {
        await t.tap(find.byKey(const ValueKey('quran.read.focus.size.more')), warnIfMissed: false);
        await _frames(t, 2);
      }
      expect(QuranTextSize.steps.last, 72);
      expect(t.widgetList<AyahText>(find.byType(AyahText)).first.size, 72);
      expect(t.takeException(), isNull);
      await _close(t);
    });

    testWidgets('a wide focus is the text alone: no source line, no next surah; the mouse near the top brings the X', (t) async {
      await _pump(t, _reader(const QuranPlace.surah(112), 'surah_112', meanings: true, focus: true, at: 1), size: const Size(1400, 900));
      expect(find.byType(QuranSourceLine), findsNothing);
      expect(find.byKey(const ValueKey('quran.read.next')), findsNothing);
      expect(find.byKey(const ValueKey('quran.read.previous')), findsNothing);
      expect(find.byKey(const ValueKey('quran.read.focus.exit')), findsNothing);
      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(700, 500));
      addTearDown(mouse.removePointer);
      await mouse.moveTo(const Offset(700, 20));
      await _frames(t, 3);
      expect(find.byKey(const ValueKey('quran.read.focus.exit')), findsOneWidget);
      expect(t.widget<AppIconButton>(find.byKey(const ValueKey('quran.read.focus.exit'))).icon, Icons.close_rounded);
      expect(find.byKey(const ValueKey('quran.read.focus.size.more')), findsNothing, reason: 'the other tools wait for a tap');
      await mouse.moveTo(const Offset(700, 500));
      await _frames(t, 3);
      expect(find.byKey(const ValueKey('quran.read.focus.exit')), findsNothing);
      // the card stands beside its ayah
      final card = t.getTopLeft(find.byKey(const ValueKey('quran.read.meaning'))).dy, row = t.getTopLeft(find.byKey(const ValueKey('quran.read.ayah.1'))).dy;
      expect((card - row).abs() < 80, isTrue, reason: 'card $card, ayah $row');
      // the flag puts the meaning away (the text takes its room) and brings it back
      addTearDown(() => QuranReading.meaningOff = false);
      final wideBefore = t.getSize(find.byKey(const ValueKey('quran.read.ayah.1'))).width;
      expect(find.byKey(const ValueKey('quran.read.meaning.show')), findsNothing);
      await _tap(t, 'quran.read.meaning.hide');
      expect(find.byKey(const ValueKey('quran.read.meaning')), findsNothing);
      expect(find.byKey(const ValueKey('quran.read.beside')), findsNothing);
      expect(t.getSize(find.byKey(const ValueKey('quran.read.ayah.1'))).width > wideBefore, isTrue);
      // the way back is a small button in the recited ayah's box
      expect(find.descendant(of: find.byKey(const ValueKey('quran.read.ayah.1')), matching: find.byKey(const ValueKey('quran.read.meaning.show'))), findsOneWidget);
      await _tap(t, 'quran.read.meaning.show');
      expect(find.byKey(const ValueKey('quran.read.meaning')), findsOneWidget);
      expect(find.byKey(const ValueKey('quran.read.meaning.show')), findsNothing);
      expect(t.takeException(), isNull);
      await _close(t);
    });

    testWidgets('meanings and the explanation fit every window', (t) async {
      await expectNoLayoutErrors(t, () => _reader(const QuranPlace.surah(112), 'surah_112', meanings: true, at: 0));
      await expectNoLayoutErrors(t, () => _reader(const QuranPlace.surah(112), 'surah_112', meanings: true, tafsirAt: 0));
      await expectNoLayoutErrors(t, () => _reader(const QuranPlace.surah(112), 'surah_112', meanings: true, focus: true, at: 0));
      await expectNoLayoutErrors(t, () => _reader(const QuranPlace.surah(112), 'surah_112', meanings: true, focus: true, tafsirAt: 0));
    });

    testWidgets('focus: only the page; a tap shows the controls, the colours change the page and never the text', (t) async {
      await _pump(t, _reader(const QuranPlace.surah(112), 'surah_112'), size: const Size(390, 2400));
      final before = [for (final x in t.widgetList<AyahText>(find.byType(AyahText))) x.ayah.text];
      expect(find.byKey(const ValueKey('quran.read.focus')), findsNothing);
      await _tap(t, 'quran.read.focus.on');
      expect(find.byKey(const ValueKey('quran.read.focus')), findsOneWidget);
      expect(find.byKey(const ValueKey('quran.read.reciter')), findsNothing, reason: 'the tools are gone');
      expect(find.byKey(const ValueKey('quran.read.audio')), findsNothing, reason: 'the controls wait for a tap');
      await _tap(t, 'quran.read.ayah.0');
      expect(find.byKey(const ValueKey('quran.read.audio')), findsOneWidget);
      await _tap(t, 'quran.read.paper.dark');
      await _tap(t, 'quran.read.paper.cream');
      expect([for (final x in t.widgetList<AyahText>(find.byType(AyahText))) x.ayah.text], before);
      await _tap(t, 'quran.read.focus.exit');
      expect(find.byKey(const ValueKey('quran.read.focus')), findsNothing);
      expect(find.byKey(const ValueKey('quran.read.focus.on')), findsOneWidget);
    });

    testWidgets('the text is the answer\'s, character for character, with its basmalas and its source', (t) async {
      await _pump(t, _reader(const QuranPlace.page(604), 'page_604'), size: const Size(390, 4000));
      final p = _passage('page_604');
      final texts = t.widgetList<AyahText>(find.byType(AyahText)).toList();
      expect([for (final x in texts) x.ayah.text], [for (final a in p.ayat) a.text]);
      expect(texts.every((x) => x.hide == 0), isTrue);
      final drawn = [for (final r in t.widgetList<RichText>(find.byType(RichText))) r.text.toPlainText()];
      for (final a in p.ayat) {
        expect(drawn.where((d) => d.contains(a.text)), isNotEmpty, reason: a.ref);
      }
      final basmalas = t.widgetList<BasmalaHeader>(find.byType(BasmalaHeader)).toList();
      expect(basmalas, hasLength(p.ayat.where((a) => a.basmala).length));
      expect(basmalas.every((b) => b.text == p.basmala), isTrue);
      expect(find.byType(QuranSourceLine), findsOneWidget);
    });

    testWidgets('al-Fatiha has its basmala as its first ayah, not above it', (t) async {
      await _pump(t, _reader(const QuranPlace.surah(1), 'surah_1'), size: const Size(390, 2000));
      expect(find.byType(BasmalaHeader), findsNothing);
      expect(t.widgetList<AyahText>(find.byType(AyahText)), hasLength(7));
      expect(find.byKey(const ValueKey('quran.read.previous')), findsNothing, reason: 'nothing before the first surah');
      expect(find.byKey(const ValueKey('quran.read.next')), findsOneWidget);
    });

    testWidgets('opens on the ayah, both ways scroll, and reports where the person stopped', (t) async {
      final stops = <int>[];
      await _pump(t, _reader(const QuranPlace.surah(67, ayah: 15), 'surah_67', onStopped: (a) => stops.add(a.ayah)));
      final row = find.byKey(const ValueKey('quran.read.ayah.14'));
      expect(row, findsOneWidget);
      expect(t.getTopLeft(row).dy, lessThan(80));
      await t.drag(find.byType(CustomScrollView), const Offset(0, 1500));
      await _frames(t, 15);
      expect(stops.last, lessThan(15));
      await t.drag(find.byType(CustomScrollView), const Offset(0, 20000));
      await _frames(t, 15);
      expect(find.byKey(const ValueKey('quran.read.ayah.0')), findsOneWidget);
      expect(stops.last, 1);
    });

    testWidgets('started on the last ayah the window has no blank under the end', (t) async {
      await _pump(t, _reader(const QuranPlace.surah(67, ayah: 30), 'surah_67', audio: false));
      final next = find.byKey(const ValueKey('quran.read.next'));
      expect(next, findsOneWidget);
      expect(t.getBottomLeft(next).dy, greaterThan(844 - 60));
    });

    testWidgets('text size, play from an ayah, and no audio bar without a reciter', (t) async {
      final played = <int>[];
      await _pump(t, _reader(const QuranPlace.surah(112), 'surah_112', onPlay: played.add));
      double size() => t.widget<AyahText>(find.byType(AyahText).first).size;
      final before = size();
      await _tap(t, 'quran.read.size.more');
      expect(size(), greaterThan(before));
      await _tap(t, 'quran.read.ayah.1');
      await _tap(t, 'quran.read.play');
      expect(played, [1, 0]);
      await _pump(t, KeyedSubtree(key: UniqueKey(), child: _reader(const QuranPlace.surah(112), 'surah_112', audio: false)));
      expect(find.byKey(const ValueKey('quran.read.audio')), findsNothing);
    });

    testWidgets('the page: next stays in one reader, and a failure can be tried again', (t) async {
      final hub = _Hub();
      await _pump(t, QuranReaderPage(place: const QuranPlace.surah(67), api: hub), scaffold: false);
      expect(find.byType(AyahText), findsWidgets);
      hub.error = ApiException(statusCode: 500, message: 'x');
      t.widget<QuranReaderView>(find.byType(QuranReaderView)).onGo!(const QuranPlace.surah(112));
      await _frames(t);
      expect(find.byType(AyahText), findsNothing);
      hub.error = null;
      await t.tap(find.text(translate('retry')).first);
      await _frames(t);
      expect(t.widget<AyahText>(find.byType(AyahText).first).ayah.surah, 112);
      expect(hub.log, ['surah 67 ', 'surah 112 ', 'surah 112 ']);
      await _close(t);
    });

    testWidgets('the page: focus covers the whole window (its own route), and back leaves it', (t) async {
      final hub = _Hub();
      await _pump(t, QuranReaderPage(place: const QuranPlace.surah(112), api: hub, meanings: _NoMeanings()), size: const Size(1400, 900), scaffold: false);
      expect(find.byKey(const ValueKey('quran.read.contents')), findsOneWidget);
      await _tap(t, 'quran.read.focus.on');
      expect(find.byKey(const ValueKey('quran.read.focus')), findsOneWidget);
      expect(find.byKey(const ValueKey('quran.read.contents')), findsNothing, reason: 'the page under it is covered');
      expect(t.getSize(find.byKey(const ValueKey('quran.read.focus'))).width, 1400);
      // the system's back
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await _frames(t);
      expect(find.byKey(const ValueKey('quran.read.focus')), findsNothing);
      expect(find.byKey(const ValueKey('quran.read.focus.on')), findsOneWidget);
      // in again, and out by the button
      await _tap(t, 'quran.read.focus.on');
      await _tap(t, 'quran.read.ayah.0');
      await _tap(t, 'quran.read.focus.exit');
      expect(find.byKey(const ValueKey('quran.read.focus')), findsNothing);
      expect(find.byKey(const ValueKey('quran.read.contents')), findsOneWidget);
      await _close(t);
    });

    testWidgets('switched off for everyone: no request, a plain state', (t) async {
      AppConfig.disableList = ['student_tab_quran'];
      addTearDown(() => AppConfig.disableList = []);
      final hub = _Hub();
      await _pump(t, QuranReaderPage(place: const QuranPlace.surah(67), api: hub), scaffold: false);
      expect(hub.log, isEmpty);
      expect(find.text('hub_q_unavailable'.tr), findsOneWidget);
      await _close(t);
    });

    test('the neighbours stop at both ends', () {
      expect(const QuranPlace.surah(1).neighbour(-1), isNull);
      expect(const QuranPlace.surah(114).neighbour(1), isNull);
      expect(const QuranPlace.page(604).neighbour(1), isNull);
      expect(const QuranPlace.juz(30).neighbour(1), isNull);
      expect(const QuranPlace.juz(29).neighbour(1), const QuranPlace.juz(30));
    });

    test('where a person stopped: theirs alone, never in the preferences', () async {
      QuranReading.stoppedAt('1', const QuranPlace.surah(67, ayah: 5));
      QuranReading.keepSize('1', 3);
      expect(QuranReading.placeOf('1'), const QuranPlace.surah(67, ayah: 5));
      expect(QuranReading.placeOf('2'), isNull);
      expect(QuranReading.placeOf(null), isNull);
      QuranReading.stoppedAt(null, const QuranPlace.page(3));
      expect(QuranReading.placeOf('1'), const QuranPlace.surah(67, ayah: 5));
      QuranReading.keepSize('2', 1);
      expect(QuranReading.placeOf('1'), isNull, reason: 'the next account wipes the last one');
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    });
  });

  group('plans', () {
    final plans = [
      _plan(1, state: 'done', from: 67, to: 67),
      _plan(2),
      _plan(3, scope: 'pages', from: 582, to: 604, state: 'paused'),
      _plan(4, scope: 'juz', from: 29, to: 30, goal: 50),
    ];

    testWidgets('list, empty list and form fit', (t) async {
      for (final l in [plans, const <QuranMemoPlan>[]]) {
        await expectNoLayoutErrors(
            t,
            () => QuranPlansView(
                plans: l, surahName: quranNames(_index), busyId: 2, onNew: () {}, onEdit: (_) {}, onToggle: (_) {}, onDelete: (_) {}, onOpen: (_) {}));
      }
      for (final s in kQuranPlanScopes) {
        await expectNoLayoutErrors(t, () => QuranPlanForm(key: ValueKey(s), index: _index, initialScope: s, onSave: (_) async => _plan(1)));
      }
      await expectNoLayoutErrors(t, () => QuranPlanForm(index: _index, plan: _plan(2), onSave: (_) async => _plan(1)));
    });

    test('a plan in words, and where it goes on', () {
      final name = quranNames(_index);
      expect(quranPlanTitle(plans[0], name), contains(_index.surah(67)!.name.text));
      expect(quranPlanTitle(plans[2], name), allOf(contains('582'), contains('604')));
      expect(quranPlanPlace(plans[1]), const QuranPlace.surah(113, ayah: 1));
      expect(quranPlanPlace(plans[0]), const QuranPlace.surah(67));
    });

    testWidgets('start, pause, delete', (t) async {
      final hub = _Hub(plans: [_plan(2)]);
      await _pump(t, QuranPlansPage(api: hub), scaffold: false);
      await _tap(t, 'quran.plan.new');
      expect(find.byType(QuranPlanForm), findsOneWidget);
      await _tap(t, 'quran.plan.save');
      expect(hub.log.last, 'create surah 114-114 3');
      expect(find.byType(QuranPlanForm), findsNothing);
      expect(find.byKey(const ValueKey('quran.plan.9')), findsOneWidget);

      await _tap(t, 'quran.plan.toggle.2');
      expect(hub.log.last, 'update 2 null paused');
      expect(find.text('hub_q_state_paused'.tr), findsOneWidget);

      await _tap(t, 'quran.plan.delete.2');
      expect(hub.log.last, startsWith('update'), reason: 'asks first');
      await t.tap(find.text('hub_q_delete'.tr).last);
      await _frames(t);
      expect(hub.log.last, 'delete 2');
      expect(find.byKey(const ValueKey('quran.plan.2')), findsNothing);
      await _close(t);
    });

    testWidgets('a refused plan stays in the sheet with what was chosen', (t) async {
      final hub = _Hub(plans: [_plan(2)]);
      await _pump(t, QuranPlansPage(api: hub), scaffold: false);
      await _tap(t, 'quran.plan.new');
      await t.enterText(find.descendant(of: find.byKey(const ValueKey('quran.plan.goal')), matching: find.byType(EditableText)), '99');
      await _tap(t, 'quran.plan.save');
      expect(hub.log.where((l) => l.startsWith('create')), isEmpty, reason: 'past the limit: nothing is sent');
      await t.enterText(find.descendant(of: find.byKey(const ValueKey('quran.plan.goal')), matching: find.byType(EditableText)), '5');
      hub.error = ApiException(statusCode: 409, code: 'quran_plan_exists', message: 'x');
      await _tap(t, 'quran.plan.save');
      expect(find.byType(QuranPlanForm), findsOneWidget);
      hub.error = null;
      await _tap(t, 'quran.plan.save');
      expect(hub.log.last, 'create surah 114-114 5');
      await _close(t);
    });

    testWidgets('the student\'s switch is off: the switch card, then the plans', (t) async {
      final hub = _Hub(plans: [_plan(2)])..enabled = false;
      await _pump(t, QuranPlansPage(api: hub), scaffold: false);
      expect(find.byType(QuranHubOffCard), findsOneWidget);
      await _tap(t, 'quran.hub.switch');
      expect(hub.log, contains('hub true'));
      expect(find.byKey(const ValueKey('quran.plan.2')), findsOneWidget);
      await _close(t);
    });
  });

  group('progress', () {
    QuranHubProgress own({int cards = 90, List<QuranMemoPlan>? plans}) => QuranHubProgress.fromJson({
          'surahs': [
            {'surah': 112, 'memorized_ayahs': 4, 'total_ayahs': 4},
          ],
          'juz': [for (var j = 1; j <= 30; j++) {'juz': j, 'percent': j == 30 ? 12.0 : 0.0}],
          'recent': [],
          'memorized_total': 4,
          'total_ayahs': 6236,
          'cards': {'total': cards, 'due': cards ~/ 9, 'weak': cards ~/ 30, 'by_box': {'1': 20, '2': 10, '3': 30, '4': 10, '5': 20}},
        }).copyPlans(plans ?? const []);

    Widget view(QuranHubProgress? o, {VoidCallback? onPlans, VoidCallback? onReview, ValueChanged<int>? onSurah}) => QuranProgressView(
        meta: _meta, progress: (o ?? own()).base, mine: o != null, own: o, onPlans: onPlans, onReview: onReview, onSurah: onSurah);

    testWidgets('fits with plans and cards', (t) async {
      await expectNoLayoutErrors(t, () => view(own(plans: [_plan(1), _plan(2, scope: 'juz', from: 1, to: 30)]), onPlans: () {}, onReview: () {}, onSurah: (_) {}));
      await expectNoLayoutErrors(t, () => view(own(cards: 0), onPlans: () {}));
    });

    testWidgets('a teacher or a parent sees no plans and no review cards', (t) async {
      await _pump(t, view(null), size: const Size(1360, 2400));
      expect(find.byKey(const ValueKey('quran.progress.plans')), findsNothing);
      expect(find.byKey(const ValueKey('quran.progress.strength')), findsNothing);
    });

    testWidgets('the student: plans, review, and a surah opens in the reader', (t) async {
      final seen = <String>[];
      await _pump(t, view(own(), onPlans: () => seen.add('plans'), onReview: () => seen.add('review'), onSurah: (n) => seen.add('surah $n')),
          size: const Size(1360, 2400));
      await t.tap(find.text('hub_q_plan_start'.tr));
      await _tap(t, 'quran.progress.review');
      expect(seen, ['plans', 'review']);
      final row = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('quran.surah.'));
      expect(row, findsWidgets);
      await t.tap(row.first);
      expect(seen.last, startsWith('surah '));
    });
  });
}

extension on QuranHubProgress {
  QuranHubProgress copyPlans(List<QuranMemoPlan> p) => QuranHubProgress(
      base: base, surahs: surahs, juz: juz, logTotal: logTotal, cardsTotal: cardsTotal, cardsDue: cardsDue, cardsWeak: cardsWeak, byBox: byBox, plans: p);
}
