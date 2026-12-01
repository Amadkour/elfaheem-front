// Games v5 G2: the lane runner on the shared game module and the polished Car Race.
//
//   finding 2   Car Race and Space Rocket stand still behind the pause sheet, record nothing, no gate loop
//   finding 6   the bought vehicle and trail are drawn (and not in a calm round)
//   finding 7   a tap picks the lane at the TAP's depth
//   finding 8   steering is continuous: keys (arrows, A / D, held = repeat), a drag that follows the finger, an eased
//               lane change
//   Quran path  stage 4: `next_ayah` (whole ayat listed above the road) and `identify_surah` (the quoted ayah on top)
//   wardrobe    the car showroom lays out on every size and its one button does the right thing
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/display/app_fonts.dart';
import 'package:flutter_education_app/features/games/bases/lane_runner.dart';
import 'package:flutter_education_app/features/games/bases/runner_art.dart';
import 'package:flutter_education_app/features/games/content/games_v4_api.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/game_input.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/learner/wardrobe.dart';
import 'package:flutter_education_app/features/games/shell/game_shell.dart';
import 'package:flutter_education_app/features/games/templates/car_race/car_race.dart';
import 'package:flutter_education_app/features/games/templates/space_rocket/space_rocket.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

GameItem mcq(int n, {int answer = 1}) => GameItem(
      n: n,
      type: ItemType.mcq,
      prompt: const GameText('ما عاصمة مصر؟', 'Capital of Egypt?'),
      body: {
        'options': [
          {'text': 'Alexandria'},
          {'text': 'Cairo'},
          {'text': 'Giza'},
        ],
        'answer': answer,
        'show': [0, 1, 2],
      },
    );

const _ayat = [
  'ٱللَّهُ لَآ إِلَٰهَ إِلَّا هُوَ ٱلْحَىُّ ٱلْقَيُّومُ',
  'لَا تَأْخُذُهُۥ سِنَةٌ وَلَا نَوْمٌ لَّهُۥ مَا فِى ٱلسَّمَٰوَٰتِ وَمَا فِى ٱلْأَرْضِ',
  'مَن ذَا ٱلَّذِى يَشْفَعُ عِندَهُۥٓ إِلَّا بِإِذْنِهِۦ يَعْلَمُ مَا بَيْنَ أَيْدِيهِمْ وَمَا خَلْفَهُمْ وَلَا يُحِيطُونَ بِشَىْءٍ مِّنْ عِلْمِهِۦٓ إِلَّا بِمَا شَآءَ',
  'وَسِعَ كُرْسِيُّهُ ٱلسَّمَٰوَٰتِ وَٱلْأَرْضَ وَلَا يَـُٔودُهُۥ حِفْظُهُمَا وَهُوَ ٱلْعَلِىُّ ٱلْعَظِيمُ',
];

/// Stage 4 of a Quran path: the first two ayat are given, the next two are picked.
GameItem nextAyah(int n) => GameItem(
      n: n,
      type: ItemType.sequence,
      sacred: true,
      sourceKind: 'quran',
      prompt: const GameText('ما الآية التالية؟', 'Which ayah comes next?'),
      body: {
        'mode': 'next_ayah',
        'unit': 'ayah',
        'tokens': _ayat,
        'eq': [0, 1, 2, 3],
        'blanks': [2, 3],
        'extra': ['قُلْ أَعُوذُ بِرَبِّ ٱلنَّاسِ مَلِكِ ٱلنَّاسِ إِلَٰهِ ٱلنَّاسِ', 'تَبَّتْ يَدَآ أَبِى لَهَبٍ وَتَبَّ'],
        'show': [0, 1, 2, 3, 4, 5],
      },
    );

GameItem identifySurah(int n, {String? quote}) => GameItem(
      n: n,
      type: ItemType.mcq,
      sacred: true,
      sourceKind: 'quran',
      prompt: const GameText('من أي سورة هذه الآية؟', 'Which surah is this ayah from?'),
      body: {
        'ask': 'identify_surah',
        'quote': {'ref': '112:1', 'text': quote ?? 'قُلْ هُوَ ٱللَّهُ أَحَدٌ'},
        'options': [
          {'text': 'الفلق'},
          {'text': 'الإخلاص'},
          {'text': 'الناس'},
        ],
        'answer': 1,
        'show': [0, 1, 2],
      },
    );

