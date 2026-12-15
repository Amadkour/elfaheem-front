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
    const url = 'https://nextbrain.site/s/companion/abcdefgh';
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
}
