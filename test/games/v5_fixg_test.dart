// V5 fix round (games, the final review): the session shell reads the sound / vibration switches and holds the
// music and the recitation while the round is paused; GameAudio's pause / resume. One group per finding.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/games/bases/stage_kit.dart' show StageReciterSwitch, StageSurface;
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/deferred_hold.dart';
import 'package:flutter_education_app/features/games/core/game_audio.dart';
import 'package:flutter_education_app/features/games/core/game_guard.dart';
import 'package:flutter_education_app/features/engagement/next_lesson_card.dart' show GameNextLessonCard;
import 'package:flutter_education_app/features/games/core/game_items.dart' show GameItem, ItemType;
import 'package:flutter_education_app/features/games/game_play_page.dart' show GamePlayView;
import 'package:flutter_education_app/features/games/games_models.dart' show GameSummary;
import 'package:flutter_education_app/features/games/learner/daily_challenge_card.dart' show GamesDailyCard;
import 'package:flutter_education_app/features/games/learner/games_home_v4.dart' show GamesHomeV4View;
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/templates/car_race/car_race.dart' show CarRaceTemplate;
import 'package:flutter_education_app/features/games/shell/game_shell.dart';
import 'package:flutter_education_app/features/games/templates/robot_coding/robot_coding.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/layout_harness.dart';
import 'v4_audio_test.dart' show FakeSfx, FakeVoice, NoCache;
import 'v4_robot_coding_test.dart' as robot;
import '../ui/games_home_v4_test.dart' as home;

/// A voice that can hold its place (the real one can).
class PausingVoice extends FakeVoice implements PausableVoice {
  int pauses = 0, resumes = 0;
  @override
  Future<void> pause() async => pauses++;
  @override
  Future<void> resume() async => resumes++;
}

const _seg = [
  RecitationSegment(url: 'https://cdn.example/r/1.mp3', startMs: 0, endMs: 3900),
  RecitationSegment(url: 'https://cdn.example/r/1.mp3', startMs: 4000, endMs: 7900),
];

/// A loader of a deferred part that the test completes by hand.
class _Loader extends StatefulWidget {
  const _Loader({required this.session, required this.id, required this.load});
  final GameSession session;
  final String id;
  final Future<void> Function() load;
  @override
  State<_Loader> createState() => _LoaderState();
}

class _LoaderState extends State<_Loader> with DeferredRoundHold<_Loader> {
  @override
  GameSession get holdSession => widget.session;
  @override
  void initState() {
    super.initState();
    loadHeld(widget.id, widget.load);
  }

  @override
  Widget build(BuildContext context) => Text(ready ? 'ready' : (failed ? 'failed' : 'loading'));
}

