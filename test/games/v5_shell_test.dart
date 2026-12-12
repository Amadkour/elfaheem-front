// v5 G1: the shared game module. The session's pause reasons and the app lifecycle; the pause sheet (only Resume
// resumes) and the back guard; the crash guard (a throwing template, a throwing Flame game); a ranked play whose send
// fails after the page closed still reaches the outbox; the vibration switch; the input layer (keyboard, joystick,
// fire button); sacred content read from the items / the config; the calm tile; recitation speed and repeat.
import 'dart:convert';
import 'dart:io';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/offline/sync/local_db.dart';
import 'package:flutter_education_app/core/offline/sync/outbox.dart';
import 'package:flutter_education_app/core/offline/sync/sync_status.dart';
import 'package:flutter_education_app/features/games/content/level_cache.dart';
import 'package:flutter_education_app/features/games/core/flame_host.dart';
import 'package:flutter_education_app/features/games/core/game_audio.dart';
import 'package:flutter_education_app/features/games/core/game_guard.dart';
import 'package:flutter_education_app/features/games/core/game_input.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart';
import 'package:flutter_education_app/features/games/engines/game_engine.dart';
import 'package:flutter_education_app/features/games/game_play_page.dart';
import 'package:flutter_education_app/features/games/games_models.dart';
import 'package:flutter_education_app/features/games/shell/game_shell.dart';
import 'package:flutter_education_app/features/games/shell/game_tile.dart';
import 'package:flutter_education_app/features/games/templates/verse_builder/verse_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../ui/layout_harness.dart';

/// A template whose widget throws while it builds.
class _BoomTemplate extends GameTemplate {
  const _BoomTemplate();
  @override
  String get key => 'v5_boom';
  @override
  Set<MechanicKind> get kinds => const {MechanicKind.choose};
  @override
  Set<ItemType> get accepts => ItemType.values.toSet();
  @override
  bool get sacredAllowed => false;
  @override
  Widget build(GameSession s) => const _Boom();
}

class _Boom extends StatelessWidget {
  const _Boom();
  @override
  Widget build(BuildContext context) => throw StateError('boom');
}

class _BoomFlame extends FlameGame with GuardedFlame {
  int updates = 0;
  @override
  void step(double dt) {
    updates++;
    throw StateError('flame boom');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final defs = (jsonDecode(File('docs/games-v4/grading_vectors_v4.json').readAsStringSync()) as Map)['items'] as Map<String, dynamic>;
  GameItem item(String name, int n) => GameItem.fromJson(Map<String, dynamic>.from(defs[name] as Map), n: n)!;
  List<GameItem> two() => [item('mcq_capital', 0), item('mcq_planet', 1)];

  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);

  setUp(() {
    AppConfig.lang = 'en';
    SharedPreferences.setMockInitialValues({});
    GameFeedback.instance.reset();
  });

  Future<void> frames(WidgetTester tester, [int n = 8]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  void lifecycle(WidgetTester tester, AppLifecycleState state) {
    tester.binding.handleAppLifecycleStateChanged(state);
    addTearDown(() => tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));
  }

