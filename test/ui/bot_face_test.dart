// The robot face (4.3): both pupils always move together, ONE shared pointer route for any number of faces, Reduce
// motion stops the gradient and every timer, a wink ends after 650 ms.
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/rag/chat/bot_face.dart';
import 'package:flutter_education_app/features/rag/chat/bot_gaze.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

LiveBotFaceState _state(WidgetTester t) => t.state<LiveBotFaceState>(find.byType(LiveBotFace).first);

void main() {
  setUp(() => AppConfig.lang = 'ar');

  test('botGazeOffset: one offset for both pupils, toward the pointer, capped at (2.6, 2.8)', () {
    const c = Offset(100, 100);
    expect(botGazeOffset(c, c), Offset.zero);
    final right = botGazeOffset(c, const Offset(1000, 100));
    expect(right.dx, closeTo(2.6, 1e-9));
    expect(right.dy, closeTo(0, 1e-9));
    final up = botGazeOffset(c, const Offset(100, -900));
    expect(up.dy, closeTo(-2.8, 1e-9));
    final left = botGazeOffset(c, const Offset(-900, 100));
    expect(left.dx, closeTo(-2.6, 1e-9));
    final down = botGazeOffset(c, const Offset(100, 1100));
    expect(down.dy, closeTo(2.8, 1e-9));
    // near: scaled by distance / 160
    expect(botGazeOffset(c, const Offset(180, 100)).dx, closeTo(2.6 * .5, 1e-9));
  });

  testWidgets('BotGaze adds one global route for N faces and removes it after the last dispose', (tester) async {
    expect(BotGaze.instance.users, 0);
    await tester.pumpWidget(layoutHost(const Column(children: [LiveBotFace(), LiveBotFace(), LiveBotFace()]), scale: 1));
    expect(BotGaze.instance.users, 3);
    await tester.pumpWidget(layoutHost(const LiveBotFace(), scale: 1));
    expect(BotGaze.instance.users, 1);
    await tester.pumpWidget(const SizedBox());
    expect(BotGaze.instance.users, 0);
  });

  testWidgets('both pupils get the same offset and follow the pointer', (tester) async {
    await tester.pumpWidget(layoutHost(const Center(child: LiveBotFace()), scale: 1));
    final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await g.addPointer(location: Offset.zero);
    addTearDown(g.removePointer);
    final centre = tester.getCenter(find.byType(LiveBotFace));
    await g.moveTo(centre + const Offset(200, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(_state(tester).pose.gaze.dx, closeTo(2.6, .05));
    expect(_state(tester).pose.gaze.dy.abs(), lessThan(.05));
    await g.moveTo(centre + const Offset(0, -200));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(_state(tester).pose.gaze.dy, closeTo(-2.8, .05));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('hover winks and the wink ends after 650 ms', (tester) async {
    await tester.pumpWidget(layoutHost(const Center(child: LiveBotFace()), scale: 1));
    final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await g.addPointer(location: const Offset(5, 5));
    addTearDown(g.removePointer);
    expect(_state(tester).pose.wink, isFalse);
    await g.moveTo(tester.getCenter(find.byType(LiveBotFace)));
    await tester.pump();
    expect(_state(tester).pose.wink, isTrue);
    await tester.pump(const Duration(milliseconds: 600));
    expect(_state(tester).pose.wink, isTrue);
    await tester.pump(const Duration(milliseconds: 100));
    expect(_state(tester).pose.wink, isFalse);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the colour mix moves between .1 and .9', (tester) async {
    await tester.pumpWidget(layoutHost(const Center(child: LiveBotFace()), scale: 1));
    final seen = <double>[];
    for (var i = 0; i < 17; i++) {
      await tester.pump(const Duration(seconds: 1));
      seen.add(_state(tester).pose.mix);
    }
    expect(seen.reduce((a, b) => a < b ? a : b), lessThan(.2));
    expect(seen.reduce((a, b) => a > b ? a : b), greaterThan(.8));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Reduce motion: mix rests at .5, no wink, no timer left pending', (tester) async {
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: layoutHost(const Center(child: LiveBotFace()), scale: 1),
    ));
    await tester.pump(const Duration(seconds: 10));
    expect(_state(tester).pose.mix, closeTo(.5, 1e-9));
    _state(tester).wink();
    expect(_state(tester).pose.wink, isFalse);
    await tester.pumpWidget(const SizedBox());
    // no pending timers: the test would fail on teardown
  });

  testWidgets('layout: still and live faces, both languages, no overflow', (tester) async {
    await expectNoLayoutErrors(tester, () => const Center(child: BotFace()));
    await expectNoLayoutErrors(tester, () => const Center(child: LiveBotFace()));
  });

  test('the painter draws without throwing in every pose', () {
    final pose = BotPose();
    final p = BotFacePainter(a: const Color(0xFF0A7EA4), b: const Color(0xFFFF9F5A), ring: Colors.white, ink: Colors.black, pose: pose);
    for (final (w, b) in [(false, false), (true, false), (false, true)]) {
      pose.set(wink: w, blink: b, gaze: const Offset(2.6, -2.8), mix: .9);
      final rec = ui.PictureRecorder();
      p.paint(Canvas(rec), const Size(56, 56));
      rec.endRecording().dispose();
    }
  });
}
