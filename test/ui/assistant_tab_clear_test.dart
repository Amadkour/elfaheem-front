// The floating assistant is a round robot face (owner's order 4.3, D-2230) docked on the END side, AppSpace.sm in from
// the edge. What keeps it out of the way: the band it may sit in (below the app bar, above the bottom bar and the
// primary-button strip), the end side, and the tuck while the person scrolls. This replaces the old edge-tab rule
// ("the drawn face stays inside the gutter") of the paper-exam e2e round 3.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/features/rag/app_assistant.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'layout_harness.dart';

void main() {
  setUp(() {
    AppConfig.lang = 'ar';
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('the docked button is a 56 dp circle, AppSpace.sm in from the edge it docks to', (tester) async {
    for (final left in [true, false]) {
      await tester.pumpWidget(layoutHost(
          Align(alignment: left ? Alignment.centerLeft : Alignment.centerRight, child: AppAssistantEdgeTab(onLeftSide: left, onTap: () {})),
          scale: 1));
      final tab = tester.getRect(find.byType(AppAssistantEdgeTab));
      final face = tester.getRect(find.byKey(const ValueKey('app_assistant.tab_face')));
      expect(face.size, const Size.square(appAssistantBubbleSize));
      expect(left ? face.left - tab.left : tab.right - face.right, AppSpace.sm);
      expect(tab.width, appAssistantTabWidth);
      await tester.pumpWidget(const SizedBox());
    }
  });

  test('the face stays above the bottom bar and the primary-button strip, below the app bar, on a phone', () {
    const screen = Size(390, 844);
    const pad = EdgeInsets.only(top: 24, bottom: 20);
    final (minY, maxY) = appAssistantBand(screen, pad, bottomBar: 64, topClear: kToolbarHeight, bottomClear: appAssistantBottomClear);
    expect(minY, greaterThanOrEqualTo(24 + kToolbarHeight));
    expect(maxY + appAssistantBubbleSize, lessThanOrEqualTo(844 - 64 - appAssistantBottomClear));
  });

  test('scrolling tucks it until about half of the face shows', () {
    const screen = Size(390, 844);
    final shown = appAssistantDockX(screen, EdgeInsets.zero, left: false);
    final tucked = appAssistantDockX(screen, EdgeInsets.zero, left: false, tucked: true);
    final visibleFace = 390 - tucked - AppSpace.sm; // the part of the 56 dp face still on screen
    expect(shown, 390 - appAssistantTabWidth);
    expect(visibleFace, closeTo(appAssistantBubbleSize / 2, 8));
  });
}
