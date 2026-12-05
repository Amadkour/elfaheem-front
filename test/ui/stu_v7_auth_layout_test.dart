// The v7 sign-in pieces: the wide hero panel with its floating cards, and the approval page's step path, at
// 320x640 and 1400x900, Arabic and English, text x1.3 (layout_harness.dart).
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/auth/account_approval_page.dart';
import 'package:flutter_education_app/features/auth/auth_shell.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _long = 'مراجعة شاملة لمقرر هياكل البيانات والخوارزميات المتقدمة Full review of Advanced Data Structures';

void main() {
  testWidgets('login: the wide hero panel with the three floating cards', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => const AuthHeroPanelBody(kicker: 'حيّاك الله', title: 'دروسك تنتظرك', squiggle: 'دروسك', subtitle: _long),
    );
  });

  testWidgets('approval: the step path (done, now, warn, soon) with long titles', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => ListView(padding: const EdgeInsets.all(16), children: const [
        ApprovalStep(title: _long, state: ApprovalStepState.done),
        ApprovalStep(title: _long, subtitle: _long, state: ApprovalStepState.now),
        ApprovalStep(title: 'Fix', subtitle: 'Now', state: ApprovalStepState.warn),
        ApprovalStep(title: _long, subtitle: 'قريب', last: true),
      ]),
    );
  });
}
