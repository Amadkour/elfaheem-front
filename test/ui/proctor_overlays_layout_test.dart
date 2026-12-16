// The exam hall's sitting overlays (PROCTOR_PLAN B7): no overflow at 320 and 1400 wide, Arabic and English, text at
// 130 %, in every state (the countdown from 10 to 0 with each consequence, the lock screen with each reason and while
// it asks the server, the counted warning, the full-screen ask).
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/proctor/capture_facts.dart';
import 'package:flutter_education_app/features/exams/proctor/capture_info_sheet.dart';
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
  // ── companion K11: the capture indicator, the panel, the phone's drop ──

  for (final phone in [false, true]) {
    for (final known in [true, false]) {
      testWidgets('pill v2: ${phone ? 'your phone' : 'this device'}, capture ${known ? 'known' : 'unknown'}', (tester) async {
        await expectNoLayoutErrors(
          tester,
          () => row(ProctorStatusPill(
            camera: PillSensor.on,
            mic: PillSensor.on,
            cameraFromPhone: phone,
            micFromPhone: phone,
            line: capturePillLine(known: known, photos: true),
            selfView: view,
            onToggle: () {},
            onInfo: () {},
          )),
        );
      });
    }
  }

  testWidgets('pill v2: the phone is only the microphone, no camera dot', (tester) async {
    await expectNoLayoutErrors(
        tester, () => row(ProctorStatusPill(camera: null, mic: PillSensor.reconnecting, micFromPhone: true, line: capturePillLine(known: true, photos: false), onInfo: () {})));
  });

  testWidgets('pill v2: says the source and the promise, and a tap opens the panel', (tester) async {
    AppConfig.lang = 'en';
    var opened = 0;
    await tester.pumpWidget(layoutHost(row(ProctorStatusPill(
      camera: PillSensor.on,
      mic: PillSensor.on,
      cameraFromPhone: true,
      micFromPhone: true,
      line: capturePillLine(known: true, photos: true),
      onInfo: () => opened++,
    ))));
    expect(find.text('your phone'), findsNWidgets(2));
    expect(find.text('No video, no sound · a photo only if cheating is suspected'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('proctor.pill.info')));
    expect(opened, 1);
    expect(ProctorStatusPill.labelOf(camera: PillSensor.on, cameraFromPhone: false), 'Camera on (this device)');
  });

  test('the pill line follows the server\'s facts; an older engine gets a safe generic line', () {
    AppConfig.lang = 'en';
    expect(capturePillLine(known: false, photos: true), 'Tap to see what is kept');
    expect(capturePillLine(known: true, photos: false), 'No video, sound or photo is kept');
    expect(capturePillLine(known: true, photos: true, videoOrAudio: true), 'Tap to see what is kept');
    AppConfig.lang = 'ar';
    expect(capturePillLine(known: true, photos: true), 'لا فيديو ولا صوت · صورة عند الاشتباه فقط');
  });

  const photosOn = CaptureFacts(
    photos: true,
    photoTriggers: ['start', 'looking_away', 'no_face', 'multiple_faces', 'locked'],
    maxPhotos: 20,
    retentionDays: 60,
    viewers: ['exam_managers', 'platform_admins'],
    cameraSource: 'companion',
  );

  for (final f in {'photos on': photosOn, 'photos off': const CaptureFacts(), 'older engine': CaptureFacts.unknown}.entries) {
    testWidgets('capture info sheet: ${f.key}', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => CaptureInfoSheet(facts: f.value, camera: PillSensor.on, mic: PillSensor.reconnecting, cameraFromPhone: true, micFromPhone: true),
      );
    });
  }

  test('the panel\'s promise is built from the facts, never fixed text', () {
    AppConfig.lang = 'en';
    expect(captureInfoLine(photosOn), startsWith('We record no video and no sound.'));
    expect(captureInfoLine(const CaptureFacts()), startsWith('No photo, sound or video is kept'));
    expect(captureInfoLine(CaptureFacts.unknown), CaptureFacts.unknown.message());
  });

  testWidgets('companion lost: waiting, the server countdown, past the grace, ended', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const CompanionLostOverlay(),
          AppSpace.gapXs,
          const CompanionLostOverlay(graceLeft: 8, graceTotal: 20),
          AppSpace.gapXs,
          const CompanionLostOverlay(graceLeft: 0, graceTotal: 20),
          AppSpace.gapXs,
          CompanionLostOverlay(ended: true, onRePair: () {}),
          AppSpace.gapXs,
          CompanionLostOverlay(ended: true, onRePair: () {}, rePairing: true),
        ]),
      ),
    );
  });

  testWidgets('companion lost: the countdown is the server\'s number, the ended bar offers another phone', (tester) async {
    AppConfig.lang = 'en';
    await tester.pumpWidget(layoutHost(const CompanionLostOverlay(graceLeft: 8, graceTotal: 20)));
    expect(find.byKey(const ValueKey('proctor.companion_lost.ring')), findsOneWidget);
    expect(find.textContaining('The drop is noted in 8 seconds'), findsOneWidget);
    expect(find.byKey(const ValueKey('proctor.companion.repair')), findsNothing);
    var tapped = 0;
    await tester.pumpWidget(layoutHost(CompanionLostOverlay(ended: true, onRePair: () => tapped++)));
    await tester.tap(find.byKey(const ValueKey('proctor.companion.repair')));
    expect(tapped, 1);
  });
}
