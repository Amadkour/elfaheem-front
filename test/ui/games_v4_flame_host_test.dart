// FlameHost (Games v4 T11): no layout errors at every size / language, pauses with the app lifecycle, and tilt is
// empty off-device.
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/games/core/flame_host.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

class _Counted extends FlameGame {
  int resumed = 0;

  @override
  void resumeEngine() {
    super.resumeEngine();
    resumed++;
  }
}

void main() {
  testWidgets('FlameHost has no layout errors', (tester) async {
    await expectNoLayoutErrors(tester, () => FlameHost(game: FlameGame(), semanticLabel: 'Game'));
  });

  testWidgets('FlameHost pauses when the app is backgrounded and resumes', (tester) async {
    final game = FlameGame();
    await tester.pumpWidget(layoutHost(FlameHost(game: game, semanticLabel: 'Game')));
    await tester.pump();
    expect(game.paused, isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(game.paused, isTrue);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(game.paused, isFalse);
  });

  testWidgets('an answer does not resume a game that runs; a pause does (the games draw their images again then)', (tester) async {
    final game = _Counted(), s = GameSession(items: const []);
    await tester.pumpWidget(layoutHost(FlameHost(game: game, session: s, semanticLabel: 'Game')));
    s.start();
    await tester.pump();
    final at = game.resumed;
    s.hide({1}); // any news of the session
    expect(game.resumed, at);
    s.pause();
    expect(game.paused, isTrue);
    s.resume();
    expect((game.paused, game.resumed), (false, at + 1));
    await tester.pumpWidget(const SizedBox());
    s.dispose();
  });

  testWidgets('FlameHost reports Reduce motion', (tester) async {
    final seen = <bool>[];
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: layoutHost(FlameHost(game: FlameGame(), semanticLabel: 'Game', onReduceMotion: seen.add)),
    ));
    await tester.pump();
    expect(seen, [true]);
  });

  test('tiltStream is empty on desktop', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(await tiltStream().toList(), isEmpty);
  });
}
