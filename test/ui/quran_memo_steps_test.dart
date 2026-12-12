// The daily memorising session's listening steps (lib/features/quran/memo/memo_steps.dart): repeat after me (the
// reciter waits, the learner's turn has its cue and its sound), read with me (straight through), fill the gaps (a
// whole ayah hidden, a timed turn, "I'm done", the check, the second round's swap, the one-ayah case), no reciter
// (one silent step), the player's additions (an ayah's length, recite to its end), and no overflow in any state.
//
// The ayat are the fixtures' own (test/fixtures/hubs/quran.json, test/fixtures/games/quran_hard_ayat.txt): no test
// types Quran text, and every state draws it exactly as sent.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/offline/sync/local_db.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/core/offline/sync/outbox.dart';
import 'package:flutter_education_app/core/offline/sync/sync_status.dart';
import 'package:flutter_education_app/features/games/core/game_audio.dart';
import 'package:flutter_education_app/features/games/paths/path_kit.dart';
import 'package:flutter_education_app/features/games/paths/path_player.dart';
import 'package:flutter_education_app/features/games/paths/paths_api.dart';
import 'package:flutter_education_app/features/games/shell/game_sounds.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/quran/memo/memo_steps.dart';
import 'package:flutter_education_app/features/quran/memo/quran_today_session.dart';
import 'package:flutter_education_app/features/quran/reader/quran_place.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../games/v5_quran_path_test.dart' show FakeVoice, NoCache, ikhlas, settle;
import 'layout_harness.dart';

final _today = QuranToday.fromJson([for (final x in jsonDecode(File('test/fixtures/hubs/quran.json').readAsStringSync()) as List) (x as Map)['body']][6]);

/// 112:1–2 as the server sends them (a whole file per ayah: no window, so no length in the file).
List<QuranAyah> get _two => _today.plans.first.ayat;

/// The same two without a reciter.
List<QuranAyah> get _silent => [for (final a in _two) QuranAyah(surah: a.surah, ayah: a.ayah, text: a.text, words: a.words, basmala: a.basmala)];

/// 112:1–4 of the Tanzil fixture, a 3 s window of one surah file each.
List<QuranAyah> get _four => [
      for (final (i, a) in ikhlas().indexed)
        QuranAyah(
          surah: a.$1,
          ayah: a.$2,
          text: a.$3,
          words: a.$3.split(' '),
          audio: RecitationSegment(url: 'https://cdn.example/r/112.mp3', startMs: i * 4000, endMs: i * 4000 + 3000, reciter: 'husary', ref: '112:${a.$2}'),
        ),
    ];

/// A player that plays nothing: the test says when an ayah ends and when the reciter waits.
class _Player extends PathPlayer {
  final log = <String>[];
  bool _on = false, _wait = false, _echoOn = false;
  int? _cur;
  Completer<bool>? _one;

  @override
  bool get playing => _on;
  @override
  bool get waiting => _wait;
  @override
  bool get echo => _echoOn;
  @override
  int? get current => _cur;

  @override
  void setEcho(bool on) => _echoOn = on;

  @override
  Future<void> play([int? from]) async {
    log.add('play ${from ?? 0}${_echoOn ? ' echo' : ''}');
    _on = true;
    _wait = false;
    _cur = from ?? 0;
    notifyListeners();
  }

  @override
  Future<void> pause() async {
    final one = _one;
    _one = null;
    if (one != null && !one.isCompleted) one.complete(false);
    if (!_on) return;
    log.add('pause');
    _on = false;
    _wait = false;
    notifyListeners();
  }

  @override
  Future<bool> recite(int i) {
    log.add('recite $i');
    _on = true;
    _cur = i;
    final one = _one = Completer<bool>();
    notifyListeners();
    return one.future;
  }

  /// The ayah being recited ended by itself.
  void ended() {
    _on = false;
    notifyListeners();
    final one = _one;
    _one = null;
    one?.complete(true);
  }

  /// Echo mode: the reciter waits for the learner, then goes on to ayah [i]; [finish]: the passage is over.
  void turn() {
    _wait = true;
    notifyListeners();
  }

  void next(int i) {
    _wait = false;
    _cur = i;
    notifyListeners();
  }

  void finish() {
    _on = false;
    _wait = false;
    notifyListeners();
  }
}