LaneRunnerGame game({bool calm = false, GameInput? input, Map<String, String?> equipped = const {}, RunnerSkin skin = RunnerSkin.road}) {
  final g = LaneRunnerGame(theme: AgeTheme.build(GameAge.kids, calm: calm), speed: 5, input: input, equipped: equipped, skin: skin);
  g.onGameResize(Vector2(390, 700));
  if (input != null) input.addEventListener(g.onInputEvent);
  return g;
}

/// Runs the game forward in 16 ms frames until [until] holds (at most [max] seconds of game time).
void run(LaneRunnerGame g, bool Function() until, {double max = 20}) {
  for (var t = 0.0; t < max && !until(); t += 0.016) {
    g.update(0.016);
  }
}

void frames(LaneRunnerGame g, int n) {
  for (var i = 0; i < n; i++) {
    g.update(0.016);
  }
}

void sizeView(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> pumpUntil(WidgetTester tester, bool Function() done, {int max = 400}) async {
  for (var i = 0; i < max && !done(); i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// The pixels of one frame of [g].
Future<Uint8List> shot(WidgetTester tester, LaneRunnerGame g) async {
  final r = ui.PictureRecorder();
  g.render(Canvas(r, const Rect.fromLTWH(0, 0, 390, 700)));
  final picture = r.endRecording();
  final bytes = await tester.runAsync(() async {
    final image = await picture.toImage(390, 700);
    final data = await image.toByteData();
    image.dispose();
    return data!.buffer.asUint8List();
  });
  picture.dispose();
  return bytes!;
}

int differing(Uint8List a, Uint8List b) {
  var n = 0;
  for (var i = 0; i < a.length; i += 4) {
    if (a[i] != b[i] || a[i + 1] != b[i + 1] || a[i + 2] != b[i + 2]) n++;
  }
  return n;
}

Map<String, dynamic> cosmetic(String key, String ar, String en, int price, {bool owned = false, bool equipped = false, Map<String, dynamic>? locked}) =>
    {'key': key, 'slot': 'vehicle', 'name_ar': ar, 'name_en': en, 'price_coins': price, 'owned': owned, 'equipped': equipped, 'locked': locked};

Widget showroom({
  String band = '10-13',
  int coins = 54,
  Map<String, String?> equipped = const {'hat': 'hat_explorer'},
  ValueChanged<V4CosmeticItem>? onBuy,
  ValueChanged<V4CosmeticItem>? onEquip,
}) {
  final theme = AgeTheme.build(GameAge.fromBand(band));
  return AgeThemeScope(
    theme: theme,
    child: WardrobeView(
      coins: coins,
      items: [
        for (final m in [
          cosmetic('vehicle_racer', 'سيارة السباق ذات الاسم الطويل جدًا', 'The racer with a very long name', 0, owned: true),
          cosmetic('vehicle_rocket', 'السيارة الصاروخية', 'Rocket car', 80),
          cosmetic('vehicle_gold', 'مركبة الأبطال', 'Champions pod', 0, locked: {'type': 'levels', 'count': 10, 'have': 3}),
        ])
          V4CosmeticItem(m),
      ],
      equipped: equipped,
      theme: theme,
      tab: kWardrobeSlots.indexOf('vehicle'),
      onBuy: onBuy,
      onEquip: onEquip,
    ),
  );
}

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() {
    AppConfig.lang = 'en';
    GameFeedback.instance.reset();
    RunnerGarage.instance.reset();
  });

  group('v5 fix 18: the signs free their painters', () {
    test('a new fork frees the old words; the removal frees the last ones, once', () {
      final g = game();
      g.showGate(const RunnerGate(labels: ['a', 'b', 'c']));
      g.showGate(const RunnerGate(labels: ['d', 'e']));
      g.showGate(const RunnerGate(labels: ['f', 'g', 'h', 'i']));
      g.onRemove();
      // a second removal finds nothing left to free (a TextPainter disposed twice asserts)
      g.onRemove();
    });
  });

  group('steering (findings 1, 8)', () {
    test('arrows and A / D steer one lane a press; a held key repeats', () {
      final input = GameInput();
      final g = game(input: input);
      g.showGate(const RunnerGate(labels: ['a', 'b', 'c', 'd']));
      expect(g.carLane, 1);
      input.press(GameAction.right);
      g.update(0.016);
      expect(g.carLane, 2);
      input.release(GameAction.right);
      // A by its place on the keyboard (it works on an Arabic layout)
      expect(
          input.handleKey(const KeyDownEvent(physicalKey: PhysicalKeyboardKey.keyA, logicalKey: LogicalKeyboardKey.keyA, timeStamp: Duration.zero)),
          isTrue);
      g.update(0.016);
      expect(g.carLane, 1);
      input.handleKey(const KeyUpEvent(physicalKey: PhysicalKeyboardKey.keyA, logicalKey: LogicalKeyboardKey.keyA, timeStamp: Duration.zero));
      input.handleKey(const KeyDownEvent(physicalKey: PhysicalKeyboardKey.arrowLeft, logicalKey: LogicalKeyboardKey.arrowLeft, timeStamp: Duration.zero));
      g.update(0.016);
      expect(g.carLane, 0);
      input.handleKey(const KeyUpEvent(physicalKey: PhysicalKeyboardKey.arrowLeft, logicalKey: LogicalKeyboardKey.arrowLeft, timeStamp: Duration.zero));
      // two quick presses between two frames are both counted
      input.press(GameAction.right);
      input.release(GameAction.right);
      input.press(GameAction.right);
      input.release(GameAction.right);
      g.update(0.016);
      expect(g.carLane, 2);
      // held: one step at once, then it repeats
      input.press(GameAction.left);
      g.update(0.016);
      expect(g.carLane, 1);
      frames(g, 28);
      expect(g.carLane, 0, reason: 'a held key repeats after a short wait');
    });

    test('a lane change is eased: the car glides, leans into the move, never overshoots', () {
      final g = game();
      g.showGate(const RunnerGate(labels: ['a', 'b', 'c']));
      final goal = 2 / 3;
      g.steer(1);
      g.update(0.016);
      expect(g.carU, greaterThan(0));
      expect(g.carU, lessThan(goal * 0.5), reason: 'not a jump');
      var last = g.carU, maxLean = 0.0;
      for (var i = 0; i < 90; i++) {
        g.update(0.016);
        expect(g.carU, greaterThanOrEqualTo(last - 1e-9), reason: 'monotonic');
        expect(g.carU, lessThanOrEqualTo(goal + 1e-6), reason: 'no overshoot');
        if (g.carLean > maxLean) maxLean = g.carLean;
        last = g.carU;
      }
      expect(g.carU, closeTo(goal, 0.01));
      expect(maxLean, greaterThan(0.05), reason: 'it leans to the right while it moves right');
      expect(g.carLean.abs(), lessThan(0.01), reason: 'and stands straight when it arrived');
    });

    test('a drag follows the finger (not 36 px steps) and settles in the nearest lane', () {
      final input = GameInput();
      final g = game(input: input);
      g.showGate(const RunnerGate(labels: ['a', 'b', 'c']));
      input.setSurface(const Size(390, 700));
      input.press(GameAction.fire, source: GameInputSource.touch, position: const Offset(195, 620));
      input.pointerAt(const Offset(215, 620), delta: const Offset(20, 0));
      frames(g, 12);
      expect(g.dragging, isTrue);
      expect(g.carLane, 1, reason: '20 px is still the middle lane');
      expect(g.carU, greaterThan(0.03), reason: 'but the car already moved with the finger');
      final part = g.carU;
      input.pointerAt(const Offset(275, 620), delta: const Offset(60, 0));
      frames(g, 12);
      expect(g.carU, greaterThan(part));
      expect(g.carLane, 2, reason: 'the nearest lane is the target');
      input.release(GameAction.fire, source: GameInputSource.touch, position: const Offset(275, 620));
      expect(g.dragging, isFalse);
      frames(g, 80);
      expect(g.carU, closeTo(2 / 3, 0.01), reason: 'it settles in the lane');
      expect(g.carLane, 2, reason: 'a drag is not a tap');
    });

    test('tilt is filtered and has a dead band', () {
      final g = game();
      g.showGate(const RunnerGate(labels: ['a', 'b', 'c']));
      // a shaking hand around level: nothing moves
      for (var i = 0; i < 40; i++) {
        g.tiltTo(i.isEven ? 0.9 : -0.9);
      }
      expect(g.carLane, 1);
      // a clear lean to the right (x negative)
      for (var i = 0; i < 40; i++) {
        g.tiltTo(-4.5);
      }
      expect(g.carLane, 2);
      for (var i = 0; i < 60; i++) {
        g.tiltTo(4.5);
      }
      expect(g.carLane, 0);
    });
  });

  group('tap (finding 7)', () {
    test('the lane of a tap is read at the tap depth: the road is narrower far away', () {
      final input = GameInput();
      final g = game(input: input);
      g.onChosen = (_) {};
      g.showGate(const RunnerGate(labels: ['a', 'b', 'c']));
      run(g, () => g.gateProgress >= 0.66);
      final t = g.gateProgress;
      double edge(double depth) => 195 + (1 / 3) * 195 * depth; // the line between the middle and the right lane
      final x = (edge(t) + edge(0.9)) / 2;
      final yGate = 210 + t * 490;
      expect(g.laneAtX(x), 1, reason: 'at the car this x is the middle lane');
      expect(g.laneAt(x, yGate), 2, reason: 'at the gate the same x is over the right lane');
      expect(g.laneAt(x, yGate - 120), 2, reason: 'a tap on the sign is read at the gate');
      expect(g.laneAt(x, 210 + 0.9 * 490), 1);
      // through the input: a press and a release in place is a tap
      input.press(GameAction.fire, source: GameInputSource.touch, position: Offset(x, yGate - 40));
      input.release(GameAction.fire, source: GameInputSource.touch, position: Offset(x, yGate - 40));
      expect(g.carLane, 2);
    });

    test('a calm gate: a tap on a sign drives through that lane, Enter drives through the car lane', () {
      final input = GameInput(calm: true);
      final g = game(calm: true, input: input);
      final chosen = <int>[];
      g.onChosen = (l) {
        chosen.add(l);
        g.resolve(correct: false, retry: true);
      };
      g.showGate(const RunnerGate(labels: ['a', 'b', 'c']));
      run(g, () => g.phase == RunnerPhase.hold);
      input.press(GameAction.fire, source: GameInputSource.mouse, position: const Offset(60, 520));
      input.release(GameAction.fire, source: GameInputSource.mouse, position: const Offset(60, 520));
      run(g, () => chosen.isNotEmpty);
      expect(chosen, [0]);
      run(g, () => g.phase == RunnerPhase.hold);
      input.press(GameAction.right);
      input.release(GameAction.right);
      g.update(0.016);
      input.press(GameAction.confirm);
      input.release(GameAction.confirm);
      run(g, () => chosen.length == 2);
      expect(chosen, [0, 1]);
    });
  });

  group('pause (finding 2)', () {
    test('an inactive game does not move, read input or choose', () {
      final input = GameInput();
      final g = game(input: input);
      var chosen = 0;
      g.onChosen = (_) => chosen++;
      g.showGate(const RunnerGate(labels: ['a', 'b', 'c']));
      frames(g, 20);
      g.active = false;
      final at = g.gateProgress, road = g.travelled, u = g.carU;
      input.press(GameAction.right);
      frames(g, 600);
      g.tapAt(300, 600);
      g.commit(2);
      expect(g.gateProgress, at);
      expect(g.travelled, road);
      expect(g.carU, u);
      expect(g.carLane, 1);
      expect(chosen, 0);
      g.active = true;
      run(g, () => chosen > 0);
      expect(chosen, 1);
    });

    testWidgets('Car Race: the road stands still behind the pause, nothing is recorded, no gate loop, then it goes on', (tester) async {
      sizeView(tester, const Size(390, 800));
      final s = GameSession(items: [mcq(0), mcq(1)], settings: const GameSettings(speed: 5));
      await tester.pumpWidget(layoutHost(const CarRaceTemplate(silent: true).build(s)));
      s.start();
      final v = tester.state<CarRaceViewState>(find.byType(CarRaceView));
      await pumpUntil(tester, () => v.game.gateProgress > 0.3);
      s.pause();
      await tester.pump();
      expect(v.game.active, isFalse);
      expect(v.game.paused, isTrue, reason: 'FlameHost(session:) stops the engine');
      final at = v.game.gateProgress, road = v.game.travelled;
      for (var i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(v.game.gateProgress, at);
      expect(v.game.travelled, road);
      expect(s.trace, isEmpty);
      // even if a lane were reported now, the fork is not shown again and again behind the sheet
      v.game.onChosen!(1);
      expect(s.trace, isEmpty);
      expect(v.game.gateProgress, at, reason: 'no re-show while paused');
      s.resume();
      await tester.pump();
      expect(v.game.active, isTrue);
      expect(v.game.gateProgress, lessThan(at), reason: 'the same fork comes again');
      expect(v.itemIndex, 0);
      v.game.moveTo(1);
      await pumpUntil(tester, () => s.trace.isNotEmpty);
      expect(s.trace.single['i'], 0);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Space Rocket stops behind the pause too', (tester) async {
      sizeView(tester, const Size(390, 800));
      final s = GameSession(items: [mcq(0)], settings: const GameSettings(speed: 5));
      await tester.pumpWidget(layoutHost(const SpaceRocketTemplate(silent: true).build(s)));
      s.start();
      final v = tester.state<SpaceRocketViewState>(find.byType(SpaceRocketView));
      await pumpUntil(tester, () => v.game.gateProgress > 0.3);
      s.pause();
      await tester.pump();
      final at = v.game.gateProgress, road = v.game.travelled;
      for (var i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(v.game.gateProgress, at);
      expect(v.game.travelled, road);
      expect(s.trace, isEmpty);
      s.resume();
      await pumpUntil(tester, () => s.trace.isNotEmpty);
      expect(s.trace, hasLength(1));
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('the real widget', () {
    testWidgets('keys steer (the scene takes the focus), a drag is continuous, a tap on a sign picks its lane', (tester) async {
      sizeView(tester, const Size(390, 800));
      final s = GameSession(items: [mcq(0)], settings: const GameSettings(speed: 1));
      await tester.pumpWidget(layoutHost(const CarRaceTemplate(silent: true).build(s)));
      s.start();
      await tester.pump();
      final v = tester.state<CarRaceViewState>(find.byType(CarRaceView));
      await pumpUntil(tester, () => v.game.phase == RunnerPhase.approach);
      expect(v.game.carLane, 1);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 50));
      expect(v.game.carLane, 2);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.pump(const Duration(milliseconds: 50));
      expect(v.game.carLane, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
      await tester.pump(const Duration(milliseconds: 50));
      expect(v.game.carLane, 1);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      // a finger drags the car: it moves with it before any lane changes
      final finger = await tester.startGesture(const Offset(195, 700));
      await finger.moveBy(const Offset(14, 0));
      await finger.moveBy(const Offset(14, 0));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      expect(v.game.dragging, isTrue);
      expect(v.game.carLane, 1);
      expect(v.game.carU, greaterThan(0.02));
      await finger.moveBy(const Offset(70, 0));
      await tester.pump(const Duration(milliseconds: 50));
      expect(v.game.carLane, 2);
      await finger.up();
      await tester.pump(const Duration(milliseconds: 50));
      expect(v.game.dragging, isFalse);
      expect(v.game.carLane, 2);
      // a tap on the left sign
      await tester.tapAt(const Offset(110, 492));
      await tester.pump(const Duration(milliseconds: 50));
      expect(v.game.carLane, 0);
      expect(s.trace, isEmpty, reason: 'a tap steers; the gate still has to arrive');
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('cosmetics (finding 6)', () {
    test('the vehicle and trail slots map to the road; a calm round keeps the default look', () {
      expect(game().vehicle, RunnerVehicle.classic);
      expect(game().trail, RunnerTrail.none);
      final g = game(equipped: const {'vehicle': 'vehicle_racer', 'trail': 'trail_comet'});
      expect(g.vehicle, RunnerVehicle.racer);
      expect(g.trail, RunnerTrail.comet);
      expect(game(equipped: const {'vehicle': 'vehicle_new_from_admin', 'trail': 'trail_new'}).vehicle, RunnerVehicle.pod);
      expect(game(equipped: const {'trail': 'trail_new'}).trail, RunnerTrail.sparks);
      final calm = game(calm: true, equipped: const {'vehicle': 'vehicle_racer', 'trail': 'trail_stars'});
      expect(calm.vehicle, RunnerVehicle.classic);
      expect(calm.trail, RunnerTrail.none);
    });

    testWidgets('a bought vehicle and a trail change the picture of the road and of space', (tester) async {
      for (final skin in RunnerSkin.values) {
        Future<Uint8List> frame(Map<String, String?> eq) async {
          final g = game(equipped: eq, skin: skin);
          g.update(0.5);
          return shot(tester, g);
        }

        final plain = await frame(const {});
        final racer = await frame(const {'vehicle': 'vehicle_racer'});
        final rocket = await frame(const {'vehicle': 'vehicle_rocket'});
        final racerStars = await frame(const {'vehicle': 'vehicle_racer', 'trail': 'trail_stars'});
        final racerComet = await frame(const {'vehicle': 'vehicle_racer', 'trail': 'trail_comet'});
        expect(differing(plain, await frame(const {})), 0, reason: 'the same frame twice is the same picture ($skin)');
        expect(differing(plain, racer), greaterThan(150), reason: 'the racer is drawn ($skin)');
        expect(differing(racer, rocket), greaterThan(150), reason: 'every vehicle has its own look ($skin)');
        expect(differing(racer, racerStars), greaterThan(40), reason: 'the star trail is drawn ($skin)');
        expect(differing(racerStars, racerComet), greaterThan(40), reason: 'the comet trail is another trail ($skin)');
      }
    });

    testWidgets('what the wardrobe equips reaches a running Car Race; switched off = the default car', (tester) async {
      sizeView(tester, const Size(390, 800));
      RunnerGarage.instance.remember(const {'vehicle': 'vehicle_rocket', 'trail': 'trail_stars', 'hat': null});
      expect(RunnerGarage.instance.equipped.value, {'vehicle': 'vehicle_rocket', 'trail': 'trail_stars'});
      final s = GameSession(items: [mcq(0)], settings: const GameSettings(speed: 3));
      await tester.pumpWidget(layoutHost(const CarRaceTemplate(silent: true).build(s)));
      final v = tester.state<CarRaceViewState>(find.byType(CarRaceView));
      expect(v.game.vehicle, RunnerVehicle.rocket);
      expect(v.game.trail, RunnerTrail.stars);
      RunnerGarage.instance.remember(const {'vehicle': 'vehicle_racer'});
      expect(v.game.vehicle, RunnerVehicle.racer);
      expect(v.game.trail, RunnerTrail.none);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      AppConfig.disableList.add(RunnerGarage.featureKey);
      addTearDown(() => AppConfig.disableList.remove(RunnerGarage.featureKey));
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(layoutHost(const CarRaceTemplate(silent: true).build(GameSession(items: [mcq(0)]))));
      expect(tester.state<CarRaceViewState>(find.byType(CarRaceView)).game.vehicle, RunnerVehicle.classic);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('signs', () {
    test('long answers: more than three words or 18 letters (marks do not count)', () {
      expect(carLabelLong('Cairo'), isFalse);
      expect(carLabelLong('قُلْ هُوَ ٱللَّهُ'), isFalse);
      expect(carLabelLong('the capital of Egypt'), isTrue);
      expect(carLabelLong(_ayat[0]), isTrue);
      expect(carLabelLong('Supercalifragilistic'), isTrue);
    });

    test('every sign size renders: a word, three wrapped words, an ayah word, a lane mark', () {
      final g = game();
      g.onChosen = (l) => g.resolve(correct: l == 0, correctLane: 0);
      final canvas = Canvas(ui.PictureRecorder());
      for (final gate in const [
        RunnerGate(labels: ['Yes', 'No']),
        RunnerGate(labels: ['the Nile river', 'Alexandria', 'نهر النيل العظيم', 'x']),
        RunnerGate(labels: ['ٱلصَّمَدُ', 'كُفُوًا', 'أَحَدٌ'], quran: true),
        RunnerGate(labels: ['1', '2', '3'], badges: true, wait: true),
      ]) {
        g.showGate(gate);
        for (var i = 0; i < 200; i++) {
          g.update(0.016);
          g.render(canvas);
        }
        if (gate.wait) {
          expect(g.phase, RunnerPhase.hold, reason: 'a gate of long answers waits for the player');
          expect(g.waits, isTrue);
          g.commit(0);
        }
        run(g, () => g.phase == RunnerPhase.idle);
        expect(g.phase, RunnerPhase.idle);
      }
    });
  });

  group('Quran path stage 4', () {
    test('next_ayah: a fork per blank, whole ayat, the ayah before the blank is the phrase', () {
      expect(carRaceSupports(nextAyah(0)), isTrue);
      final gates = buildCarGates(nextAyah(0), seed: 3);
      expect(gates, hasLength(2));
      for (final g in gates) {
        expect(g.ayat, isTrue);
        expect(g.wide, isTrue);
        expect(g.lanes, 3);
        expect(g.labels[g.correctLane], _ayat[g.slot]);
        expect(g.phrase, _ayat[g.slot - 1]);
        expect(g.answer(g.correctLane), [g.slot, g.slot]);
      }
    });

    testWidgets('next_ayah in Car Race: the ayat are listed, the signs carry the lane numbers, a row drives', (tester) async {
      sizeView(tester, const Size(390, 800));
      AppConfig.lang = 'ar';
      final s = GameSession(items: [nextAyah(0)], sacred: true, settings: GameSettings.fromJson(const {}, sacred: true), seed: 3);
      await tester.pumpWidget(layoutHost(const CarRaceTemplate(silent: true).build(s), scale: 1));
      s.start();
      final v = tester.state<CarRaceViewState>(find.byType(CarRaceView));
      await pumpUntil(tester, () => v.game.phase == RunnerPhase.hold);
      var g = v.currentGate!;
      expect(find.byType(CarRaceAnswers), findsOneWidget);
      for (final ayah in g.labels) {
        expect(find.text(ayah), findsOneWidget, reason: 'the whole ayah is on the screen');
      }
      expect(find.text('${_ayat[1]} …'), findsOneWidget, reason: 'the ayah before the blank is on top');
      expect(v.game.gate!.labels, ['1', '2', '3']);
      expect(v.game.gate!.badges, isTrue);
      final row = tester.widget<Text>(find.text(g.labels.first));
      expect(row.style!.fontFamily, AppFonts.quranFamily);
      // a wrong row: a quiet retry on the same fork
      final wrong = (g.correctLane + 1) % 3;
      await tester.tap(find.byKey(ValueKey('car.answer.$wrong')));
      await pumpUntil(tester, () => s.trace.isNotEmpty);
      expect(s.trace.single['a'], [2, g.values[wrong]]);
      await pumpUntil(tester, () => v.game.phase == RunnerPhase.hold);
      expect(v.currentGate!.slot, 2);
      await tester.tap(find.byKey(ValueKey('car.answer.${g.correctLane}')));
      await pumpUntil(tester, () => s.trace.length == 2);
      await pumpUntil(tester, () => v.currentGate?.slot == 3 && v.game.phase == RunnerPhase.hold);
      g = v.currentGate!;
      expect(find.text('${_ayat[2]} …'), findsOneWidget);
      await tester.tap(find.byKey(ValueKey('car.answer.${g.correctLane}')));
      await pumpUntil(tester, () => s.finished);
      expect(s.finished, isTrue);
      expect(s.score, 1, reason: 'the first slot was a retry, the second scored');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('identify_surah: the quoted ayah is on top in the Quran role, its reference is not shown', (tester) async {
      sizeView(tester, const Size(390, 800));
      AppConfig.lang = 'ar';
      final s = GameSession(items: [identifySurah(0)], sacred: true, settings: GameSettings.fromJson(const {}, sacred: true));
      await tester.pumpWidget(layoutHost(const CarRaceTemplate(silent: true).build(s), scale: 1));
      s.start();
      final v = tester.state<CarRaceViewState>(find.byType(CarRaceView));
      await pumpUntil(tester, () => v.game.phase == RunnerPhase.hold);
      final quote = tester.widget<Text>(find.byKey(const ValueKey('car.quote')));
      expect(quote.data, contains('قُلْ هُوَ ٱللَّهُ أَحَدٌ'));
      expect(quote.style!.fontFamily, AppFonts.quranFamily);
      expect(find.textContaining('112'), findsNothing, reason: 'the reference is the answer');
      expect(find.byType(EditableText), findsNothing, reason: 'read-only');
      expect(find.text('من أي سورة هذه الآية؟'), findsOneWidget);
      expect(v.game.gate!.labels, ['الفلق', 'الإخلاص', 'الناس']);
      expect(find.byType(CarRaceAnswers), findsNothing, reason: 'surah names fit the signs');
      v.game.commit(1);
      await pumpUntil(tester, () => s.finished);
      expect(s.score, 1);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('layout: next_ayah, identify_surah with a long ayah, the answers list', (tester) async {
      GameSession sacred(GameItem item) => GameSession(items: [item], sacred: true, settings: GameSettings.fromJson(const {}, sacred: true));
      await expectNoLayoutErrors(tester, () => const CarRaceTemplate(silent: true).build(sacred(nextAyah(0))), frames: 4);
      await expectNoLayoutErrors(tester, () => const CarRaceTemplate(silent: true).build(sacred(identifySurah(0, quote: '${_ayat[2]} ${_ayat[3]}'))), frames: 4);
      await expectNoLayoutErrors(
          tester,
          () => SingleChildScrollView(
                child: CarRaceAnswers(labels: _ayat.sublist(1), palette: AgeTheme.build(GameAge.adult, calm: true).palette, selected: 1, quran: true, calm: true, onPick: (_) {}),
              ));
      await expectNoLayoutErrors(
          tester,
          () => SingleChildScrollView(
                child: CarRaceAnswers(
                    labels: const ['The capital of Egypt is Cairo', 'Alexandria is the largest city on the coast', 'Neither'],
                    palette: AgeTheme.build(GameAge.kids).palette,
                    onPick: (_) {}),
              ));
    });
  });

  group('the car showroom', () {
    testWidgets('lays out on every size, language and age', (tester) async {
      for (final band in ['6-9', '10-13', '18+']) {
        await expectNoLayoutErrors(tester, () => showroom(band: band), frames: 4);
      }
      await expectNoLayoutErrors(tester, () => showroom(equipped: const {'vehicle': 'vehicle_racer', 'trail': 'trail_stars'}), frames: 4);
    });

    testWidgets('browse with the arrows, a swipe, the keys and the strip; one button: drive, buy, or none when locked', (tester) async {
      sizeView(tester, const Size(390, 900));
      final log = <String>[];
      Future<void> settle() async {
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      String name() => tester.widget<Text>(find.byKey(const ValueKey('games.wardrobe.car.name'))).data!;
      String state() => tester.widget<Text>(find.byKey(const ValueKey('games.wardrobe.car.state'))).data!;

      await tester.pumpWidget(layoutHost(showroom(coins: 100, onBuy: (i) => log.add('buy ${i.key}'), onEquip: (i) => log.add('equip ${i.key}')), scale: 1));
      await settle();
      // no vehicle equipped: the city car is the one being driven, there is nothing to press
      expect(name(), 'City car');
      expect(state(), 'You drive this one');
      expect(find.byKey(const ValueKey('games.wardrobe.equip.classic')), findsNothing);
      expect(tester.widget<IconButton>(find.byKey(const ValueKey('games.wardrobe.car.prev'))).onPressed, isNull);
      // next: an owned car
      await tester.tap(find.byKey(const ValueKey('games.wardrobe.car.next')));
      await settle();
      expect(name(), 'The racer with a very long name');
      expect(state(), 'In your garage');
      await tester.ensureVisible(find.byKey(const ValueKey('games.wardrobe.equip.vehicle_racer')));
      await tester.tap(find.byKey(const ValueKey('games.wardrobe.equip.vehicle_racer')));
      // a swipe: a car to buy
      await tester.ensureVisible(find.byKey(const ValueKey('games.wardrobe.cars')));
      await tester.pump();
      await tester.drag(find.byKey(const ValueKey('games.wardrobe.cars')), const Offset(-320, 0));
      await settle();
      expect(name(), 'Rocket car');
      expect(state(), '80');
      expect(find.text('Buy for 80'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('games.wardrobe.buy.vehicle_rocket')));
      await tester.tap(find.byKey(const ValueKey('games.wardrobe.buy.vehicle_rocket')));
      // the strip: the locked car has its rule and no button
      await tester.ensureVisible(find.byKey(const ValueKey('games.wardrobe.item.vehicle_gold')));
      await tester.tap(find.byKey(const ValueKey('games.wardrobe.item.vehicle_gold')));
      await settle();
      expect(name(), 'Champions pod');
      expect(state(), 'Levels with a star: 3 / 10');
      expect(find.byKey(const ValueKey('games.wardrobe.buy.vehicle_gold')), findsNothing);
      expect(find.byKey(const ValueKey('games.wardrobe.equip.vehicle_gold')), findsNothing);
      expect(tester.widget<IconButton>(find.byKey(const ValueKey('games.wardrobe.car.next'))).onPressed, isNull);
      expect(log, ['equip vehicle_racer', 'buy vehicle_rocket']);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('an equipped car opens first; the city car takes it off; too few coins = no buying; Arabic pages run right to left', (tester) async {
      sizeView(tester, const Size(1400, 900));
      AppConfig.lang = 'ar';
      final log = <String>[];
      Future<void> settle() async {
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      String name() => tester.widget<Text>(find.byKey(const ValueKey('games.wardrobe.car.name'))).data!;

      await tester.pumpWidget(layoutHost(showroom(coins: 54, equipped: const {'vehicle': 'vehicle_racer'}, onBuy: (i) => log.add('buy ${i.key}'), onEquip: (i) => log.add('equip ${i.key}')), scale: 1));
      await settle();
      expect(name(), 'سيارة السباق ذات الاسم الطويل جدًا');
      expect(find.text('تركبها الآن'), findsOneWidget);
      // the right arrow key goes back towards the first car in Arabic
      await tester.tap(find.byKey(const ValueKey('games.wardrobe.car.prev')));
      await settle();
      expect(name(), 'سيارة المدينة');
      await tester.tap(find.byKey(const ValueKey('games.wardrobe.equip.classic')));
      expect(log, ['equip vehicle_racer'], reason: 'driving the city car takes the worn vehicle off');
      await tester.tap(find.byKey(const ValueKey('games.wardrobe.item.vehicle_rocket')));
      await settle();
      expect(name(), 'السيارة الصاروخية');
      expect(find.text('تحتاج 26 عملة أخرى'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('games.wardrobe.buy.vehicle_rocket')));
      expect(log, ['equip vehicle_racer'], reason: 'the button is off');
      // a swipe to the RIGHT is "next" in Arabic
      await tester.drag(find.byKey(const ValueKey('games.wardrobe.cars')), const Offset(400, 0));
      await settle();
      expect(name(), 'مركبة الأبطال');
      await tester.pumpWidget(const SizedBox());
    });
  });
}