  group('session pause', () {
    testWidgets('the background stops the countdown and elapsedMs; coming back continues the same second', (tester) async {
      int now() => tester.binding.clock.now().millisecondsSinceEpoch;
      final s = GameSession(items: two(), settings: const GameSettings(timerS: 60), nowMs: now)..start();
      await tester.pump(const Duration(milliseconds: 1500));
      expect(s.remainingS, 59);
      expect(s.elapsedMs, 1500);

      lifecycle(tester, AppLifecycleState.paused);
      expect(s.paused, isTrue);
      expect(s.pausedBy(GamePauseReason.background), isTrue);
      expect(s.running, isFalse);
      await tester.pump(const Duration(seconds: 90));
      expect(s.remainingS, 59, reason: 'no second is counted in the background');
      expect(s.elapsedMs, 1500);
      expect(s.finished, isFalse);
      expect(s.answer(0, 0), isNull, reason: 'a paused round records nothing');

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(s.running, isTrue);
      await tester.pump(const Duration(milliseconds: 400));
      expect(s.remainingS, 59, reason: 'half of the second was spent before the pause');
      await tester.pump(const Duration(milliseconds: 200));
      expect(s.remainingS, 58);
      expect(s.elapsedMs, 2100);
      s.dispose();
    });

    test('a pause has reasons: the round runs only when all are lifted', () {
      var t = 0;
      final s = GameSession(items: two(), nowMs: () => t)..start();
      t = 1000;
      s.pause();
      s.pause(GamePauseReason.background);
      t = 5000;
      s.resume(GamePauseReason.background);
      expect(s.paused, isTrue, reason: 'the person paused it too');
      t = 9000;
      s.resume();
      expect(s.paused, isFalse);
      t = 9500;
      expect(s.elapsedMs, 1500);
      s.dispose();
      s.pause(); // after dispose: nothing, no throw
      s.resume();
    });

    test('a draw is sacred when any item is Quran or Hadith (G0-5)', () {
      final raw = Map<String, dynamic>.from(defs['mcq_capital'] as Map);
      Map<String, dynamic> draw(Map<String, dynamic> it) => {
            'template': 'challenge_quiz',
            'sacred': false,
            'settings': {'penalty': 'lives', 'lives': 3},
            'items': [it],
          };
      final plain = GameSession.fromDraw(draw(raw))!;
      expect(plain.sacred, isFalse);
      expect(plain.settings.penalty, 'lives');
      for (final it in [
        {...raw, 'sacred': true},
        {...raw, 'source': {'kind': 'hadith'}},
        {...raw, 'source': {'kind': 'quran'}},
      ]) {
        final s = GameSession.fromDraw(draw(it))!;
        expect(s.sacred, isTrue);
        expect(s.calm, isTrue);
        expect(s.settings.penalty, 'soft');
        expect(s.settings.timeBonus, isFalse);
      }
    });
  });

