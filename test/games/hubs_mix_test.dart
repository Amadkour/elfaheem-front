// Hubs U2: the play page with a ladder, the hubs on the Games home, the level sheet, the mix page (rounds, step, summary,
// failures) and their layout.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/game_play_page.dart';
import 'package:flutter_education_app/features/games/games_models.dart';
import 'package:flutter_education_app/features/games/learner/game_hubs.dart';
import 'package:flutter_education_app/features/games/learner/games_home_v4.dart';
import 'package:flutter_education_app/features/games/learner/hub_mix_page.dart';
import 'package:flutter_education_app/features/games/shell/game_result.dart';
import 'package:flutter_education_app/features/games/shell/game_sounds.dart';
import 'package:flutter_education_app/features/hubs/games_hub.dart';
import 'package:flutter_education_app/features/hubs/hubs_json.dart' show HubText;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../support/hubs_u2_demo.dart';
import '../ui/layout_harness.dart';

Finder k(String key) => find.byKey(ValueKey(key));

Future<void> spin(WidgetTester tester, [int n = 10]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Future<void> tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await spin(tester);
}

/// The round on screen.
GameSession live(WidgetTester tester) => tester.widget<GamePlayView>(find.byType(GamePlayView)).v4Session!;

/// Answers every question that is left ([wrong] of them wrongly) and ends the round.
Future<void> playOut(WidgetTester tester, {int wrong = 0}) async {
  final s = live(tester);
  var i = s.deck.current < 0 ? s.next(-1) : s.deck.current;
  while (i >= 0) {
    s.answer(i, wrong-- > 0 ? 1 : 0);
    i = s.next(i);
  }
  s.finish('done');
  await spin(tester);
}