Future<void> idle() => Future<void>.delayed(const Duration(milliseconds: 10));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);

  final audio = GameAudio.instance;
  late List<FakeVoice> voices;
  late FakeVoice Function() make;

  setUp(() async {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
    SharedPreferences.setMockInitialValues({});
    await audio.reset();
    GameFeedback.instance.reset();
    GameFeedback.instance.haptic = (_) {};
    GameFeedback.instance.playerFactory = FakeSfx.new;
    GameFeedback.instance.mediaBusy = () => false;
    voices = [];
    make = FakeVoice.new;
    audio
      ..voiceFactory = (() {
        final v = make();
        voices.add(v);
        return v;
      })
      ..cache = NoCache()
      ..saveReciter = (_) async {};
  });
  tearDown(() => audio.reset());

  group('fix 6: GameAudio pause / resume', () {
    test('the music stops while paused, starts nothing, and comes back on resume', () async {
      await audio.playMusic(GameMusic.kids);
      expect(voices.length, 2);
      expect(voices.first.plays, hasLength(1));
      await audio.pause();
      expect(audio.paused, isTrue);
      expect(voices.every((v) => v.disposed), isTrue);
      await audio.playMusic(GameMusic.kids);
      expect(voices.length, 2, reason: 'no music while paused');
      await audio.resume();
      expect(audio.paused, isFalse);
      expect(voices.length, 4);
      expect(voices[2].plays, hasLength(1));
    });

    test('a voice that cannot pause plays the held ayah again from its start', () async {
      await audio.playRecitation(_seg);
      await idle();
      audio.voiceFactory = () => null; // the same voice must be reused, not a new one
      final v = voices.single;
      v.pos.add(4100); // past the first ayah's end: the second one plays
      await idle();
      expect(v.plays.last.startMs, 4000);
      final before = v.plays.length;
      await audio.pause();
      expect(v.stops, greaterThan(0));
      expect(audio.recitationActive.value, isTrue, reason: 'held, not ended');
      await idle();
      expect(v.plays.length, before);
      await audio.resume();
      await idle();
      expect(v.plays.length, before + 1);
      expect(v.plays.last.startMs, 4000);
    });

    test('a pausable voice holds its place', () async {
      make = PausingVoice.new;
      await audio.playRecitation(_seg);
      await idle();
      final v = voices.single as PausingVoice;
      await audio.pause();
      expect(v.pauses, 1);
      await audio.resume();
      expect(v.resumes, 1);
      expect(v.plays, hasLength(1), reason: 'went on, not started again');
    });

    test('a recitation asked while paused still plays; endPause forgets the hold', () async {
      await audio.pause();
      await audio.playRecitation(_seg.sublist(0, 1));
      await idle();
      expect(voices.single.plays, hasLength(1));
      await audio.endPause();
      expect(audio.paused, isFalse);
    });
  });

  group('fix 4 + 6: the session shell', () {
    testWidgets('reads the sound and vibration switches, and holds GameAudio while the round is paused', (tester) async {
      SharedPreferences.setMockInitialValues({'games.muted': true});
      final s = GameSession(items: const [])..start();
      addTearDown(s.dispose);
      await tester.pumpWidget(layoutHost(GameSessionShell(session: s, silent: true, child: const SizedBox.expand())));
      await tester.runAsync(idle);
      await tester.pump();
      expect(GameFeedback.instance.muted.value, isTrue);
      expect(GameFeedback.instance.hapticsOn.value, isFalse);

      s.pause(GamePauseReason.background);
      await tester.pump();
      expect(audio.paused, isTrue);
      s.resume(GamePauseReason.background);
      await tester.pump();
      expect(audio.paused, isFalse);

      // a round that ends while held only forgets the hold
      s.pause(GamePauseReason.background);
      await tester.pump();
      s.finish('quit');
      await tester.pump();
      expect(audio.paused, isFalse);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('fix 13: the round waits for the deferred part', () {
    testWidgets('held while it loads: no second counted; it runs once loaded', (tester) async {
      final done = Completer<void>();
      final s = GameSession(items: const [], settings: const GameSettings(timerS: 5));
      await tester.pumpWidget(layoutHost(_Loader(session: s, id: 'test.fix13.a', load: () => done.future)));
      s.start();
      await tester.pump();
      expect(s.pausedBy(GamePauseReason.loading), isTrue);
      await tester.pump(const Duration(seconds: 10));
      expect(s.finished, isFalse, reason: 'a slow download never ends the round by its timer');
      expect(s.remainingS, 5);
      done.complete();
      await tester.pump();
      await tester.pump();
      expect(find.text('ready'), findsOneWidget);
      expect(s.running, isTrue);
      await tester.pumpWidget(const SizedBox());
      s.dispose();
    });

    testWidgets('a failed download is the guard crash view; the round stays held', (tester) async {
      final s = GameSession(items: const [], settings: const GameSettings(timerS: 5));
      addTearDown(s.dispose);
      await tester.pumpWidget(layoutHost(GameGuard(
        session: s,
        name: 'test',
        child: _Loader(session: s, id: 'test.fix13.b', load: () async => throw StateError('offline')),
      )));
      s.start();
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isA<StateError>());
      await tester.pump();
      expect(find.byType(GameCrashView), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      expect(s.finished, isFalse);
      expect(s.paused, isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('without a guard the loader draws its own error', (tester) async {
      final s = GameSession(items: const []);
      addTearDown(s.dispose);
      await tester.pumpWidget(layoutHost(_Loader(session: s, id: 'test.fix13.c', load: () async => throw StateError('offline'))));
      await tester.pump();
      await tester.pump();
      expect(find.text('failed'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      expect(s.pausedBy(GamePauseReason.loading), isFalse, reason: 'a loader that went away holds nothing');
    });
  });

  group('fix 12: Robot Coding stands still while paused', () {
    testWidgets('the run animation and the auto-advance wait for the round', (tester) async {
      robot.phone(tester);
      final s = GameSession(items: [robot.item(0), robot.item(1)], templateKey: 'robot_coding')..start();
      addTearDown(s.dispose);
      await tester.pumpWidget(layoutHost(RobotCodingView(session: s, silent: true, advanceMs: 500), scaffold: false));
      await robot.spin(tester, 600);
      for (final c in ['F', 'F', 'R', 'F', 'F']) {
        await tester.tap(find.byKey(ValueKey('cmd-$c')));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.tap(find.byKey(const ValueKey('run')));
      await tester.pump(const Duration(milliseconds: 300));
      s.pause();
      await robot.spin(tester, 4000);
      expect(s.trace, isEmpty, reason: 'the robot waits while the round is paused');
      s.resume();
      await robot.spin(tester, 4000);
      expect(s.trace, hasLength(1));
      final view = tester.state<RobotCodingViewState>(find.byType(RobotCodingView));
      expect(view.itemIndex, 1, reason: 'the auto-advance ran');

      // the second item: solved, then paused before the advance
      for (final c in ['F', 'F', 'R', 'F', 'F']) {
        await tester.tap(find.byKey(ValueKey('cmd-$c')));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.tap(find.byKey(const ValueKey('run')));
      for (var i = 0; i < 100 && s.trace.length < 2; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(s.trace, hasLength(2));
      s.pause();
      await robot.spin(tester, 2000);
      expect(s.finished, isFalse, reason: 'no advance while paused');
      s.resume();
      await robot.spin(tester, 1000);
      expect(s.finished, isTrue);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('fix 14: the reciter list holds the round', () {
    Future<GameReciterList> reciters() async => const GameReciterList(
          items: [GameReciter(key: 'alafasy', nameAr: 'العفاسي', nameEn: 'Alafasy'), GameReciter(key: 'husary', nameAr: 'الحصري', nameEn: 'Husary')],
          effective: 'alafasy',
        );

    Future<void> pumpSwitch(WidgetTester tester, GameSession s) => tester.pumpWidget(layoutHost(Builder(
          builder: (context) => Center(child: StageReciterSwitch(surface: StageSurface(AgeTheme.of(context), context), loader: reciters, session: s)),
        )));

    testWidgets('paused while the list is open, running again after the pick', (tester) async {
      final s = GameSession(items: const [])..start();
      addTearDown(s.dispose);
      await pumpSwitch(tester, s);
      await tester.tap(find.byIcon(Icons.record_voice_over_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Husary'), findsOneWidget);
      expect(s.pausedBy(GamePauseReason.user), isTrue);
      await tester.tap(find.text('Husary'));
      await tester.pumpAndSettle();
      expect(s.paused, isFalse);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the own pause of the person is kept', (tester) async {
      final s = GameSession(items: const [])..start();
      addTearDown(s.dispose);
      s.pause();
      await pumpSwitch(tester, s);
      await tester.tap(find.byIcon(Icons.record_voice_over_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Husary'));
      await tester.pumpAndSettle();
      expect(s.pausedBy(GamePauseReason.user), isTrue);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('fix 16: the round ends after the frame', () {
    testWidgets('Car Race with nothing to play finishes after its first frame, never inside it', (tester) async {
      final s = GameSession(items: [
        GameItem(n: 0, type: ItemType.selectAll, body: const {
          'options': ['a', 'b'],
          'answers': [0],
        }),
      ])..start();
      addTearDown(s.dispose);
      await tester.pumpWidget(layoutHost(const CarRaceTemplate(silent: true).build(s)));
      expect(tester.takeException(), isNull);
      await tester.pump();
      expect(s.finished, isTrue);
      expect(s.endedBy, 'done');
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('lead 8: the plain-values views build no loading card of their own', () {
    const game = GameSummary(id: 1, key: 'q', engine: 'quiz', titleAr: 'لعبة', titleEn: 'Game');

    testWidgets('the result draws the next-lesson card only from its slot', (tester) async {
      await tester.pumpWidget(layoutHost(const GamePlayView(game: game, finished: (score: 1, max: 2, stars: 2, badges: [], points: 0))));
      await tester.pump();
      expect(find.byType(GameNextLessonCard), findsNothing);
      await tester.pumpWidget(layoutHost(const GamePlayView(
        game: game,
        finished: (score: 1, max: 2, stars: 2, badges: [], points: 0),
        nextLesson: Text('next', key: ValueKey('slot.next')),
      )));
      await tester.pump();
      expect(find.byKey(const ValueKey('slot.next')), findsOneWidget);
    });

    testWidgets('the games home draws the daily card only from its lead slot', (tester) async {
      await tester.pumpWidget(layoutHost(GamesHomeV4View(home: home.homeOf(), levels: home.levelsOf(), subjectId: 1, showCoins: true)));
      await tester.pump();
      expect(find.byType(GamesDailyCard), findsNothing);
      await tester.pumpWidget(layoutHost(GamesHomeV4View(
        home: home.homeOf(),
        levels: home.levelsOf(),
        subjectId: 1,
        showCoins: true,
        lead: const Text('daily', key: ValueKey('slot.daily')),
      )));
      await tester.pump();
      expect(find.byKey(const ValueKey('slot.daily')), findsOneWidget);
    });
  });
}
