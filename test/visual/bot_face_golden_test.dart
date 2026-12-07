// Review render of the robot face, compared by eye: flutter test test/visual/bot_face_golden_test.dart --update-goldens
// → test/visual/goldens/bot_face_<light|dark>.png. Cells, left to right, top to bottom:
//   mix 90/10 · 50/50 · 10/90 · gaze left · gaze right · gaze up · gaze down · wink · blink · still BotFace (avatar)
//   · the docked button at 56 dp on a card · the LIVE face under Reduce motion (50/50, no wink).
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/features/rag/app_assistant.dart';
import 'package:flutter_education_app/features/rag/chat/bot_face.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/layout_harness.dart';

class _Cell extends StatelessWidget {
  const _Cell(this.pose, {this.size = 120});
  final BotPose pose;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: BotFacePainter(a: c.kit.botA, b: c.kit.botB, ring: c.onHero, ink: c.textDark, pose: pose),
      ),
    );
  }
}

void main() {
  setUp(() {
    AppConfig.lang = 'ar';
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('robot face poses', (tester) async {
    tester.view.physicalSize = const Size(800, 520);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    const d = 2.6;
    final cells = <Widget>[
      _Cell(BotPose(mix: .9)),
      _Cell(BotPose(mix: .5)),
      _Cell(BotPose(mix: .1)),
      _Cell(BotPose(gaze: const Offset(-d, 0))),
      _Cell(BotPose(gaze: const Offset(d, 0))),
      _Cell(BotPose(gaze: const Offset(0, -2.8))),
      _Cell(BotPose(gaze: const Offset(0, 2.8))),
      _Cell(BotPose()..set(wink: true, gaze: const Offset(d, 0))),
      _Cell(BotPose()..set(blink: true)),
      const BotFace(size: 120),
      Center(
        child: Container(
          width: 120,
          height: 120,
          color: Colors.white,
          alignment: Alignment.center,
          child: const AppAssistantEdgeTab(onLeftSide: false, onTap: _noop),
        ),
      ),
      const MediaQuery(data: MediaQueryData(disableAnimations: true), child: LiveBotFace(size: 120)),
    ];
    await tester.pumpWidget(layoutHost(
      RepaintBoundary(
        key: const ValueKey('shot'),
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.all(8),
          child: Wrap(spacing: 8, runSpacing: 8, children: [for (final c in cells) SizedBox.square(dimension: 130, child: Center(child: c))]),
        ),
      ),
      scale: 1,
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byKey(const ValueKey('shot')), matchesGoldenFile('goldens/bot_face_light.png'));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}

void _noop() {}