class _Api extends QuranHubApi {
  final log = <String>[];
  @override
  Future<QuranLearned> learned(List<String> refs) async {
    log.add('learned ${refs.join(' ')}');
    return (created: refs.length, already: 0, cards: refs.length, plans: const <QuranMemoPlan>[]);
  }
}

class _Voice implements GameVoice {
  _Voice(this.asset, this.log);
  final String asset;
  final List<String> log;
  @override
  Future<void> play() async => log.add(asset);
  @override
  Future<void> dispose() async {}
}

QuranMemoCues _cues(List<String> heard, {bool prompt = false}) => QuranMemoCues(voices: (a) => _Voice(a, heard), exists: (a) async => prompt);

Finder _k(String key) => find.byKey(ValueKey(key));

Future<void> _frames(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _pump(WidgetTester t, Widget w) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(420, 2600);
  addTearDown(t.view.reset);
  await t.pumpWidget(layoutHost(w, scale: 1, scaffold: false));
  await _frames(t);
}

Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 1));
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_k(key));
  await t.pump();
  await t.tap(_k(key));
  await _frames(t);
}

/// Into step [n] (0-based) from the first.
Future<void> _toStep(WidgetTester t, int n) async {
  for (var i = 0; i < n; i++) {
    await _tap(t, 'v5.path.memorized');
  }
}

int _hideOf(WidgetTester t, int i) => t.widget<AyahText>(_k('v5.path.ayah.$i')).hide;

/// The text drawn for ayah [i]: its spans, the number mark left out.
String _drawn(WidgetTester t, int i) {
  final text = t.widget<Text>(find.descendant(of: _k('v5.path.ayah.$i'), matching: find.byWidgetPredicate((w) => w is Text && w.textSpan != null)));
  return [for (final s in (text.textSpan! as TextSpan).children!) if (s is TextSpan) s.text ?? ''].join();
}

void _sameText(WidgetTester t, List<QuranAyah> ayat) {
  for (final (i, a) in ayat.indexed) {
    expect(_drawn(t, i), a.text, reason: 'ayah ${a.ref} as sent');
  }
}

String _cue(WidgetTester t) => t.widget<QuranMemoCue>(find.byType(QuranMemoCue)).text;

Color? _row(WidgetTester t, int i) => (t.widget<AnimatedContainer>(_k('v5.path.ayah.row.$i')).decoration as BoxDecoration?)?.color;

