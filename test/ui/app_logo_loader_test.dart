// The logo loader: no layout error at any size / language, a label for the screen reader, still under Reduce
// motion, and the pen's loop (whole mark at the rest frame, empty only at the wrap).
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_logo_loader.dart';
import 'package:flutter_education_app/design/app_logo_mark.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

void main() {
  testWidgets('every size, in a row and alone', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => Column(children: [
        for (final s in AppLogoLoaderSize.values) AppLogoLoader(size: s),
        const Row(children: [AppLogoLoader(size: AppLogoLoaderSize.small), Expanded(child: Text('Loading the course'))]),
        const Expanded(child: Center(child: AppLogoLoader())),
      ]),
      frames: 8,
    );
  });

  testWidgets('says "Loading" and stands still as the whole mark under Reduce motion', (tester) async {
    await tester.pumpWidget(layoutHost(
      const MediaQuery(data: MediaQueryData(disableAnimations: true), child: Center(child: AppLogoLoader())),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.bySemanticsLabel('ds_loading'.tr), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
    final paint = tester.widget<CustomPaint>(
        find.descendant(of: find.byType(AppLogoLoader), matching: find.byType(CustomPaint)));
    final p = paint.painter! as AppLogoPainter;
    expect(p.head, 1);
    expect(p.tail, 0);
    await tester.pumpWidget(const SizedBox());
  });

  test('the loop: writes, rests whole, wipes', () {
    expect(AppLogoLoader.frameAt(0).head, 0);
    final rest = AppLogoLoader.frameAt(AppLogoLoader.whole);
    expect(rest.head, 1);
    expect(rest.tail, 0);
    final wiping = AppLogoLoader.frameAt(0.85);
    expect(wiping.head, 1);
    expect(wiping.tail, inExclusiveRange(0, 1));
    expect(AppLogoLoader.frameAt(1.25).head, AppLogoLoader.frameAt(0.25).head);
    expect(AppLogoLoader.period.inMilliseconds, inInclusiveRange(1000, 1600));
  });
}
