// Admin "Live performance" page body (D-089, LiveSettingsView): at 320x640 and 1400x900, Arabic + English,
// textScaler 1.3 — the recommended set, a far-from-recommended draft with unsaved changes (client recording, so the
// engine cards are disabled), and a tap on a choice card / a segment / a switch.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppPicker;
import 'package:flutter_education_app/features/admin/live_settings/live_settings_page.dart';
import 'package:flutter_education_app/features/admin/live_settings/live_settings_draft.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const far = LiveSettingsDraft(
  videoCodec: 'vp9',
  weakNetwork: 'audio_first',
  cameraMaxHost: '360p',
  cameraMaxParticipant: '540p',
  cameraFps: 30,
  screenFpsMax: 30,
  screenBitrateKbps: 6000,
  audioDtx: false,
  audioRed: false,
  participantsCameraDefaultOff: false,
  pauseHiddenVideo: false,
  recordingMode: 'client',
  serverRecordingEngine: 'media',
  serverRecordingTiers: 'all',
);

const _rules = [
  LiveRule(titleAr: 'مدة الحصة', titleEn: 'Length', valueAr: '50 دقيقة', valueEn: '50 minutes', helpAr: 'لا يغيّرها المعلم', helpEn: 'The teacher cannot change it'),
  LiveRule(titleAr: 'حجم المجموعة', titleEn: 'Group size', valueAr: 'من 5 إلى 10 طلاب', valueEn: '5 to 10 students'),
];

void main() {
  testWidgets('a server with the newer settings and the fixed rules', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => LiveSettingsView(
        draft: LiveSettingsDraft.recommended.copyWith(screenMax: '1080p', audioKbps: 32, noiseSuppression: true),
        saved: LiveSettingsDraft.recommended,
        rules: _rules,
        onChanged: (_) {},
        onSave: () {},
      ),
    );
  });

  testWidgets('recommended, nothing to save', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => LiveSettingsView(
        draft: LiveSettingsDraft.recommended,
        saved: LiveSettingsDraft.recommended,
        envRecordingMode: 'client',
        onChanged: (_) {},
        onSave: () {},
      ),
    );
  });

  testWidgets('far from recommended, unsaved, saving', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => LiveSettingsView(
        draft: far,
        saved: LiveSettingsDraft.recommended,
        stored: const {'recording_mode'},
        saving: true,
        onChanged: (_) {},
        onSave: () {},
        onDiscard: () {},
      ),
    );
  });

  testWidgets('choices change the draft', (tester) async {
    var draft = LiveSettingsDraft.recommended;
    await expectNoLayoutErrors(
      tester,
      () {
        draft = LiveSettingsDraft.recommended; // every size / language starts from the recommended set
        return StatefulBuilder(
          builder: (context, set) => LiveSettingsView(
            draft: draft,
            saved: LiveSettingsDraft.recommended,
            onChanged: (d) => set(() => draft = d),
            onSave: () {},
            onDiscard: () => set(() => draft = LiveSettingsDraft.recommended),
          ),
        );
      },
      act: (tester) async {
        await tester.ensureVisible(find.byKey(const ValueKey('live.codec.h264'), skipOffstage: false));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('live.codec.h264')));
        await tester.pump();
        tester.widget<AppPicker<int>>(find.byKey(const ValueKey('live.cam_fps'), skipOffstage: false)).onChanged(30);
        await tester.pump();
        // the host's own rate (D-1643)
        tester.widget<AppPicker<int>>(find.byKey(const ValueKey('live.cam_fps_host'), skipOffstage: false)).onChanged(24);
        await tester.pump();
      },
    );
    expect(draft.videoCodec, 'h264');
    expect(draft.cameraFps, 30);
    expect(draft.cameraFpsHost, 24);
  });
}