void main() {
  setUpAll(() {
    translation = {
      ...jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>,
      for (final f in [File('docs/hubs/strings/new_u3b.json'), File('assets/_memo_steps_strings.json')])
        if (f.existsSync()) ...jsonDecode(f.readAsStringSync()) as Map<String, dynamic>,
    };
  });
  setUp(() async {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
    QuranReading.clear();
    SharedPreferences.setMockInitialValues({});
    GameFeedback.instance.reset();
    await GameAudio.instance.reset();
    GameAudio.instance.cache = NoCache();
    final db = MemoryLocalDb();
    final before = Outbox.instance;
    Outbox.instance = Outbox(open: () async => db, userId: () async => 3, available: () => true, status: SyncStatus());
    addTearDown(() => Outbox.instance = before);
  });
  tearDown(() async {
    GameFeedback.instance.reset();
    await GameAudio.instance.reset();
  });

  test('the strings: every new key has both languages and the steps have short, distinct names', () {
    final all = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    final mine = {for (final e in all.entries) if (e.key.startsWith('hub_q_ms_')) e.key: e.value};
    expect(mine, isNotEmpty);
    for (final e in mine.entries) {
      expect(e.key, startsWith('hub_q_ms_'));
      expect('${(e.value as Map)['en'] ?? ''}', isNotEmpty, reason: e.key);
      expect('${(e.value as Map)['ar'] ?? ''}', isNotEmpty, reason: e.key);
    }
    for (final lang in ['en', 'ar']) {
      AppConfig.lang = lang;
      final names = [for (final s in QuranMemoStep.values) s.short];
      expect(names.toSet(), hasLength(names.length));
      expect([for (final s in QuranMemoStep.values) s.title].every((x) => !x.startsWith('hub_q_')), isTrue);
    }
    expect(quranMemoSteps(audio: true), hasLength(6));
    expect(quranMemoSteps(audio: false), [QuranMemoStep.aloud, QuranMemoStep.some, QuranMemoStep.most, QuranMemoStep.memory]);
  });

  group('the player', () {
    test('an ayah\'s length: its window, else as long as it was heard, else its words; the speed counts; never under 1.5 s', () {
      final words = PathAyah(surah: 112, ayah: 1, text: _two.first.text);
      expect(pathAyahMs(words), _two.first.text.split(' ').length * PathPlayer.msPerWord);
      expect(pathAyahMs(words, heardMs: 4200), 4200);
      expect(pathAyahMs(words, heardMs: 4200, speed: 1.25), 3360);
      final window = PathAyah(surah: 112, ayah: 1, text: 'x', audio: const RecitationSegment(url: 'u', startMs: 4000, endMs: 9000));
      expect(pathAyahMs(window, heardMs: 1), 5000, reason: 'the window wins');
      expect(pathAyahMs(PathAyah(surah: 112, ayah: 2, text: _two[1].text)), 1500, reason: 'two words: the floor');
    });

    testWidgets('recite: true at the end of the ayah, with how long it took; false when it is paused', (tester) async {
      final voice = FakeVoice();
      GameAudio.instance.voiceFactory = () => voice;
      final player = PathPlayer()
        ..load([for (final a in _two) PathAyah(surah: a.surah, ayah: a.ayah, text: a.text, audio: a.audio)], reciter: 'alafasy');
      addTearDown(player.dispose);
      bool? ended;
      unawaited(player.recite(0).then((v) => ended = v));
      await settle(tester);
      expect((player.current, player.playing), (0, true));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
      voice.done.add(null); // a whole file ends by itself
      await settle(tester);
      expect(ended, isTrue);
      expect(player.playing, isFalse);
      expect(player.heardMs(0), inInclusiveRange(350, 1500));
      expect(player.ayahMs(0), greaterThanOrEqualTo(1500));
      bool? stopped;
      unawaited(player.recite(1).then((v) => stopped = v));
      await settle(tester);
      await tester.runAsync(player.pause);
      await settle(tester);
      expect(stopped, isFalse);
      expect(await player.recite(-1), isFalse, reason: 'no audio there');
    });

    test('the second half of a one-ayah gap: half its words faded, the text unchanged', () {
      for (final a in [..._two, ..._four]) {
        final spans = AyahText.spans(a.text, hide: kHideSecondHalf, faded: const TextStyle(color: Colors.transparent));
        expect(spans.map((s) => s.toPlainText()).join(), a.text);
        final faded = [for (final s in spans) (s as TextSpan).style != null];
        expect(faded.first, a.text.split(' ').length < 2, reason: 'the start stays');
        expect(faded.last, isTrue, reason: 'the end is hidden');
      }
    });
  });

  group('repeat after me', () {
    testWidgets('the reciter starts in echo mode; his wait is the learner\'s turn, with a cue and one sound a turn', (t) async {
      final player = _Player(), heard = <String>[];
      await _pump(t, QuranMemoSession(ayat: _two, api: _Api(), player: player, cues: _cues(heard)));
      expect(player.log, ['play 0 echo']);
      expect(find.text('Step 1 of 6'), findsOneWidget);
      expect(_k('quran.memo.stepper'), findsOneWidget);
      for (var i = 0; i < 6; i++) {
        expect(_k('quran.memo.step.$i'), findsOneWidget);
      }
      expect(find.text('hub_q_ms_repeat'.tr), findsOneWidget);
      expect(_cue(t), 'hub_q_ms_cue_listen'.tr);
      expect(_k('v5.path.play'), findsOneWidget, reason: 'the player bar stays in this step');
      _sameText(t, _two);
      player.turn();
      await _frames(t);
      expect(_cue(t), 'hub_q_ms_cue_turn'.tr);
      expect(find.byIcon(Icons.mic_rounded), findsOneWidget);
      expect(_row(t, 0), isNot(_row(t, 1)), reason: 'the ayah stays lit while the learner repeats it');
      expect(heard, [QuranMemoCues.chime]);
      await _frames(t); // a rebuild is not a new turn
      expect(heard, hasLength(1));
      player.next(1);
      await _frames(t);
      expect(_cue(t), 'hub_q_ms_cue_listen'.tr);
      player.turn();
      await _frames(t);
      expect(heard, [QuranMemoCues.chime, QuranMemoCues.chime]);
      player.finish();
      await _frames(t);
      expect(_cue(t), 'hub_q_ms_cue_done'.tr);
      _sameText(t, _two);
      await _close(t);
    });

    testWidgets('with the recorded "repeat after me" the first turn says it instead of the chime', (t) async {
      final player = _Player(), heard = <String>[];
      await _pump(t, QuranMemoSession(ayat: _two, api: _Api(), player: player, cues: _cues(heard, prompt: true)));
      player.turn();
      await _frames(t);
      player.next(1);
      player.turn();
      await _frames(t);
      expect(heard, [QuranMemoCues.prompt, QuranMemoCues.chime]);
      await _close(t);
    });

    testWidgets('the effects switch off: no sound, the cue still shows', (t) async {
      final player = _Player(), heard = <String>[];
      SharedPreferences.setMockInitialValues({'games.muted': true}); // the cues read the switch from the device
      await _pump(t, QuranMemoSession(ayat: _two, api: _Api(), player: player, cues: _cues(heard)));
      player.turn();
      await _frames(t);
      expect(_cue(t), 'hub_q_ms_cue_turn'.tr);
      expect(heard, isEmpty);
      await _close(t);
    });
  });

  group('read with me', () {
    testWidgets('straight through with echo off; the cue; back is repeat after me again', (t) async {
      final player = _Player();
      await _pump(t, QuranMemoSession(ayat: _two, api: _Api(), player: player, cues: _cues([])));
      await _toStep(t, 1);
      expect(player.log, ['play 0 echo', 'pause', 'play 0']);
      expect(find.text('hub_q_ms_with'.tr), findsOneWidget);
      expect(_cue(t), 'hub_q_ms_cue_with'.tr);
      _sameText(t, _two);
      player.next(1);
      await _frames(t);
      expect(_cue(t), 'hub_q_ms_cue_with'.tr, reason: 'no waiting in this step');
      player.finish();
      await _frames(t);
      expect(_cue(t), 'hub_q_ms_cue_done'.tr);
      await _tap(t, 'quran.memo.back');
      expect(player.log.last, 'play 0 echo');
      expect(find.text('hub_q_ms_repeat'.tr), findsOneWidget);
      await _close(t);
    });
  });

  group('fill the gaps', () {
    testWidgets('two ayat: the reciter stops before the gap, the turn ends by itself, the check; round two swaps them', (t) async {
      final player = _Player(), heard = <String>[];
      await _pump(t, QuranMemoSession(ayat: _two, api: _Api(), player: player, cues: _cues(heard)));
      await _toStep(t, 2);
      expect(find.text('hub_q_ms_gaps'.tr), findsOneWidget);
      expect(_k('v5.path.play'), findsNothing, reason: 'the step plays the reciter itself');
      expect(player.log.last, 'recite 0');
      expect(_cue(t), 'hub_q_ms_cue_listen'.tr);
      expect((_hideOf(t, 0), _hideOf(t, 1)), (0, kHideAll));
      expect(find.text('Round 1 of 2'), findsOneWidget);
      _sameText(t, _two);

      player.ended();
      await t.pump();
      expect(_cue(t), 'hub_q_ms_cue_gap'.tr);
      final ms = (pathAyahMs(PathAyah(surah: 112, ayah: 2, text: _two[1].text)) * QuranGapDrill.turnFactor).round();
      expect(t.widget<QuranCountdown>(find.byType(QuranCountdown)).ms, ms);
      expect(heard, [QuranMemoCues.chime]);
      expect(_k('quran.memo.finished'), findsOneWidget);
      expect(player.log.last, 'recite 0', reason: 'nothing plays in the learner\'s turn');
      _sameText(t, _two);
      await t.pump(Duration(milliseconds: ms - 100));
      expect(_cue(t), 'hub_q_ms_cue_gap'.tr);
      await t.pump(const Duration(milliseconds: 200));
      await t.pump();
      expect(player.log.last, 'recite 1', reason: 'the countdown ended by itself');
      expect(_cue(t), 'hub_q_ms_cue_check'.tr);
      expect(_hideOf(t, 1), 0, reason: 'shown while it is recited');
      _sameText(t, _two);

      player.ended();
      await t.pump();
      expect(find.text('Round 2 of 2'), findsOneWidget);
      expect(_cue(t), 'hub_q_ms_cue_gap'.tr);
      expect((_hideOf(t, 0), _hideOf(t, 1)), (kHideAll, 0), reason: 'the other ayah is the gap now');
      expect(player.log.last, 'recite 1');
      _sameText(t, _two);
      await _tap(t, 'quran.memo.finished');
      expect(player.log.last, 'recite 0', reason: '"I\'m done" ends the turn at once');
      expect(_hideOf(t, 0), 0);
      player.ended();
      await t.pump();
      expect(player.log.last, 'recite 1');
      player.ended();
      await _frames(t);
      expect(_cue(t), 'hub_q_ms_cue_done'.tr);
      expect(find.text('hub_q_ms_again'.tr), findsOneWidget);
      expect(heard, [QuranMemoCues.chime, QuranMemoCues.chime]);
      _sameText(t, _two);
      await _tap(t, 'quran.memo.start');
      expect(player.log.last, 'recite 0', reason: 'again from the top');
      expect((_hideOf(t, 0), _hideOf(t, 1)), (0, kHideAll));
      await _close(t);
    });

    testWidgets('one ayah: its second half hidden, the learner recites it all first, then the reciter, shown', (t) async {
      final one = [_two.first];
      final player = _Player();
      await _pump(t, QuranMemoSession(ayat: one, api: _Api(), player: player, cues: _cues([])));
      await _toStep(t, 2);
      expect(find.text('hub_q_ms_gaps_one_sub'.tr), findsOneWidget);
      expect(_cue(t), 'hub_q_ms_cue_gap_one'.tr);
      expect(_hideOf(t, 0), kHideSecondHalf);
      expect(find.textContaining('Round'), findsNothing);
      expect(player.log.where((l) => l.startsWith('recite')), isEmpty, reason: 'the learner first');
      _sameText(t, one);
      final ms = t.widget<QuranCountdown>(find.byType(QuranCountdown)).ms;
      expect(ms, (pathAyahMs(PathAyah(surah: 112, ayah: 1, text: one.first.text)) * QuranGapDrill.turnFactor).round());
      await t.pump(Duration(milliseconds: ms + 50));
      await t.pump();
      expect(player.log.last, 'recite 0');
      expect(_hideOf(t, 0), 0);
      player.ended();
      await _frames(t);
      expect(_cue(t), 'hub_q_ms_cue_done'.tr);
      _sameText(t, one);
      await _close(t);
    });

    testWidgets('four ayat: every ayah is a gap once over the two rounds, each turn sized by its own ayah', (t) async {
      final ayat = [for (final a in _four) PathAyah(surah: a.surah, ayah: a.ayah, text: a.text, audio: a.audio)];
      final log = <String>[];
      final drill = QuranGapDrill(
        count: ayat.length,
        recite: (i) async {
          log.add('recite $i');
          return true;
        },
        canRecite: (_) => true,
        ayahMs: (i) => pathAyahMs(ayat[i]),
        onTurn: () => log.add('turn'),
      );
      addTearDown(drill.dispose);
      expect(drill.gapsOf(0), {1, 3});
      expect(drill.gapsOf(1), {0, 2});
      final hiddenSeen = <int>{};
      drill.addListener(() {
        for (var i = 0; i < ayat.length; i++) {
          if (drill.hideAt(i) != 0) hiddenSeen.add(i);
        }
        if (drill.phase == QuranGapPhase.turn) log.add('ms ${drill.turnMs}');
      });
      drill.start();
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(seconds: 4));
      }
      expect(drill.phase, QuranGapPhase.done);
      expect(hiddenSeen, {0, 1, 2, 3});
      expect(log, [
        'recite 0', 'ms 3600', 'turn', 'recite 1', 'recite 2', 'ms 3600', 'turn', 'recite 3', //
        'ms 3600', 'turn', 'recite 0', 'recite 1', 'ms 3600', 'turn', 'recite 2', 'recite 3',
      ]);
    });

    testWidgets('pause stops the turn and the reciter; start goes on; leaving the step stops it all', (t) async {
      final player = _Player();
      await _pump(t, QuranMemoSession(ayat: _two, api: _Api(), player: player, cues: _cues([])));
      await _toStep(t, 2);
      player.ended();
      await t.pump();
      expect(_cue(t), 'hub_q_ms_cue_gap'.tr);
      await _tap(t, 'quran.memo.pause');
      expect(_cue(t), 'hub_q_ms_cue_ready'.tr);
      expect(find.byType(QuranCountdown), findsNothing);
      final n = player.log.length;
      await t.pump(const Duration(seconds: 10));
      expect(player.log, hasLength(n), reason: 'nothing goes on by itself');
      await _tap(t, 'quran.memo.start');
      expect(_cue(t), 'hub_q_ms_cue_gap'.tr, reason: 'on from the gap it stopped at');
      await _tap(t, 'v5.path.memorized');
      expect(find.text('hub_q_step_1'.tr), findsOneWidget);
      expect(find.byType(QuranMemoCue), findsNothing);
      final m = player.log.length;
      await t.pump(const Duration(seconds: 10));
      expect(player.log, hasLength(m), reason: 'the old turn does not come back');
      expect((_hideOf(t, 0), _hideOf(t, 1)), (1, 1));
      _sameText(t, _two);
      await _close(t);
    });
  });

  group('no reciter', () {
    testWidgets('one silent "read it aloud" step, then the hide steps and learned: never a dead screen', (t) async {
      final player = _Player(), api = _Api();
      await _pump(t, QuranMemoSession(ayat: _silent, api: api, player: player, cues: _cues([])));
      expect(find.text('Step 1 of 4'), findsOneWidget);
      expect(find.text('hub_q_ms_aloud'.tr), findsOneWidget);
      expect(find.byType(QuranMemoCue), findsNothing);
      expect(find.text('v5_path_no_audio'.tr), findsOneWidget);
      expect(player.log, isEmpty);
      _sameText(t, _silent);
      for (final title in ['hub_q_step_1', 'hub_q_step_2', 'hub_q_step_3']) {
        await _tap(t, 'v5.path.memorized');
        expect(find.text(title.tr), findsOneWidget);
        _sameText(t, _silent);
      }
      await _tap(t, 'v5.path.memorized');
      expect(api.log, ['learned ${_silent.map((a) => a.ref).join(' ')}']);
      expect(_k('quran.done'), findsOneWidget);
      await _close(t);
    });
  });

  group('no overflow', () {
    testWidgets('the cue in every state and the stepper on every step', (t) async {
      final steps = quranMemoSteps(audio: true);
      for (var i = 0; i < steps.length; i++) {
        await expectNoLayoutErrors(t, () => QuranMemoStepper(steps: steps, index: i));
      }
      for (final phase in QuranGapPhase.values) {
        await expectNoLayoutErrors(
          t,
          () => QuranMemoCue(
            text: quranGapCueText(phase, oneAyah: false),
            turn: phase == QuranGapPhase.turn,
            turnMs: phase == QuranGapPhase.turn ? 3600 : null,
            turnId: 1,
            meta: 'hub_q_ms_round'.tr.replaceAll('{n}', '1').replaceAll('{t}', '2'),
            actions: [
              if (phase == QuranGapPhase.turn) AppButton.tonal(label: 'hub_q_ms_finished'.tr, icon: Icons.check_rounded, onPressed: () {}),
              AppButton.ghost(label: (phase == QuranGapPhase.done ? 'hub_q_ms_again' : 'hub_q_ms_pause').tr, icon: Icons.pause_rounded, onPressed: () {}),
            ],
          ),
        );
      }
      await expectNoLayoutErrors(t, () => QuranMemoCue(text: 'hub_q_ms_cue_turn'.tr, turn: true));
    });

    testWidgets('the session on each step, a turn of the gaps included, and without a reciter', (t) async {
      late _Player player;
      Widget session(List<QuranAyah> ayat) {
        player = _Player();
        return QuranMemoSession(ayat: ayat, api: _Api(), player: player, cues: _cues([]));
      }

      for (var step = 0; step < 6; step++) {
        await expectNoLayoutErrors(t, () => session(_four), scaffold: false, act: (t) async {
          await _toStep(t, step);
          if (step == 0) player.turn();
          if (step == 2) player.ended();
          await t.pump();
        });
      }
      await expectNoLayoutErrors(t, () => session([_two.first]), scaffold: false, act: (t) => _toStep(t, 2));
      await expectNoLayoutErrors(t, () => session(_silent), scaffold: false);
    });
  });
}

