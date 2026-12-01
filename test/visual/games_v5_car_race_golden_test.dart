// VISUAL review renders of the v5 Car Race (G2): the road with the readable signs, the bought vehicles and trails, the
// Quran path's stage 4 (next_ayah, identify_surah) and the wardrobe's car showroom, into
// test/visual/goldens/games_v5_*.png. Not a CI suite; compared by eye.
//
//   flutter test test/visual/games_v5_car_race_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/games/bases/lane_runner.dart';
import 'package:flutter_education_app/features/games/bases/runner_art.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/templates/car_race/car_race.dart';
import 'package:flutter_education_app/features/games/templates/space_rocket/space_rocket.dart';
import 'package:flutter_test/flutter_test.dart';

import '../games/v5_car_race_test.dart' show identifySurah, mcq, nextAyah, showroom;
import '../ui/layout_harness.dart';
import 'home_screens_golden_test.dart' show pubspecFonts;

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final p in paths) {
      loader.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
    }
    await loader.load();
  }

  for (final (family, assets) in pubspecFonts(File('pubspec.yaml').readAsStringSync())) {
    await load(family, assets);
  }
  final root = Platform.environment['FLUTTER_ROOT'];
  final exe = File(Platform.resolvedExecutable).absolute.path.replaceAll(String.fromCharCode(92), '/');
  final sdk = '${root != null && root.isNotEmpty ? root : exe.substring(0, exe.indexOf('/bin/cache/'))}/bin/cache/artifacts/material_fonts';
  await load('Roboto', [for (final w in ['regular', 'medium', 'bold']) '$sdk/roboto-$w.ttf']);
  await load('MaterialIcons', ['$sdk/materialicons-regular.otf']);
}

final _shot = GlobalKey();

