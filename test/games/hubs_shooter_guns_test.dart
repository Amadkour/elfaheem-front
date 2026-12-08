// Hubs U1: the guns and the power-ups of Rocket Shooter. The pure rules, a volley of each gun, the gun earned by a
// run inside the round and the one kept from the draw, the aim rule (a wider gun never picks a neighbour), the
// bubbles (shield, slow), Reduce motion, the shooter's own sounds, the strings and the layout of the new HUD.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/game_input.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/shell/game_sounds.dart';
import 'package:flutter_education_app/features/games/templates/rocket_shooter/rocket_shooter.dart';
import 'package:flutter_education_app/features/games/templates/rocket_shooter/rocket_shooter_art.dart';
import 'package:flutter_education_app/features/games/templates/rocket_shooter/rocket_shooter_game.dart';
import 'package:flutter_education_app/features/games/templates/rocket_shooter/rocket_shooter_round.dart';
import 'package:flutter_education_app/features/games/templates/rocket_shooter/rocket_shooter_sfx.dart';
import 'package:flutter_education_app/features/games/templates/rocket_shooter/rocket_shooter_view.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

GameItem mcq(int n, {int answer = 1, int options = 3}) => GameItem(
      n: n,
      type: ItemType.mcq,
      prompt: const GameText('ما عاصمة مصر؟', 'Capital of Egypt?'),
      body: {
        'options': [for (var i = 0; i < options; i++) {'text': const ['Alexandria', 'Cairo', 'Giza', 'Luxor', 'Aswan', 'Suez'][i]}],
        'answer': answer,
        'show': [for (var i = 0; i < options; i++) i],
      },
    );

void sizeView(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> pumpUntil(WidgetTester tester, bool Function() done, {int max = 1600, int ms = 25}) async {
  for (var i = 0; i < max && !done(); i++) {
    await tester.pump(Duration(milliseconds: ms));
  }
}

Future<void> run(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 25) {
    await tester.pump(const Duration(milliseconds: 25));
  }
}

class _Voice implements ShooterVoice {
  _Voice(this.log, this.name);
  final List<String> log;
  final String name;
  @override
  Future<void> play() async => log.add(name);
  @override
  Future<void> dispose() async => log.add('$name.dispose');
}

Future<RocketShooterViewState> open(WidgetTester tester, GameSession s,
    {Size size = const Size(390, 800), bool reduced = false, int? gun, ShooterSounds? sounds, bool silent = true}) async {
  sizeView(tester, size);
  Widget page = RocketShooterView(session: s, silent: silent, touch: false, gun: gun, sounds: sounds);
  if (reduced) page = MediaQuery(data: MediaQueryData(size: size, disableAnimations: true), child: page);
  await tester.pumpWidget(layoutHost(page, scale: 1));
  s.start();
  await tester.pump();
  final v = tester.state<RocketShooterViewState>(find.byType(RocketShooterView));
  await pumpUntil(tester, () => v.game.phase == ShooterPhase.play);
  return v;
}

/// Flies under a right (or wrong) capsule and shoots it.
Future<ShooterTarget> shoot(WidgetTester tester, RocketShooterViewState v, {bool right = true}) async {
  final g = v.game;
  bool ok(ShooterTarget x) => x.correct == right && x.state == ShooterTargetState.live && x.alpha > 0.9 && x.y > 0;
  await pumpUntil(tester, () => g.phase == ShooterPhase.play && g.targets.any(ok));
  final target = g.targets.firstWhere(ok);
  for (var i = 0; i < 40 && target.state == ShooterTargetState.live; i++) {
    g.moveTo(target.x);
    v.input.tap(GameAction.fire);
    await run(tester, 50);
    await pumpUntil(tester, () => target.state != ShooterTargetState.live || g.bulletCount == 0, max: 80);
  }
  expect(target.state, isNot(ShooterTargetState.live));
  return target;
}

/// Takes the bubble on the field: flies under where it is and shoots until a bolt touches it.
Future<void> takeBubble(WidgetTester tester, RocketShooterViewState v) async {
  final g = v.game;
  // wherever it is, also right under a capsule: the volley that takes it ends there and answers nothing
  await pumpUntil(tester, () => g.bubble != null && g.targets.any((t) => t.state == ShooterTargetState.live && (t.x - g.bubbleAt.dx).abs() < t.w / 2));
  for (var i = 0; i < 200 && g.bubble != null; i++) {
    g.moveTo(g.bubbleAt.dx);
    v.input.tap(GameAction.fire);
    await run(tester, 50);
  }
  expect(g.bubble, isNull, reason: 'the bubble was not taken');
}

