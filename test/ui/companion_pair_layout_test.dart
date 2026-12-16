import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/live/companion/companion_pair_parts.dart';
import 'package:flutter_education_app/features/live/companion/device_choice_parts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

void main() {
  Widget scroll(Widget w) => SingleChildScrollView(child: w);

  testWidgets('the choice card fits in every shape', (tester) async {
    for (final (cam, mic) in [(true, false), (false, true), (true, true)]) {
      await expectNoLayoutErrors(tester, () => scroll(MissingDeviceChoiceCard(cameraMissing: cam, micMissing: mic, onUsePhone: () {}, onOpenOnPhone: () {})));
    }
    await expectNoLayoutErrors(tester, () => scroll(MissingDeviceChoiceCard(cameraMissing: true, micMissing: true, onUsePhone: () {}, exam: false)));
    await expectNoLayoutErrors(tester, () => scroll(MissingDeviceChoiceCard(cameraMissing: true, micMissing: false, onOpenOnPhone: () {})));
  });

  testWidgets('the pairing sheet fits in every state', (tester) async {
    const url = 'https://alfheemacademy.com/s/companion/abcdefgh';
    for (final state in PairState.values) {
      await expectNoLayoutErrors(
        tester,
        () => scroll(PairSheetBody(
          state: state,
          qrUrl: url,
          code: '123456',
          phoneLabel: 'Safari on a very long phone name · iPhone',
          choices: const ['17', '42', '85'],
          onPick: (_) {},
          onRing: () {},
          onNewLink: () {},
          onCancel: () {},
          onStop: () {},
          error: state == PairState.waiting ? 'That did not work. Try again.' : null,
          endReason: 'The phone stayed disconnected too long, the link ended',
        )),
      );
    }
    await expectNoLayoutErrors(tester, () => scroll(const PairSheetBody(state: PairState.waiting, handoff: true)));
  });

  testWidgets('the code says it renews by itself and counts down to it', (tester) async {
    final at = DateTime.now().add(const Duration(seconds: 100));
    await expectNoLayoutErrors(
      tester,
      () => scroll(PairSheetBody(
        state: PairState.waiting,
        qrUrl: 'https://alfheemacademy.com/app-test/s/companion/abcdefgh',
        code: '123456',
        address: 'alfheemacademy.com/app-test/k',
        codeExpiresAt: at,
        onRing: () {},
        onCancel: () {},
      )),
    );
    await tester.pumpWidget(layoutHost(scroll(PairSheetBody(state: PairState.waiting, code: '123456', address: 'alfheemacademy.com/app-test/k', codeExpiresAt: at))));
    expect(find.byKey(const ValueKey('companion.pair.renew')), findsOneWidget);
    expect(find.textContaining('alfheemacademy.com/app-test/k'), findsOneWidget);
    expect(find.textContaining('1:3'), findsOneWidget, reason: 'about 1:39 left');
    await tester.pump(const Duration(seconds: 2));
    // no end time known: the line still says it renews
    await tester.pumpWidget(layoutHost(scroll(const PairSheetBody(state: PairState.waiting, code: '123456'))));
    expect(find.byKey(const ValueKey('companion.pair.renew')), findsOneWidget);
    expect(find.textContaining('alfheemacademy.com/k'), findsOneWidget);
    // once a phone scanned the line goes away
    await tester.pumpWidget(layoutHost(scroll(const PairSheetBody(state: PairState.scanned, code: '123456', choices: ['1', '2', '3']))));
    expect(find.byKey(const ValueKey('companion.pair.renew')), findsNothing);
  });
}