void main() {
  late FakeApi api;
  final plays = <(String, Map<String, dynamic>)>[];
  late Object Function(int n) mix;
  late Object Function(Map<String, dynamic> body, int n) answer;
  var mixes = 0, hubCalls = 0;
  late Map<String, dynamic> hubs;

  Map<String, dynamic> three() => mixJson([
        drawJson('challenge_quiz', game: 2, from: 100, ladder: true, round: 1),
        drawJson('map_adventure', game: 3, from: 200, round: 2),
        drawJson('challenge_quiz', game: 4, from: 300, round: 3),
      ]);

  setUpAll(loadU2Strings);
  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.setDisableList(const []);
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    GameFeedback.instance.reset();
    requestedGameHub.value = null;
    plays.clear();
    mixes = hubCalls = 0;
    hubs = hubsJson();
    mix = (_) => three();
    answer = (b, n) => playJson(score: b['score'] as int, max: b['max_score'] as int, up: n == 1);
    api = FakeApi({
      'POST /api/v1/games/hubs/*': (_) => mix(mixes++),
      'GET /api/v1/games/hubs': (_) {
        hubCalls++;
        return hubs;
      },
      for (final g in [2, 3, 4])
        'POST /api/v1/games/$g/plays': (o) {
          final b = bodyOf(o);
          plays.add(('$g', b));
          return answer(b, plays.length - 1);
        },
      'POST /api/v1/games/2/draw': (_) => drawJson('challenge_quiz', ladder: true, count: 8),
      'PUT /api/v1/me/quran/hub': (_) => {'enabled': true},
    }, latency: Duration.zero)
      ..install();
  });
  tearDown(() => api.uninstall());

  Future<void> open(WidgetTester tester, Widget page, {Size size = const Size(390, 844)}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    // a page under it, so Back has somewhere to go
    await tester.pumpWidget(layoutHost(
        Builder(
            builder: (context) => Center(
                child: TextButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page)), child: const Text('go')))),
        scale: 1));
    await tester.tap(find.text('go'));
    await spin(tester, 12);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  }

  const page = HubMixPage(hub: 'culture', title: 'General knowledge', level: 'medium');

  group('the play page', () {
    const g = GameSummary(id: 2, key: 'q', engine: 'challenge_quiz', titleAr: 'لعبة', titleEn: 'Game');

    testWidgets('asks for the ladder, sends what was served, shows the level that went up', (tester) async {
      Map<String, dynamic>? asked;
      api.routes['POST /api/v1/games/2/draw'] = (o) {
        asked = bodyOf(o);
        return drawJson('challenge_quiz', ladder: true, count: 8);
      };
      answer = (b, _) => playJson(score: 7, max: 8, up: true);
      await open(tester, const GamePlayPage(game: g, userId: 1));
      expect(asked!['ladder'], isTrue);
      await playOut(tester);
      await spin(tester, 20);
      expect(plays.single.$2['picked'], [0, 1, 2, 8, 9, 10, 11, 3]);
      expect(k('games.finish.levelUp'), findsOneWidget);
      expect(find.textContaining('Hard'), findsOneWidget);
      expect(find.textContaining('7 of 8'), findsOneWidget, reason: 'the server\'s numbers');
      await close(tester);
    });

    testWidgets('a question the server left out is not listed as missed', (tester) async {
      answer = (b, _) => playJson(score: 7, max: 7, excluded: [100]);
      await open(tester, const GamePlayPage(game: g, userId: 1));
      await playOut(tester, wrong: 1);
      await spin(tester, 20);
      expect(find.byType(GameMissedCard), findsNothing);
      await close(tester);
    });

    testWidgets('adaptive off: no ladder is asked for', (tester) async {
      AppConfig.setDisableList(const ['games.adaptive']);
      Map<String, dynamic>? asked;
      api.routes['POST /api/v1/games/2/draw'] = (o) {
        asked = o.data == null ? {} : bodyOf(o);
        return drawJson('challenge_quiz');
      };
      await open(tester, const GamePlayPage(game: g, userId: 1));
      expect(asked!.containsKey('ladder'), isFalse);
      await close(tester);
    });

    testWidgets('a student hides the question from the pause sheet: the report first, then the next question', (tester) async {
      final student = await asStudent();
      api.routes['POST /api/v1/me/question-reports'] = (o) => {'source': 'game_item', 'ref': bodyOf(o)['ref'], 'refs': [bodyOf(o)['ref']], 'hidden': true};
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(student(layoutHost(const GamePlayPage(game: g, userId: 1), scaffold: false, scale: 1)));
      await spin(tester, 15);
      final s = live(tester);
      final first = s.items[s.deck.current].id;
      await tap(tester, k('games.shell.pause'));
      await tap(tester, k('games.pause.hide'));
      expect(s.paused, isTrue);
      await tap(tester, k('hide_question_typo'));
      await tap(tester, k('hide_question_send'));
      // the offline pools are files
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await spin(tester);
      await tap(tester, k('hide_question_close'));
      await spin(tester, 12);
      expect(s.paused, isFalse);
      expect(s.items[s.deck.current].id, isNot(first));
      expect(s.deck.leftOut, [first]);
      await playOut(tester);
      expect(api.calls.map((c) => c.path).where((p) => p.endsWith('question-reports') || p.endsWith('plays')).toList(),
          ['/api/v1/me/question-reports', '/api/v1/games/2/plays']);
      final b = plays.single.$2;
      expect((b['picked'] as List).first, 0);
      expect([for (final e in (b['trace'] as List).cast<Map>()) e['i']], isNot(contains(0)));
      await close(tester);
    });
  });

  group('the mix', () {
    testWidgets('rounds, the step, one summary; each play goes to its own game; the home reloads once', (tester) async {
      final before = GamesBus.revision.value;
      await open(tester, page);
      expect(find.textContaining('round 1 of 3'), findsOneWidget);
      await playOut(tester, wrong: 1);
      expect(k('games.mix.step'), findsOneWidget);
      await tap(tester, k('games.mix.next'));
      expect(find.textContaining('round 2 of 3'), findsOneWidget);
      await playOut(tester);
      await tap(tester, k('games.mix.next'));
      await playOut(tester, wrong: 2);
      expect(k('games.mix.summary'), findsOneWidget);
      expect([for (final p in plays) p.$1], ['2', '3', '4']);
      expect([for (final p in plays) p.$2['draw_id']], ['d2', 'd3', 'd4']);
      expect(plays.first.$2['picked'], isNotNull);
      expect(find.textContaining('13 of 16'), findsOneWidget);
      expect(k('games.finish.levelUp'), findsNothing, reason: 'up in the second round, back in the last');
      final missed = tester.widget<GameMissedCard>(find.byType(GameMissedCard));
      expect([for (final m in missed.items) m.ref!.ref], ['100', '300', '301']);
      expect(GamesBus.revision.value, before);
      await tap(tester, k('learn.result.done'));
      expect(find.text('go'), findsOneWidget);
      expect(GamesBus.revision.value, before + 1);
      await close(tester);
    });

    testWidgets('a round that cannot be read is passed over, skip and stop keep the finished ones', (tester) async {
      mix = (_) => mixJson([
            drawJson('challenge_quiz', game: 2),
            {...drawJson('hologram', game: 3)},
            {...drawJson('challenge_quiz', game: 3), 'items': [{'n': 0, 'type': 'hologram'}]},
            drawJson('map_adventure', game: 4, from: 300),
            drawJson('challenge_quiz', game: 4, from: 400),
          ]);
      await open(tester, page);
      await playOut(tester);
      await tap(tester, k('games.mix.next'));
      expect(find.textContaining('round 4 of 5'), findsOneWidget);
      await playOut(tester);
      await tap(tester, k('games.mix.skip'));
      expect(k('games.mix.summary'), findsOneWidget);
      final rows = tester.widget<HubMixRounds>(find.byType(HubMixRounds)).rows;
      expect([for (final r in rows) r.state], [HubRoundState.done, HubRoundState.failed, HubRoundState.failed, HubRoundState.done, HubRoundState.skipped]);
      await close(tester);
    });

    testWidgets('Back: the round asks and is dropped, the step opens the summary, the summary leaves', (tester) async {
      await open(tester, page);
      await playOut(tester);
      await tap(tester, k('games.mix.next'));
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      await nav.maybePop();
      await spin(tester);
      await tap(tester, find.text('v5_game_leave'.tr));
      expect(k('games.mix.step'), findsOneWidget);
      expect(plays, hasLength(1));
      await nav.maybePop();
      await spin(tester);
      expect(k('games.mix.summary'), findsOneWidget);
      await nav.maybePop();
      await spin(tester);
      expect(find.text('go'), findsOneWidget);
      await close(tester);
    });

    testWidgets('a play that was lost waits on the summary; Retry sends the same one', (tester) async {
      mix = (_) => mixJson([drawJson('challenge_quiz', game: 2)]);
      var down = true;
      answer = (b, n) => down ? const FakeResponse(500, {'detail': 'x'}) : playJson(score: 6, max: 6);
      await open(tester, page);
      await playOut(tester);
      // the outbox is a file
      for (var i = 0; i < 40 && k('learn.result.retry').evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await spin(tester, 5);
      }
      expect(k('games.mix.summary'), findsOneWidget);
      expect(k('learn.result.replay'), findsNothing, reason: 'a new mix would drop the play');
      down = false;
      await tap(tester, k('learn.result.retry'));
      await spin(tester, 20);
      expect({for (final p in plays) p.$2['client_id']}, hasLength(1));
      expect(k('learn.result.replay'), findsOneWidget);
      await close(tester);
    });

    testWidgets('"Play more" that fails keeps the summary', (tester) async {
      mix = (n) => n == 0 ? mixJson([drawJson('challenge_quiz', game: 2)]) : const FakeResponse(429, {'detail': {'code': 'too_many_attempts'}});
      await open(tester, page);
      await playOut(tester);
      await spin(tester);
      await tap(tester, k('learn.result.replay'));
      expect(mixes, greaterThan(1));
      expect(k('games.mix.summary'), findsOneWidget);
      await close(tester);
    });

    testWidgets('an error offers Retry; no questions offers another level; switched off says so', (tester) async {
      mix = (n) => n == 0 ? const FakeResponse(422, {'detail': {'code': 'level_unknown'}}) : three();
      await open(tester, page);
      await tap(tester, find.text('Retry'));
      expect(find.byType(GamePlayView), findsOneWidget);
      await close(tester);
      mix = (_) => const FakeResponse(409, {'detail': {'code': 'no_items'}});
      await open(tester, page);
      expect(k('games.mix.empty'), findsOneWidget);
      await close(tester);
      AppConfig.setDisableList(const ['games.hub_mix']);
      final n = mixes;
      await open(tester, page);
      expect(k('games.mix.off'), findsOneWidget);
      expect(mixes, n);
      await close(tester);
    });
  });

  group('the home', () {
    final subjects = [
      {'id': 1, 'key': 'math', 'name_ar': 'الرياضيات', 'name_en': 'Math', 'icon': 'calculate', 'levels': 0, 'done': 0, 'stars': 0},
    ];
    GamesHomeV4 home({VoidCallback? onQuick}) {
      api.routes['GET /api/v1/games/v4/home'] = (_) => {'profile': {'age_band': '10-13', 'needs_age': false, 'coins': 3, 'equipped': {}, 'sky': []}, 'subjects': subjects, 'templates': [], 'flags': {}};
      api.routes['GET /api/v1/games'] = (_) => {'items': []};
      return GamesHomeV4(onQuick: onQuick);
    }

    Future<void> show(WidgetTester tester, Widget w) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 2400);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(layoutHost(w, scale: 1));
      await spin(tester);
    }

    testWidgets('the hubs with my level; a tap picks a level and starts the mix on it', (tester) async {
      await show(tester, home());
      expect(hubCalls, 1);
      expect(find.text('Your level: Medium'), findsOneWidget);
      expect(find.textContaining('You met 54 of 250'), findsOneWidget);
      await tap(tester, k('games.hub.culture'));
      await tap(tester, k('games.hub.level.expert')); // nothing there: stays on the suggested one
      await tap(tester, k('games.hub.level.hard'));
      Map<String, dynamic>? sent;
      api.routes['POST /api/v1/games/hubs/culture/mix'] = (o) {
        sent = bodyOf(o);
        return three();
      };
      await tap(tester, k('games.hub.start'));
      await spin(tester, 12);
      expect(find.byType(HubMixPage), findsOneWidget);
      expect(sent!['level'], 'hard');
      await close(tester);
    });

    testWidgets('the Quran hub asks for its switch first', (tester) async {
      await show(tester, home());
      hubs = hubsJson(quranOn: true);
      await tap(tester, k('games.hub.quran'));
      expect(k('games.hub.start'), findsNothing);
      await tap(tester, find.text('hub_q_off_switch'.tr));
      expect(api.calls.where((c) => c.key == 'PUT /api/v1/me/quran/hub'), hasLength(1));
      expect(k('games.hub.start'), findsOneWidget);
      await close(tester);
    });

    testWidgets('a link opens its hub once, then it is cleared', (tester) async {
      requestedGameHub.value = 'nahw';
      await show(tester, home());
      expect(requestedGameHub.value, isNull);
      expect(k('games.hub.start'), findsOneWidget);
      await close(tester);
    });

    testWidgets('no subjects: the empty card starts a mix, or the quick games when there is none', (tester) async {
      await show(tester, home());
      await tap(tester, find.text('hub_mix_empty_go'.tr));
      expect(k('games.hub.start'), findsOneWidget);
      await close(tester);
      AppConfig.setDisableList(const ['games.hub_mix']);
      var quick = 0;
      final n = hubCalls;
      await show(tester, home(onQuick: () => quick++));
      expect(hubCalls, n);
      expect(k('games.hubs'), findsNothing);
      await tap(tester, find.text('hub_mix_empty_quick'.tr));
      expect(quick, 1);
      await close(tester);
    });

    testWidgets('a failed call is one card with Retry; a refusal draws nothing', (tester) async {
      var fail = 503;
      api.routes['GET /api/v1/games/hubs'] = (_) => fail == 0 ? hubs : FakeResponse(fail, const {'detail': {'code': 'x'}});
      await show(tester, home());
      await spin(tester, 60);
      expect(k('games.hubs.error'), findsOneWidget);
      fail = 0;
      await tap(tester, find.descendant(of: k('games.hubs.error'), matching: find.text('Retry')));
      expect(k('games.hubs'), findsOneWidget);
      await close(tester);
      fail = 403;
      await show(tester, home());
      expect(k('games.hubs'), findsNothing);
      expect(k('games.hubs.error'), findsNothing);
      await close(tester);
    });
  });

  test('the level a hub starts from', () {
    final h = GameHubs.fromJson(hubsJson()), keys = hubLevelKeys(h);
    expect(h.hub('culture')!.startLevel(keys), 'medium');
    expect(GameHubs.fromJson(hubsJson(empty: true)).hub('nahw')!.startLevel(keys), isNull);
    expect(const GameHub(key: 'x', name: HubText('', ''), skill: GameHubSkill(hub: 'x', level: 'expert'), counts: {'easy': (total: 3, unseen: 3), 'hard': (total: 1, unseen: 0)}).startLevel(keys), 'hard');
  });

  group('layout', () {
    final rows = <HubRoundRow>[
      (template: 'challenge_quiz', state: HubRoundState.done, score: 5, max: 6),
      (template: 'rocket_shooter', state: HubRoundState.done, score: 12, max: 24),
      (template: 'memory_match', state: HubRoundState.skipped, score: 0, max: 0),
      (template: 'hologram', state: HubRoundState.failed, score: 0, max: 0),
    ];

    testWidgets('the hubs, their error and the level sheet', (tester) async {
      for (final h in [hubsJson(), hubsJson(quranOn: true, adaptive: false), hubsJson(empty: true)]) {
        final g = GameHubs.fromJson(h);
        await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: GameHubsCard(hubs: g, onOpen: (_) {}, busy: 'nahw')));
        await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: HubLevelBody(hubs: g, hub: g.hubs.first, value: 'easy', onChanged: (_) {})));
      }
      await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: GameHubsCard(error: true, onRetry: () {})));
    });

    testWidgets('the step: Enter goes on; a round with no star is not praised', (tester) async {
      var went = 0;
      final low = (template: rows.first.template, state: HubRoundState.done, score: 1, max: 19);
      await tester.pumpWidget(layoutHost(HubMixStepView(last: low, next: 'jump_runner', number: 2, total: 5, onStart: () => went++)));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(went, 1);
      expect(find.text(appDigits('hub_mix_got_low'.tr.replaceAll('{n}', '1').replaceAll('{t}', '19'))), findsOneWidget);
    });

    testWidgets('the step and the summary', (tester) async {
      for (final r in rows) {
        await expectNoLayoutErrors(tester, () => HubMixStepView(last: r, next: 'jump_runner', number: 3, total: 8, onStart: () {}, onSkip: () {}, onStop: () {}));
      }
      await expectNoLayoutErrors(
          tester,
          () => HubMixSummaryView(
                title: 'الثقافة العامة',
                rows: rows,
                points: 120,
                coins: 14,
                levelUp: 'hub_level_up'.tr.replaceAll('{l}', gameLevelName('expert')),
                upgrade: (icon: Icons.rocket_launch_rounded, label: 'hub_shooter_kept_3'.tr),
                missed: const [GameMissed(prompt: 'ما عاصمة مصر؟', yours: 'تونس', right: 'القاهرة')],
                saveError: 'x',
                onRetrySave: () {},
                onMore: () {},
                onDone: () {},
              ));
    });
  });
}