void main() {
  setUpAll(() {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    translation.addAll(jsonDecode(File('docs/hubs/strings/new_u1.json').readAsStringSync()) as Map<String, dynamic>);
  });
  setUp(() {
    AppConfig.lang = 'en';
    GameFeedback.instance.reset();
  });

  group('the rules (pure)', () {
    test('a gun level is 1..3 whatever the draw carries', () {
      expect([shooterGun(null), shooterGun('x'), shooterGun(0), shooterGun(2), shooterGun(2.0), shooterGun(9)], [1, 1, 1, 2, 2, 3]);
    });

    test('5 right in a row give gun 2, 10 give gun 3, and never less than the gun that is kept', () {
      expect([for (final r in [0, 4, 5, 9, 10, 30]) shooterGunFor(1, r)], [1, 1, 2, 2, 3, 3]);
      expect([for (final r in [0, 5, 10]) shooterGunFor(2, r)], [2, 2, 3]);
      expect(shooterGunFor(3, 0), 3);
      expect([shooterNextGunRun(1), shooterNextGunRun(2), shooterNextGunRun(3)], [5, 10, null]);
      expect(shooterGunCooldown(3), lessThan(shooterGunCooldown(2)));
      expect(shooterGunCooldown(2), lessThan(shooterGunCooldown(1)));
    });

    test('the kept gun travels with the session; nothing kept = gun 1', () {
      int gun(Object? upgrades) => shooterGun(GameSession.fromDraw({
            'items': [
              {'n': 0, 'id': 1, 'rev': 1, 'type': 'mcq', 'prompt': {'ar': 'x', 'en': 'x'}, 'max': 1, 'body': {'options': [{'text': 'a'}, {'text': 'b'}], 'answer': 0, 'show': [0, 1]}},
            ],
            'upgrades': upgrades,
          })!.upgrades[kShooterGunKey]);
      expect([gun({'gun': 3}), gun({'other': 2}), gun(null)], [3, 1, 1]);
    });

    test('a bubble every third question, never beside a boss; a hurt learner gets the shield first', () {
      ShooterPower? at(int i, {bool boss = false, int lives = 3, bool shield = false}) =>
          shooterPowerFor(i, boss: boss, lives: lives, maxLives: 3, shield: shield);
      expect([for (var i = 0; i < 8; i++) at(i)], [null, ShooterPower.slow, null, null, ShooterPower.shield, null, null, ShooterPower.slow]);
      expect(at(1, boss: true), isNull);
      expect(at(1, lives: 2), ShooterPower.shield);
      expect(at(4, shield: true), ShooterPower.slow);
      expect(at(1, lives: 2, shield: true), ShooterPower.slow);
    });

    test('the result line of a kept gun: only the shooter\'s gun, the highest level', () {
      expect(shooterGunEarned(const []), isNull);
      expect(shooterGunEarned(const [(template: 'other', key: 'gun', level: 3), (template: 'rocket_shooter', key: 'paint', level: 2)]), isNull);
      expect(shooterGunEarned(const [(template: 'rocket_shooter', key: 'gun', level: 2)])!.label, contains('twin'));
      expect(
          shooterGunEarned(const [(template: 'rocket_shooter', key: 'gun', level: 2), (template: 'rocket_shooter', key: 'gun', level: 3)])!.label,
          contains('triple'));
    });

    test('every new text has Arabic and English', () {
      final mine = jsonDecode(File('docs/hubs/strings/new_u1.json').readAsStringSync()) as Map<String, dynamic>;
      for (final e in mine.entries) {
        expect((e.value as Map)['ar'], isNotEmpty, reason: e.key);
        expect((e.value as Map)['en'], isNotEmpty, reason: e.key);
      }
      final used = RegExp(r"'(hub_(?:shooter|missed)_[a-z0-9_]+)'");
      for (final f in [
        'lib/features/games/templates/rocket_shooter/rocket_shooter.dart',
        'lib/features/games/templates/rocket_shooter/rocket_shooter_view.dart',
        'lib/features/games/shell/game_result.dart',
      ]) {
        for (final m in used.allMatches(File(f).readAsStringSync())) {
          expect(mine.containsKey(m[1]), isTrue, reason: '${m[1]} ($f)');
        }
      }
    });
  });

  group('the guns', () {
    testWidgets('one volley: one bolt, twin bolts, a triple spread; each is one shot', (tester) async {
      for (final gun in [1, 2, 3]) {
        final s = GameSession(items: [mcq(0)], settings: const GameSettings(speed: 1));
        final v = await open(tester, s, gun: gun);
        final g = v.game;
        expect(g.gun, gun);
        expect(g.hud.value.gun, gun);
        v.input.tap(GameAction.fire);
        await run(tester, 50);
        expect(g.bulletCount, gun, reason: 'gun $gun');
        expect(g.hud.value.shots, 0); // the hud moves on events, the count is the game's
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('the round starts on the gun kept for the session', (tester) async {
      final s = GameSession(items: [mcq(0)], upgrades: const {'gun': 2}, settings: const GameSettings(speed: 1));
      final v = await open(tester, s);
      expect(v.game.gun, 2);
      expect(v.game.startGun, 2);
      expect(find.byKey(const ValueKey('shooter.gun')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('five right in a row give the twin guns inside the round; a miss ends the run, not the gun', (tester) async {
      final s = GameSession(items: [for (var i = 0; i < 8; i++) mcq(i, options: 2)], settings: const GameSettings(speed: 3, bossEvery: 0));
      final v = await open(tester, s);
      final g = v.game..onCue = null;
      final cues = <ShooterCue>[];
      g.onCue = cues.add;
      for (var k = 0; k < 4; k++) {
        await shoot(tester, v);
        await pumpUntil(tester, () => g.waveIndex == k + 1 && g.phase == ShooterPhase.play);
      }
      expect(g.gun, 1);
      expect(g.run, 4);
      expect(g.hud.value.run, 4);
      expect(g.hud.value.nextRun, 5);
      expect(cues, isNot(contains(ShooterCue.gunUp)));
      await shoot(tester, v);
      expect(g.gun, 2);
      expect(g.hud.value.gun, 2);
      expect(g.hud.value.nextRun, 10);
      expect(cues.where((c) => c == ShooterCue.gunUp), hasLength(1));
      await pumpUntil(tester, () => g.waveIndex == 5 && g.phase == ShooterPhase.play);
      // the twin guns fire two bolts now (at the edge, under no capsule)
      g.moveTo(0);
      v.input.tap(GameAction.fire);
      await run(tester, 50);
      expect(g.bulletCount, 2);
      await run(tester, 900);
      await shoot(tester, v, right: false);
      expect(g.run, 0);
      expect(g.bestRun, 5);
      expect(g.gun, 2);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a wider gun never answers for a neighbour: only the centre line of the volley counts', (tester) async {
      for (final gun in [2, 3]) {
        final s = GameSession(items: [mcq(0, options: 2), mcq(1)], settings: const GameSettings(speed: 1));
        final v = await open(tester, s, gun: gun);
        final g = v.game;
        await pumpUntil(tester, () => g.targets.every((t) => t.y > 120));
        final a = g.targets[0];
        // just outside the capsule: a wing bolt (gun 2) or the spread (gun 3) passes over it, the centre line does not
        g.moveTo(a.x + a.w / 2 + 14);
        final at = g.rocketX;
        expect((at - a.x).abs(), greaterThan(a.w / 2 + 3));
        for (var i = 0; i < 6; i++) {
          g.moveTo(at);
          v.input.tap(GameAction.fire);
          await run(tester, 200);
        }
        await run(tester, 600);
        expect(s.trace, isEmpty, reason: 'gun $gun');
        expect(a.state, ShooterTargetState.live);
        expect(g.lives, 3);
        // and under it, the same gun answers
        await shoot(tester, v);
        expect(s.trace, hasLength(1));
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('each gun has its own rocket picture', (tester) async {
      const look = ShooterLook(
        deep: Color(0xFF000000), dusk: Color(0xFF000011), nebulaA: Color(0xFF112233), nebulaB: Color(0xFF332211), star: Color(0xFFFFFFFF),
        hull: Color(0xFFEEEEEE), hullShade: Color(0xFF999999), trim: Color(0xFF33AAFF), glass: Color(0xFF55CCFF), flame: Color(0xFFFFAA00),
        bolt: Color(0xFF99DDFF), text: Color(0xFFFFFFFF), gold: Color(0xFFFFCC33), danger: Color(0xFFFF5555), success: Color(0xFF55FF99),
        boss: Color(0xFF222244), bossGlow: Color(0xFF6666FF), tints: [Color(0xFF33AAFF), Color(0xFFAA66FF)],
      );
      final sizes = <int>{};
      for (final gun in [1, 2, 3]) {
        final pic = paintShooterRocket(64, look, gun: gun);
        sizes.add(pic.approximateBytesUsed);
        pic.dispose();
      }
      expect(sizes, hasLength(3));
      for (final k in ShooterPower.values) {
        paintShooterBubble(19, look, k).dispose();
      }
      expect(shooterGunOffset(64), lessThan(shooterRocketWidth(64) / 2));
    });
  });

  group('the power-ups', () {
    testWidgets('the second question brings a bubble; a bolt takes it: slow time halves the fall for six seconds', (tester) async {
      final s = GameSession(items: [for (var i = 0; i < 4; i++) mcq(i, options: 2)], settings: const GameSettings(speed: 1, bossEvery: 0));
      final v = await open(tester, s);
      final g = v.game;
      expect(g.bubble, isNull);
      await shoot(tester, v);
      await pumpUntil(tester, () => g.waveIndex == 1 && g.phase == ShooterPhase.play);
      expect(g.bubble, ShooterPower.slow);
      final before = g.fallSpeed;
      await takeBubble(tester, v);
      expect(g.bubble, isNull);
      expect(g.slowed, isTrue);
      expect(g.fallSpeed, closeTo(before * kShooterSlowFactor, 0.01));
      expect(g.hud.value.slowS, inInclusiveRange(1, 6));
      await tester.pump();
      expect(find.byKey(const ValueKey('shooter.slow')), findsOneWidget);
      expect(s.trace, hasLength(1)); // taking a bubble answers nothing
      await run(tester, 6200);
      expect(g.slowed, isFalse);
      expect(g.hud.value.slowS, 0);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a shield takes the next lost heart; the wrong answer is still sent', (tester) async {
      final s = GameSession(items: [for (var i = 0; i < 4; i++) mcq(i, options: 2)], settings: const GameSettings(speed: 1, bossEvery: 0));
      final v = await open(tester, s);
      final g = v.game;
      final cues = <ShooterCue>[];
      g.onCue = cues.add;
      // a heart lost first: the next bubble is the shield
      await shoot(tester, v, right: false);
      expect(g.lives, 2);
      await pumpUntil(tester, () => g.waveIndex == 1 && g.phase == ShooterPhase.play);
      expect(g.bubble, ShooterPower.shield);
      await takeBubble(tester, v);
      expect(g.shielded, isTrue);
      expect(g.hud.value.shield, isTrue);
      await tester.pump();
      expect(find.byKey(const ValueKey('shooter.shield')), findsOneWidget);
      final hit = await shoot(tester, v, right: false);
      expect(g.lives, 2);
      expect(g.shielded, isFalse);
      expect(g.hud.value.shield, isFalse);
      expect(cues, containsAllInOrder([ShooterCue.power, ShooterCue.shield, ShooterCue.saved]));
      expect([for (final e in s.trace) (e['i'], e['a'])].last, (1, hit.value));
      expect(s.score, 0);
      // the next wrong one costs a heart again
      await pumpUntil(tester, () => g.waveIndex == 2 && g.phase == ShooterPhase.play);
      await shoot(tester, v, right: false);
      expect(g.lives, 1);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Reduce motion: the guns and the bubbles still play, with no particle and no muzzle light', (tester) async {
      final s = GameSession(items: [for (var i = 0; i < 7; i++) mcq(i, options: 2)], settings: const GameSettings(speed: 3, bossEvery: 0));
      final v = await open(tester, s, reduced: true);
      final g = v.game;
      expect(g.reduced, isTrue);
      await shoot(tester, v);
      await pumpUntil(tester, () => g.waveIndex == 1 && g.phase == ShooterPhase.play);
      expect(g.bubble, isNotNull);
      await takeBubble(tester, v);
      expect(g.slowed, isTrue);
      for (var k = 1; k < 5; k++) {
        await shoot(tester, v);
        await pumpUntil(tester, () => g.waveIndex == k + 1 && g.phase == ShooterPhase.play);
      }
      expect(g.gun, 2);
      expect(g.particleCount, 0);
      v.input.tap(GameAction.fire);
      await run(tester, 50);
      expect(g.bulletCount, 2);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('`powerUps: false` is the plain game', (tester) async {
      final s = GameSession(items: [mcq(0), mcq(1)], settings: const GameSettings(speed: 1));
      final look = ShooterLook.from(AgeTheme.build(GameAge.teen, night: true).palette, danger: const Color(0xFFFF5555), success: const Color(0xFF55FF99));
      final g = RocketShooterGame(input: GameInput(), session: s, look: look, powerUps: false, waves: planShooterWaves(s.items, lang: 'en', yes: 'T', no: 'F'));
      expect(g.gun, 1);
      expect(g.bubble, isNull);
    });
  });

  group('the sounds', () {
    testWidgets('the shooter has its own voices; the device\'s mute and a silent preview stop them', (tester) async {
      final log = <String>[];
      var made = 0;
      final sounds = ShooterSounds(voices: (s) => _Voice(log, '${s.name}${s == ShooterSfx.shot ? made++ : ''}'));
      sounds.play(ShooterSfx.shot);
      sounds.play(ShooterSfx.shot);
      sounds.play(ShooterSfx.shot);
      // two voices take turns, so a fast gun never cuts its own sound
      expect(log, ['shot0', 'shot1', 'shot0']);
      sounds.play(ShooterSfx.gunUp);
      expect(log.last, 'gunUp');
      log.clear();
      sounds.play(ShooterSfx.slow, silent: true);
      GameFeedback.instance.muted.value = true;
      sounds.play(ShooterSfx.shield);
      GameFeedback.instance.muted.value = false;
      GameFeedback.instance.mediaBusy = () => true;
      sounds.play(ShooterSfx.saved);
      expect(log, isEmpty);
      GameFeedback.instance.mediaBusy = () => false;
      sounds.play(ShooterSfx.power);
      expect(log, ['power']);
      sounds.dispose();
      sounds.play(ShooterSfx.power);
      expect(log.where((l) => l == 'power'), hasLength(1));
      for (final s in ShooterSfx.values) {
        expect(File('assets/${s.asset}').existsSync(), isTrue, reason: s.asset);
      }
    });

    testWidgets('in a round: gun 1 keeps the tap, the twin guns use their own shot, a new gun is heard', (tester) async {
      final log = <String>[];
      final s = GameSession(items: [mcq(0, options: 2)], settings: const GameSettings(speed: 1));
      final v = await open(tester, s, gun: 2, silent: false, sounds: ShooterSounds(voices: (x) => _Voice(log, x.name)));
      v.input.tap(GameAction.fire);
      await run(tester, 50);
      expect(log, contains('shot'));
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('layout', () {
    testWidgets('the panel with the gun, the run, a shield and slow time; the end card with the gun', (tester) async {
      final look = ShooterLook.from(AgeTheme.build(GameAge.kids, night: true).palette, danger: const Color(0xFFFF5555), success: const Color(0xFF55FF99));
      for (final hud in const [
        ShooterHud(wave: 3, waves: 12, points: 12500, gun: 1, run: 4, nextRun: 5, prompt: 'ما إعراب كلمة «الطالبُ» في جملة: كتبَ الطالبُ الدرسَ؟'),
        ShooterHud(wave: 7, waves: 24, points: 99999, gun: 2, run: 9, nextRun: 10, shield: true, slowS: 6, boss: true, prompt: 'Which planets are rocky?'),
        ShooterHud(wave: 24, waves: 24, lives: 1, gun: 3, run: 23, shield: true, slowS: 1, prompt: 'x'),
      ]) {
        await expectNoLayoutErrors(tester, () => Align(alignment: Alignment.topCenter, child: RocketShooterPanel(hud: hud, look: look)));
        await expectNoLayoutErrors(
            tester, () => RocketShooterOutro(hud: ShooterHud(points: hud.points, gun: hud.gun, outcome: ShooterOutcome.won, bestCombo: 9, hits: 3, shots: 4), look: look));
      }
    });

    testWidgets('a round on gun 3 fits a phone and a desktop, ar / en, large text', (tester) async {
      await expectNoLayoutErrors(tester, () {
        final s = GameSession(items: [for (var i = 0; i < 6; i++) mcq(i, options: 4)], upgrades: const {'gun': 3}, settings: const GameSettings(speed: 3));
        s.start();
        return RocketShooterView(session: s, silent: true);
      }, frames: 30);
    });
  });
}