  group('pause sheet and back guard', () {
    testWidgets('quitting from the pause sheet never resumes; the paused time is not played time', (tester) async {
      int now() => tester.binding.clock.now().millisecondsSinceEpoch;
      final s = GameSession(items: two(), settings: const GameSettings(timerS: 60), nowMs: now)..start();
      addTearDown(s.dispose);
      var resumes = 0;
      var wasPaused = false;
      s.addListener(() {
        if (wasPaused && !s.paused && !s.finished) resumes++;
        wasPaused = s.paused;
      });
      await tester.pumpWidget(layoutHost(GameSessionShell(session: s, silent: true, child: const SizedBox.expand())));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.tap(find.byKey(const ValueKey('games.shell.pause')));
      await frames(tester);
      expect(s.pausedBy(GamePauseReason.user), isTrue);
      // the sheet's header and the design's pause mark both say it
      expect(find.text('Paused'), findsNWidgets(2));
      expect(find.byKey(const ValueKey('games.pause.sound')), findsOneWidget);
      expect(find.byKey(const ValueKey('games.pause.haptics')), findsOneWidget);
      expect(find.byKey(const ValueKey('games.pause.restart')), findsNothing, reason: 'no restart without onRestart');
      await tester.pump(const Duration(seconds: 20));
      await tester.tap(find.byKey(const ValueKey('games.pause.quit')));
      await frames(tester);
      expect(s.finished, isTrue);
      expect(s.endedBy, 'quit');
      expect(resumes, 0);
      expect(s.trace.last['ms'], lessThan(1500), reason: 'the 20 s behind the sheet are not in the trace');
    });

    testWidgets('Esc opens the sheet, Resume continues, Start again calls onRestart, the switches work', (tester) async {
      final s = GameSession(items: two())..start();
      addTearDown(s.dispose);
      var restarts = 0;
      s.onRestart = () => restarts++;
      await tester.pumpWidget(layoutHost(GameSessionShell(session: s, silent: true, child: const SizedBox.expand())));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await frames(tester);
      expect(s.paused, isTrue);
      await tester.tap(find.byKey(const ValueKey('games.pause.sound')));
      await tester.tap(find.byKey(const ValueKey('games.pause.haptics')));
      await tester.pump();
      expect(GameFeedback.instance.muted.value, isTrue);
      expect(GameFeedback.instance.hapticsOn.value, isFalse);
      await tester.tap(find.byKey(const ValueKey('games.pause.resume')));
      await frames(tester);
      expect(s.paused, isFalse);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
      await frames(tester);
      expect(s.paused, isTrue);
      await tester.tap(find.byKey(const ValueKey('games.pause.restart')));
      await frames(tester);
      expect(restarts, 1);
      expect(s.finished, isFalse);
    });

    testWidgets('the app leaving the front opens the pause sheet; the person resumes by hand', (tester) async {
      final s = GameSession(items: two())..start();
      addTearDown(s.dispose);
      await tester.pumpWidget(layoutHost(GameSessionShell(session: s, silent: true, child: const SizedBox.expand())));
      lifecycle(tester, AppLifecycleState.hidden);
      await frames(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await frames(tester);
      expect(s.paused, isTrue, reason: 'back in front, still paused');
      expect(find.byKey(const ValueKey('games.pause.resume')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('games.pause.resume')));
      await frames(tester);
      expect(s.running, isTrue);
    });

    testWidgets('the back button asks before it leaves a round', (tester) async {
      final s = GameSession(items: two())..start();
      addTearDown(s.dispose);
      await tester.pumpWidget(layoutHost(Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => Scaffold(body: GameSessionShell(session: s, silent: true, child: const SizedBox.expand())))),
          child: const Text('open'),
        ),
      )));
      await tester.tap(find.text('open'));
      await frames(tester);
      expect(find.byType(GameSessionShell), findsOneWidget);

      await tester.binding.handlePopRoute();
      await frames(tester);
      expect(find.byType(GameSessionShell), findsOneWidget, reason: 'not left yet');
      expect(find.text(translate('v5_game_leave_q')), findsOneWidget);
      expect(s.paused, isTrue);
      // "no": the dialog closes and the round goes on
      await tester.binding.handlePopRoute();
      await frames(tester);
      expect(find.text(translate('v5_game_leave_q')), findsNothing);
      expect(s.paused, isFalse);

      await tester.binding.handlePopRoute();
      await frames(tester);
      await tester.tap(find.byKey(const ValueKey('app.confirm.ok')));
      await frames(tester, 20);
      expect(find.byType(GameSessionShell), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('a finished round is left without a question', (tester) async {
      final s = GameSession(items: two())..start();
      addTearDown(s.dispose);
      await tester.pumpWidget(layoutHost(GameSessionShell(session: s, silent: true, child: const SizedBox.expand())));
      s.finish();
      await tester.pump();
      expect(tester.widget<PopScope<Object?>>(find.byWidgetPredicate((w) => w is PopScope).first).canPop, isTrue);
    });
  });