void main() {
  setUpAll(() async {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    await _loadFonts();
  });
  setUp(() => RunnerGarage.instance.reset());
  const phone = Size(390, 780), desktop = Size(1280, 800);

  Future<void> shoot(WidgetTester tester, Size size, Widget Function() build, String name,
      {Future<void> Function(WidgetTester)? act, String lang = 'ar'}) async {
    AppConfig.lang = lang;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(layoutHost(RepaintBoundary(key: _shot, child: build()), scale: 1, scaffold: false));
    await tester.pump();
    if (act != null) await act(tester);
    await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/games_v5_$name.png'));
    await tester.pumpWidget(const SizedBox());
  }

  Widget race(AgeTheme t, GameSession s) => Material(child: AgeThemeScope(theme: t, child: const CarRaceTemplate(silent: true).build(s)));
  LaneRunnerGame gameOf(WidgetTester t) => t.state<CarRaceViewState>(find.byType(CarRaceView)).game;

  Future<void> until(WidgetTester t, bool Function() ok) async {
    for (var i = 0; i < 300 && !ok(); i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  for (final (name, size) in [('phone', phone), ('desktop', desktop)]) {
    testWidgets('road far $name', (tester) async {
      final s = GameSession(items: [mcq(0)], settings: const GameSettings(speed: 3));
      await shoot(tester, size, () => race(AgeTheme.build(GameAge.kids), s), 'road_far_$name', act: (t) async {
        s.start();
        await until(t, () => gameOf(t).gateProgress > 0.3);
      });
    });

    testWidgets('road near racer comet $name', (tester) async {
      RunnerGarage.instance.remember(const {'vehicle': 'vehicle_racer', 'trail': 'trail_comet', 'hat': 'hat_explorer'});
      final s = GameSession(items: [mcq(0)], settings: const GameSettings(speed: 3));
      await shoot(tester, size, () => race(AgeTheme.build(GameAge.kids), s), 'road_racer_$name', act: (t) async {
        s.start();
        await until(t, () => gameOf(t).gateProgress > 0.3);
        gameOf(t).steer(1);
        await until(t, () => gameOf(t).gateProgress > 0.72);
      });
    });

    testWidgets('road right answer rocket stars adult $name', (tester) async {
      RunnerGarage.instance.remember(const {'vehicle': 'vehicle_rocket', 'trail': 'trail_stars'});
      final s = GameSession(items: [mcq(0), mcq(1)], settings: const GameSettings(speed: 3));
      await shoot(tester, size, () => race(AgeTheme.build(GameAge.adult), s), 'road_right_$name', act: (t) async {
        s.start();
        await until(t, () => gameOf(t).phase == RunnerPhase.approach);
        gameOf(t).moveTo(1);
        await until(t, () => s.trace.isNotEmpty);
        for (var i = 0; i < 5; i++) {
          await t.pump(const Duration(milliseconds: 50));
        }
      });
    });

    testWidgets('road teen pod sparks $name', (tester) async {
      RunnerGarage.instance.remember(const {'vehicle': 'vehicle_admin_new', 'trail': 'trail_admin_new'});
      final s = GameSession(items: [mcq(0)], settings: const GameSettings(speed: 3));
      await shoot(tester, size, () => race(AgeTheme.build(GameAge.teen), s), 'road_teen_$name', act: (t) async {
        s.start();
        await until(t, () => gameOf(t).gateProgress > 0.55);
      });
    });

    testWidgets('next ayah $name', (tester) async {
      final s = GameSession(items: [nextAyah(0)], sacred: true, settings: GameSettings.fromJson(const {}, sacred: true), seed: 3);
      await shoot(tester, size, () => race(AgeTheme.build(GameAge.adult, calm: true), s), 'next_ayah_$name', act: (t) async {
        s.start();
        await until(t, () => gameOf(t).phase == RunnerPhase.hold);
        gameOf(t).moveTo(2);
        for (var i = 0; i < 10; i++) {
          await t.pump(const Duration(milliseconds: 50));
        }
      });
    });

    testWidgets('identify surah $name', (tester) async {
      final s = GameSession(items: [identifySurah(0)], sacred: true, settings: GameSettings.fromJson(const {}, sacred: true));
      await shoot(tester, size, () => race(AgeTheme.build(GameAge.adult, calm: true), s), 'identify_surah_$name', act: (t) async {
        s.start();
        await until(t, () => gameOf(t).phase == RunnerPhase.hold);
        for (var i = 0; i < 8; i++) {
          await t.pump(const Duration(milliseconds: 50));
        }
      });
    });

    testWidgets('space racer comet $name', (tester) async {
      RunnerGarage.instance.remember(const {'vehicle': 'vehicle_racer', 'trail': 'trail_comet'});
      final s = GameSession(items: [mcq(0)], settings: const GameSettings(speed: 3));
      await shoot(
          tester, size, () => Material(child: AgeThemeScope(theme: AgeTheme.build(GameAge.kids), child: const SpaceRocketTemplate(silent: true).build(s))), 'space_$name',
          act: (t) async {
        s.start();
        final v = t.state<SpaceRocketViewState>(find.byType(SpaceRocketView));
        await until(t, () => v.game.gateProgress > 0.7);
      });
    });

    for (final (band, label) in [('6-9', 'kids'), ('18+', 'adult')]) {
      testWidgets('showroom $label $name', (tester) async {
        await shoot(
          tester,
          name == 'phone' ? const Size(390, 900) : size,
          () => Material(child: showroom(band: band, coins: 100, equipped: const {'hat': 'hat_explorer', 'trail': 'trail_stars'})),
          'showroom_${label}_$name',
          lang: label == 'kids' ? 'ar' : 'en',
          act: (t) async {
            await t.tap(find.byKey(const ValueKey('games.wardrobe.car.next')));
            for (var i = 0; i < 8; i++) {
              await t.pump(const Duration(milliseconds: 100));
            }
            if (label == 'adult') {
              await t.tap(find.byKey(const ValueKey('games.wardrobe.car.next')));
              for (var i = 0; i < 8; i++) {
                await t.pump(const Duration(milliseconds: 100));
              }
            }
          },
        );
      });
    }

    testWidgets('showroom locked teen $name', (tester) async {
      await shoot(
        tester,
        name == 'phone' ? const Size(390, 900) : size,
        () => Material(child: showroom(coins: 12, equipped: const {'vehicle': 'vehicle_racer'})),
        'showroom_locked_$name',
        act: (t) async {
          await t.tap(find.byKey(const ValueKey('games.wardrobe.item.vehicle_gold')), warnIfMissed: false);
          for (var i = 0; i < 8; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
        },
      );
    });
  }
}
