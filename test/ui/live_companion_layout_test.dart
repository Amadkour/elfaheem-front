import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/live/companion/companion_core.dart';
import 'package:flutter_education_app/features/live/companion/companion_link.dart' show CompanionStage;
import 'package:flutter_education_app/features/live/companion/companion_pair_parts.dart';
import 'package:flutter_education_app/features/live/companion/companion_parts.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/proctor/capture_facts.dart';
import 'package:flutter_education_app/features/live/companion/companion_health.dart';
import 'package:flutter_education_app/features/live/companion/companion_phone_parts.dart';
import 'package:flutter_education_app/features/live/companion/companion_words.dart';
import 'package:flutter_education_app/features/live/live_room.dart' show LiveRoomKind;
import 'package:flutter_education_app/features/live/room/widgets/participant.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _all = {CompanionSource.camera, CompanionSource.microphone, CompanionSource.speaker};

void main() {
  CompanionChooserBody chooser(CompanionStage stage, Set<CompanionSource> sources, {String? qr, bool noPhone = false, String? error}) =>
      CompanionChooserBody(
        stage: stage,
        sources: sources,
        onToggle: (_) {},
        onAsk: () {},
        onCancel: () {},
        onStop: () {},
        qrUrl: qr,
        showQr: qr != null,
        noPhone: noPhone,
        error: error,
      );

  Widget scrollable(Widget w) => SingleChildScrollView(child: w);

  testWidgets('the chooser in every stage fits', (tester) async {
    await expectNoLayoutErrors(tester, () => scrollable(chooser(CompanionStage.idle, {CompanionSource.microphone})));
    await expectNoLayoutErrors(tester, () => scrollable(chooser(CompanionStage.ringing, _all, qr: 'https://alfheemacademy.com/s/companion/abcdefgh')));
    await expectNoLayoutErrors(tester, () => scrollable(chooser(CompanionStage.ringing, _all, noPhone: true, qr: 'https://alfheemacademy.com/s/companion/abcdefgh')));
    await expectNoLayoutErrors(tester, () => scrollable(chooser(CompanionStage.active, _all, error: 'That did not work.')));
  });

  testWidgets('the phone prompt fits', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => CompanionIncomingLayout(
        sources: _all,
        secondsLeft: 118,
        originLabel: 'Chrome on Windows',
        roomTitle: 'A long meeting title that wraps on a small phone screen and keeps going',
        note: 'Your phone will ask to use its camera or microphone.',
        onAccept: () {},
        onDecline: () {},
      ),
    );
  });

  testWidgets('the phone screen fits, connecting, connected, camera off', (tester) async {
    for (final state in CompanionPhoneState.values) {
      await expectNoLayoutErrors(
        tester,
        () => CompanionPhoneLayout(
          state: state,
          originLabel: 'Chrome on Windows',
          sources: _all,
          micOn: state != CompanionPhoneState.connecting,
          camOn: state == CompanionPhoneState.connected,
          speakerOn: true,
          preview: const ColoredBox(color: Colors.black),
          notice: state == CompanionPhoneState.reconnecting ? 'Camera paused: the app is in the background.' : null,
          onLeave: () {},
          onToggleMic: () {},
          onToggleCam: () {},
          onFlip: () {},
          onToggleSpeaker: () {},
        ),
      );
    }
  });

  testWidgets('the pre-join row fits with and without a choice', (tester) async {
    await expectNoLayoutErrors(tester, () => Align(alignment: Alignment.topCenter, child: PreJoinPhoneRow(selected: const {}, onTap: () {})));
    await expectNoLayoutErrors(tester, () => Align(alignment: Alignment.topCenter, child: PreJoinPhoneRow(selected: _all, onTap: () {})));
  });

  // ── K8: the phone page v2 and the guest page ──

  const facts = CaptureFacts(
    photos: true,
    photoTriggers: ['start', 'looking_away', 'no_face', 'multiple_faces', 'locked'],
    maxPhotos: 20,
    retentionDays: 60,
    viewers: ['exam_managers', 'platform_admins'],
    cameraSource: 'companion',
  );

  Widget frame(CompanionPhoneState state, {bool dimmed = false, bool exam = true, CompanionLinkLevel link = CompanionLinkLevel.good}) =>
      CompanionPhoneFrame(
        dimmed: dimmed,
        healthy: link == CompanionLinkLevel.good,
        onWake: () {},
        hint: exam ? 'Place the phone beside the screen so your face shows' : null,
        chip: CompanionCaptureChip(
          state: companionCaptureState(hasCam: true, camOn: true, hasMic: true, micOn: state == CompanionPhoneState.connected),
          line: companionCaptureLine(isExam: exam, facts: facts),
          onTap: () {},
        ),
        ticks: CompanionPhoneTicks(camera: true, mic: state == CompanionPhoneState.connected, link: link),
        body: CompanionPhoneLayout(
          state: state,
          originLabel: 'Chrome on Windows',
          sources: const {CompanionSource.camera, CompanionSource.microphone},
          micOn: true,
          camOn: true,
          speakerOn: false,
          preview: const ColoredBox(color: Colors.black),
          notice: state == CompanionPhoneState.reconnecting ? 'Keep this page open and the screen on.' : null,
          onLeave: () {},
          onToggleMic: () {},
          onToggleCam: () {},
          onFlip: () {},
        ),
      );

  testWidgets('the phone page v2 fits: chip, ticks, every state, the dim screen', (tester) async {
    for (final state in CompanionPhoneState.values) {
      await expectNoLayoutErrors(tester, () => frame(state, link: state == CompanionPhoneState.connected ? CompanionLinkLevel.good : CompanionLinkLevel.reconnecting));
    }
    await expectNoLayoutErrors(tester, () => frame(CompanionPhoneState.connected, exam: false, link: CompanionLinkLevel.weak));
    await expectNoLayoutErrors(tester, () => frame(CompanionPhoneState.connected, dimmed: true));
  });

  testWidgets('the capture chip says what is on, from the frozen settings', (tester) async {
    final lang = AppConfig.lang;
    addTearDown(() => AppConfig.lang = lang);
    AppConfig.lang = 'en';
    expect(companionCaptureState(hasCam: true, camOn: true, hasMic: true, micOn: true), 'Camera on · Mic on');
    expect(companionCaptureState(hasCam: true, camOn: false, hasMic: false, micOn: false), 'Camera off');
    expect(companionCaptureLine(isExam: true, facts: facts), contains('One photo is kept at the start'));
    expect(companionCaptureLine(isExam: true, facts: const CaptureFacts()), startsWith('No photo, sound or video'));
    expect(companionCaptureLine(isExam: false, recording: true), 'This meeting is being recorded now.');
  });

  testWidgets('the capture panel fits, exam and meeting', (tester) async {
    await expectNoLayoutErrors(tester, () => const SingleChildScrollView(child: CompanionCapturePanel(isExam: true, facts: facts)));
    await expectNoLayoutErrors(tester, () => const SingleChildScrollView(child: CompanionCapturePanel(isExam: true)));
    await expectNoLayoutErrors(tester, () => const SingleChildScrollView(child: CompanionCapturePanel(isExam: false, recording: true)));
  });

  testWidgets('the end fits, with its reason', (tester) async {
    await expectNoLayoutErrors(tester, () => const CompanionPhoneEndedView(text: 'The exam ended. You can close this page'));
    await expectNoLayoutErrors(tester, () => const CompanionPhoneEndedView(text: 'The number did not match, the link ended', error: true));
  });

  testWidgets('the guest page fits in every step', (tester) async {
    final code = TextEditingController(text: '6042');
    addTearDown(code.dispose);
    for (final step in CompanionGuestStep.values) {
      await expectNoLayoutErrors(
        tester,
        () => CompanionGuestView(
          step: step,
          codeController: code,
          onSubmitCode: () {},
          onRetry: () {},
          onCancel: step == CompanionGuestStep.matching ? () {} : null,
          matchCode: '47',
          originLabel: 'Chrome on Windows',
          secondsLeft: 54,
          error: step == CompanionGuestStep.failed ? 'Another device scanned this code, make a new one' : null,
          codeError: step == CompanionGuestStep.code ? 'Type 6 digits' : null,
        ),
      );
    }
  });

  testWidgets('K9: the pairing sheet when the phone is lost and when the link ended', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => scrollable(PairSheetBody(
        state: PairState.lost,
        lostDetail: pairLostGiveBackLine(false),
        onNewLink: () {},
        onStop: () {},
      )),
      act: (t) async {
        expect(find.byKey(const ValueKey('companion.pair.lost_detail')), findsOneWidget);
        expect(find.byKey(const ValueKey('companion.pair.another')), findsOneWidget);
        expect(find.byKey(const ValueKey('companion.pair.stop')), findsOneWidget);
      },
    );
    await expectNoLayoutErrors(
      tester,
      () => scrollable(PairSheetBody(state: PairState.lost, lostDetail: pairLostGiveBackLine(true), onNewLink: () {})),
    );
    await expectNoLayoutErrors(
      tester,
      () => scrollable(PairSheetBody(state: PairState.ended, endReason: companionEndReasonText('mismatch'), onNewLink: () {})),
      act: (t) async {
        expect(find.text(companionEndReasonText('mismatch')), findsOneWidget);
        expect(find.byKey(const ValueKey('companion.pair.new')), findsOneWidget);
      },
    );
  });

  testWidgets('K9: "What do we record?" follows the room: live only, or recording now', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => scrollable(CapturePanelBody(
        camOn: true,
        micOn: true,
        camFromPhone: true,
        line: captureMeetingLine(recording: false, kind: LiveRoomKind.meeting),
      )),
      act: (t) async {
        expect(find.text(captureMeetingLine(recording: false, kind: LiveRoomKind.meeting)), findsOneWidget);
        expect(find.byKey(const ValueKey('capture.camera')), findsOneWidget);
      },
    );
    await expectNoLayoutErrors(
      tester,
      () => scrollable(CapturePanelBody(camOn: false, micOn: true, line: captureMeetingLine(recording: true, kind: LiveRoomKind.meeting))),
      act: (t) async => expect(find.textContaining(captureMeetingLine(recording: true, kind: LiveRoomKind.meeting)), findsOneWidget),
    );
    await expectNoLayoutErrors(
      tester,
      () => scrollable(CapturePanelBody(camOn: true, micOn: false, line: captureExamLine(photos: true))),
    );
  });

  test('K9: the capture words say only what is on, and never the same line for recording and not', () {
    expect(captureChipText(cam: true, mic: false).contains('·'), isFalse);
    expect(captureChipText(cam: true, mic: true).contains('·'), isTrue);
    expect(captureMeetingLine(recording: true, kind: LiveRoomKind.meeting), isNot(captureMeetingLine(recording: false)));
    expect(captureExamLine(photos: true), isNot(captureExamLine(photos: false)));
  });

  testWidgets('K9: a tile fed by the phone carries the phone mark at every size', (tester) async {
    for (final size in const [Size(90, 90), Size(150, 100), Size(400, 300)]) {
      await expectNoLayoutErrors(
        tester,
        () => Center(
          child: SizedBox.fromSize(
            size: size,
            child: const ParticipantTileLayout(name: 'سارة أحمد محمد', camOn: false, phoneCam: true, phoneMic: true),
          ),
        ),
        act: (t) async => expect(find.byKey(const ValueKey('participant.phone_mark')), findsOneWidget),
      );
    }
    await expectNoLayoutErrors(
      tester,
      () => const Center(child: SizedBox(width: 300, height: 200, child: ParticipantTileLayout(name: 'Sara'))),
      act: (t) async => expect(find.byKey(const ValueKey('participant.phone_mark')), findsNothing),
    );
  });
}