  group('crash guard', () {
    tearDown(() {
      kGameTemplates.remove('v5_boom');
      kGameEngines.remove('v5_boom');
    });

    testWidgets('a template that throws shows the guard; the page survives; Try again restarts', (tester) async {
      registerGameTemplate(const _BoomTemplate());
      final s = GameSession(items: two(), templateKey: 'v5_boom')..start();
      addTearDown(s.dispose);
      var restarts = 0, left = 0;
      const game = GameSummary(id: 9, key: 'boom', engine: 'v5_boom', titleAr: 'لعبة', titleEn: 'Game');
      await tester.pumpWidget(layoutHost(Column(children: [
        const Text('the page'),
        Expanded(child: GamePlayView(game: game, v4Session: s, onRestart: () => restarts++, onDone: () => left++)),
      ])));
      expect(tester.takeException(), isStateError);
      await frames(tester, 3);
      expect(find.byKey(const ValueKey('games.guard')), findsOneWidget);
      expect(find.text('Something went wrong'), findsOneWidget);
      expect(find.text('the page'), findsOneWidget);
      expect(find.byType(_Boom), findsNothing);
      expect(s.pausedBy(GamePauseReason.guard), isTrue, reason: 'the timer cannot end the round behind the message');

      await tester.tap(find.byKey(const ValueKey('games.guard.leave')));
      expect(left, 1);
      await tester.tap(find.byKey(const ValueKey('games.guard.retry')));
      expect(restarts, 1);
      await tester.pump();
      // the page did not swap the round here, so the same template throws again and the guard catches it again
      expect(tester.takeException(), isStateError);
      await frames(tester, 3);
      expect(find.byKey(const ValueKey('games.guard')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a Flame game that throws is frozen and handed to the guard', (tester) async {
      final game = _BoomFlame();
      await tester.pumpWidget(layoutHost(GameGuard(child: FlameHost(game: game, semanticLabel: 'game'))));
      await frames(tester, 4);
      expect(tester.takeException(), isStateError);
      expect(game.crashed, isTrue);
      expect(game.updates, 1, reason: 'it stops at the first throw instead of throwing every frame');
      expect(find.byKey(const ValueKey('games.guard')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('outside a guard the app keeps its own error widget', (tester) async {
      final before = ErrorWidget.builder;
      await tester.pumpWidget(layoutHost(const GameGuard(child: SizedBox())));
      expect(identical(ErrorWidget.builder, before), isFalse);
      await tester.pumpWidget(const SizedBox());
      expect(identical(ErrorWidget.builder, before), isTrue, reason: 'put back when the last guard goes');
    });

    testWidgets('the crash view fits every size', (tester) async {
      await expectNoLayoutErrors(tester, () => GameCrashView(onRetry: () {}, onLeave: () {}));
    });
  });

  group('ranked play', () {
    FakeApi? fake;
    setUp(mockRequestPlugins);
    tearDown(() => fake?.uninstall());

    testWidgets('a send that fails after the page closed still lands in the outbox (finding 4)', (tester) async {
      final play = jsonDecode(File('docs/games-v4/fixtures/learner_play.json').readAsStringSync()) as Map<String, dynamic>;
      final draw = Map<String, dynamic>.from((play['POST /games/31/draw'] as Map)['response'] as Map);
      final db = MemoryLocalDb();
      final before = Outbox.instance;
      Outbox.instance = Outbox(open: () async => db, userId: () async => 3, available: () => true, status: SyncStatus());
      addTearDown(() => Outbox.instance = before);
      fake = FakeApi({
        'POST /api/v1/games/31/draw': (_) => draw,
        'POST /api/v1/games/31/plays': (_) =>
            throw const ApiException(statusCode: 0, message: 'offline', type: ApiErrorType.network),
      }, latency: const Duration(milliseconds: 200))
        ..install();
      const game = GameSummary(id: 31, key: 'vb', engine: 'verse_builder', titleAr: 'لعبة', titleEn: 'Game');
      final cache = LevelCache(store: MemoryLevelStore(), enabled: false, now: () => DateTime.utc(2026, 12, 1), onWifi: () async => false);
      await tester.pumpWidget(layoutHost(GamePlayPage(game: game, userId: 3, cache: cache), scaffold: false));
      await frames(tester, 10);
      final vb = find.byType(VerseBuilderGame);
      expect(vb, findsOneWidget);
      tester.widget<VerseBuilderGame>(vb).session.finish();
      await tester.pump(const Duration(milliseconds: 20));
      expect(await db.outboxRows(userId: 3), isEmpty, reason: 'the ranked send is on its way');
      // the page closes while the send is in flight
      await tester.pumpWidget(const SizedBox());
      await frames(tester, 12);
      expect(fake!.calls.where((c) => c.key.startsWith('POST /api/v1/games/31/plays')), hasLength(1));
      final rows = await db.outboxRows(userId: 3);
      expect(rows, hasLength(1));
      expect(rows.single.kind, SyncKinds.gamePlay);
      expect((jsonDecode(rows.single.payload) as Map)['game_id'], 31);
    });
  });

  group('vibration switch', () {
    test('off: nothing vibrates, sounds still play; on again: it does', () async {
      final f = GameFeedback.instance;
      final buzz = <GameHaptic>[];
      f.vibrator = buzz.add;
      f.vibrate(GameHaptic.medium);
      f.play(GameSound.correct, silent: true);
      expect(buzz, [GameHaptic.medium, GameHaptic.select]);

      buzz.clear();
      await f.setHaptics(false);
      f.vibrate(GameHaptic.heavy);
      f.play(GameSound.correct, silent: true);
      f.answer(false, silent: true);
      expect(buzz, isEmpty);
      expect((await SharedPreferences.getInstance()).getBool('games.haptics'), isFalse);

      await f.setHaptics(true);
      f.vibrate(GameHaptic.light);
      expect(buzz, [GameHaptic.light]);
    });

    test('a muted device still vibrates; a calm round never gets the wrong buzz', () async {
      final f = GameFeedback.instance;
      final buzz = <GameHaptic>[];
      f.vibrator = buzz.add;
      await f.setMuted(true);
      f.play(GameSound.correct);
      expect(buzz, [GameHaptic.select]);
      buzz.clear();
      f.answer(false, sacred: true);
      f.vibrate(GameHaptic.heavy, calm: true);
      expect(buzz, isEmpty);
      f.vibrate(GameHaptic.medium, calm: true);
      expect(buzz, [GameHaptic.medium]);
    });

    test('a device muted before the switch existed starts with vibration off', () async {
      SharedPreferences.setMockInitialValues({'games.muted': true});
      final f = GameFeedback.instance..reset();
      await f.load();
      expect(f.muted.value, isTrue);
      expect(f.hapticsOn.value, isFalse);
    });
  });

  group('input', () {
    testWidgets('arrows, WASD and Space become input; a paused round takes none', (tester) async {
      final input = GameInput();
      addTearDown(input.dispose);
      final s = GameSession(items: two())..start();
      addTearDown(s.dispose);
      final events = <String>[];
      input.addEventListener((e) => events.add('${e.action.name}:${e.down ? 'down' : 'up'}:${e.source.name}'));
      await tester.pumpWidget(layoutHost(GameInputSurface(input: input, session: s, child: const SizedBox.expand())));
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
      expect(input.axis, const Offset(-1, 0));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
      expect(input.axis.dx, closeTo(-0.7071, 1e-3));
      expect(input.axis.dy, closeTo(-0.7071, 1e-3));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
      expect(input.axis, Offset.zero);
      expect(events, ['left:down:keyboard', 'up:down:keyboard', 'left:up:keyboard', 'up:up:keyboard']);
      expect(input.take(GameAction.left), 1);
      expect(input.take(GameAction.left), 0);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD, physicalKey: PhysicalKeyboardKey.keyD);
      expect(input.axis, const Offset(1, 0));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyD, physicalKey: PhysicalKeyboardKey.keyD);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      expect(input.firing, isTrue);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      expect(input.firing, isFalse);
      expect(input.takeFire(), isTrue);
      expect(input.takeFire(), isFalse);

      events.clear();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(events, ['confirm:down:keyboard', 'confirm:up:keyboard']);

      s.pause();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
      expect(input.axis, Offset.zero);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
      s.resume();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
      expect(input.axis, const Offset(1, 0));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
    });

    testWidgets('a click fires where it lands and a drag is continuous', (tester) async {
      final input = GameInput();
      addTearDown(input.dispose);
      await tester.pumpWidget(layoutHost(GameInputSurface(input: input, child: const SizedBox.expand())));
      final g = await tester.startGesture(const Offset(100, 200));
      expect(input.firing, isTrue);
      expect(input.pointer, const Offset(100, 200));
      await g.moveBy(const Offset(30, 0));
      await g.moveBy(const Offset(12, -4));
      expect(input.takeDrag(), const Offset(42, -4));
      expect(input.takeDrag(), Offset.zero);
      expect(input.pointerUnit!.dx, closeTo(142 / 800, 1e-6));
      await g.up();
      expect(input.firing, isFalse);
      expect(input.pointer, isNull, reason: 'a lifted finger is nowhere');
    });

    testWidgets('the joystick steers, the fire button holds fire, both vibrate through the switch', (tester) async {
      final input = GameInput();
      addTearDown(input.dispose);
      final buzz = <GameHaptic>[];
      GameFeedback.instance.vibrator = buzz.add;
      await tester.pumpWidget(layoutHost(GameControls(input: input, touch: true, child: const SizedBox.expand())));
      final stick = find.byKey(const ValueKey('games.input.stick'));
      final fire = find.byKey(const ValueKey('games.input.fire'));
      expect(tester.getSize(stick).shortestSide, greaterThanOrEqualTo(48));
      expect(tester.getSize(fire).shortestSide, greaterThanOrEqualTo(48));
      // LTR: the stick at the left, fire at the right
      expect(tester.getCenter(stick).dx, lessThan(tester.getCenter(fire).dx));

      final a = await tester.startGesture(tester.getCenter(stick));
      await a.moveBy(const Offset(200, 0));
      expect(input.axis, const Offset(1, 0));
      final b = await tester.startGesture(tester.getCenter(fire), pointer: 9);
      await tester.pump();
      expect(input.firing, isTrue, reason: 'two thumbs at once');
      expect(input.axis, const Offset(1, 0));
      await b.up();
      await a.up();
      await tester.pump(const Duration(milliseconds: 300));
      expect(input.firing, isFalse);
      expect(input.axis, Offset.zero);
      expect(input.takeFire(), isTrue);
      expect(buzz, [GameHaptic.select, GameHaptic.light]);
      expect(tester.getSemantics(fire), matchesSemantics(label: 'Fire', isButton: true, hasTapAction: true));
    });

    testWidgets('in Arabic the stick and the fire button swap sides', (tester) async {
      AppConfig.lang = 'ar';
      final input = GameInput();
      addTearDown(input.dispose);
      await tester.pumpWidget(layoutHost(GameControls(input: input, touch: true, child: const SizedBox.expand())));
      expect(tester.getCenter(find.byKey(const ValueKey('games.input.stick'))).dx,
          greaterThan(tester.getCenter(find.byKey(const ValueKey('games.input.fire'))).dx));
    });

    testWidgets('joystick, fire button and the pause sheet fit every size', (tester) async {
      final input = GameInput();
      addTearDown(input.dispose);
      await expectNoLayoutErrors(tester, () => GameControls(input: input, touch: true, child: const SizedBox.expand()));
      await expectNoLayoutErrors(
          tester, () => const Row(mainAxisSize: MainAxisSize.min, children: [VirtualJoystick(), FireButton()]));
      await expectNoLayoutErrors(tester, () => const GamePauseSheet(canRestart: true, showHaptics: true));
    });
  });

  group('sacred content in a classic game', () {
    test('gameConfigSacred: a flag or a Quran / Hadith source anywhere in the config (G0-6)', () {
      expect(gameConfigSacred(const {'questions': []}), isFalse);
      expect(gameConfigSacred(const {'sacred': true}), isTrue);
      expect(
          gameConfigSacred(const {
            'questions': [
              {'q': 'x', 'source_kind': 'hadith'},
            ],
          }),
          isTrue);
      expect(GameShellController(category: 'fiqh', sacredContent: true).sacred, isTrue);
      expect(GameShellController(category: 'hadith').sacred, isTrue);
      expect(GameShellController(category: 'general').sacred, isFalse);
    });

    testWidgets('a calm wrong tile is amber with "try again", never red (G0-13)', (tester) async {
      late Color calmEdge, loudEdge, danger;
      await tester.pumpWidget(layoutHost(GameShellScope(
        controller: GameShellController(category: 'quran', silent: true),
        child: Builder(builder: (context) {
          danger = context.colors.danger;
          calmEdge = gameTileStyle(context, GameTileState.wrong, calm: true).edge;
          loudEdge = gameTileStyle(context, GameTileState.wrong).edge;
          return const GameTile(label: 'word', state: GameTileState.wrong);
        }),
      )));
      expect(loudEdge, danger);
      expect(calmEdge, isNot(danger));
      expect(find.byIcon(Icons.cancel_rounded), findsNothing);
      expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
      expect(find.bySemanticsLabel('word, try again'), findsOneWidget);
    });
  });

  group('recitation speed and repeat (the API)', () {
    tearDown(() => GameAudio.instance.reset());

    test('the speed snaps to 0.75 / 1 / 1.25 and the repeat is clamped', () async {
      final a = GameAudio.instance;
      expect(a.recitationSpeed.value, 1.0);
      await a.setRecitationSpeed(0.8);
      expect(a.recitationSpeed.value, 0.75);
      await a.setRecitationSpeed(3);
      expect(a.recitationSpeed.value, 1.25);
      expect(GameAudio.snapSpeed(1.05), 1.0);
      a.setRecitationRepeat(0);
      expect(a.recitationRepeat.value, 1);
      a.setRecitationRepeat(99);
      expect(a.recitationRepeat.value, GameAudio.maxRepeat);
    });
  });
}
