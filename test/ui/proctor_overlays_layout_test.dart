// The exam hall's sitting overlays (PROCTOR_PLAN B7): no overflow at 320 and 1400 wide, Arabic and English, text at
// 130 %, in every state (the countdown from 10 to 0 with each consequence, the lock screen with each reason and while
// it asks the server, the counted warning, the full-screen ask).
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_overlays.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_words.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

void main() {
  for (final c in ProctorConsequence.values) {
    for (final n in [10, 7, 2, 1, 0]) {
      testWidgets('leave warning: $n s, ${c.name}', (tester) async {
        await expectNoLayoutErrors(tester, () => LeaveWarningOverlay(seconds: n, total: 10, consequence: c, onReturn: () {}));
      });
    }
  }

  testWidgets('leave warning: a long allowance, no return button', (tester) async {
    await expectNoLayoutErrors(tester, () => const LeaveWarningOverlay(seconds: 58, total: 60));
  });

  final reasons = <String, String?>{
    'leave': 'leave_timeout',
    'one rule': 'policy:looking_away',
    'three rules': 'policy:looking_away,multiple_faces,other_voice',
    'no reason': null,
  };
  for (final e in reasons.entries) {
    testWidgets('lock screen: ${e.key}', (tester) async {
      await expectNoLayoutErrors(tester, () => ExamLockedScreen(reason: proctorLockReasonText(e.value), onLeave: () {}));
    });
  }

  testWidgets('lock screen: asking the server', (tester) async {
    await expectNoLayoutErrors(tester, () => const ExamLockedScreen(checking: true));
  });

  testWidgets('counted warning banners', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ProctorWarnBanner(category: 'looking_away', count: 1, max: 2, onClose: () {}),
          const SizedBox(height: 8),
          const ProctorWarnBanner(category: 'other_voice', count: 2, max: 2, consequence: ProctorConsequence.flag),
          const SizedBox(height: 8),
          ProctorWarnBanner(category: 'copy_paste', count: 11, max: 12, consequence: ProctorConsequence.warn, onClose: () {}),
        ]),
      ),
    );
  });

  testWidgets('full-screen ask', (tester) async {
    await expectNoLayoutErrors(tester, () => Padding(padding: const EdgeInsets.all(16), child: FullscreenAskBar(onEnter: () {})));
  });

  test('the overlay words and the hall rules exist in both languages', () {
    for (final lang in ['ar', 'en']) {
      AppConfig.lang = lang;
      for (final k in kProctorOverlayWords.keys) {
        expect(pxw(k), isNot(k));
      }
      expect(proctorHallRules(ProctorBrief.none), isEmpty);
      expect(proctorHallRules(const ProctorBrief(deviceCheck: true, camera: true, mic: true, fullscreen: true)), hasLength(5));
      expect(proctorHallRules(const ProctorBrief(fullscreen: true)), hasLength(2));
    }
  });

  // ── C4: the camera during the sitting ──
  const view = ColoredBox(color: Color(0xFF14565F), child: SizedBox.expand());

  Widget row(Widget pill) => Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Align(alignment: AlignmentDirectional.centerEnd, child: pill),
      );

  for (final cam in PillSensor.values) {
    for (final open in [true, false]) {
      testWidgets('status pill: camera ${cam.name}, ${open ? 'expanded' : 'collapsed'}', (tester) async {
        await expectNoLayoutErrors(
          tester,
          () => row(ProctorStatusPill(camera: cam, mic: PillSensor.on, selfView: cam == PillSensor.lost ? null : view, expanded: open, onToggle: () {})),
        );
      });
    }
  }

  testWidgets('status pill: no microphone, no self view yet', (tester) async {
    await expectNoLayoutErrors(tester, () => row(const ProctorStatusPill(camera: PillSensor.starting)));
  });

  testWidgets('status pill: the student can collapse the picture, never switch the camera off', (tester) async {
    var open = true;
    await tester.pumpWidget(layoutHost(StatefulBuilder(
      builder: (context, set) => row(ProctorStatusPill(camera: PillSensor.on, selfView: view, expanded: open, onToggle: () => set(() => open = !open))),
    )));
    expect(find.byKey(const ValueKey('proctor.pill.view')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('proctor.pill.toggle')));
    await tester.pump();
    expect(find.byKey(const ValueKey('proctor.pill.view')), findsNothing);
    expect(find.byKey(const ValueKey('proctor.pill')), findsOneWidget, reason: 'the dots stay');
    await tester.tap(find.byKey(const ValueKey('proctor.pill.toggle')));
    await tester.pump();
    expect(find.byKey(const ValueKey('proctor.pill.view')), findsOneWidget);
  });

  for (final cat in ['looking_away', 'no_face', 'multiple_faces', 'camera_off']) {
    testWidgets('look-away warning: $cat', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            LookAwayWarning(category: cat, count: 1, max: 2, onClose: () {}),
            AppSpace.gapXs,
            LookAwayWarning(category: cat, count: 2, max: 2, consequence: ProctorConsequence.flag),
            AppSpace.gapXs,
            LookAwayWarning(category: cat, count: 11, max: 12, consequence: ProctorConsequence.warn, onClose: () {}),
          ]),
        ),
      );
    });
  }

  test('the look-away warning says «انظر إلى الشاشة — تنبيه 1 من 2»', () {
    AppConfig.lang = 'ar';
    expect('${faceWarnTitle('looking_away')} — ${faceWarnCountText(1, 2)}', 'انظر إلى الشاشة — تنبيه ${countText(1, ar1: '{n}', arFew: '{n}', en1: '{n}', en: '{n}')} من ${countText(2, ar1: '{n}', arFew: '{n}', en1: '{n}', en: '{n}')}');
    AppConfig.lang = 'en';
    expect('${faceWarnTitle('looking_away')} — ${faceWarnCountText(1, 2)}', 'Look at the screen — Warning 1 of 2');
  });

  testWidgets('camera lost: retry, retrying, no retry', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CameraLostOverlay(onRetry: () {}),
          AppSpace.gapXs,
          CameraLostOverlay(onRetry: () {}, retrying: true),
          AppSpace.gapXs,
          const CameraLostOverlay(),
        ]),
      ),
    );
  });
}
