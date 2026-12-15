import 'package:flutter_education_app/core/share/app_links.dart';
import 'package:flutter_education_app/features/live/companion/companion_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  _v2();
  group('identities (D-520)', () {
    test('a companion belongs to its person', () {
      expect(isCompanionIdentity('companion:meet_12'), isTrue);
      expect(isCompanionIdentity('student_12'), isFalse);
      expect(companionPrimaryOf('companion:student_3'), 'student_3');
      expect(companionPrimaryOf('guest:abc'), isNull);
      expect(companionIdentityFor('meet_12'), 'companion:meet_12');
    });

    test('the roster has no phones, each phone is found by its person', () {
      final ids = ['meet_1', 'companion:meet_1', 'meet_2'];
      expect(withoutCompanions(ids, (s) => s), ['meet_1', 'meet_2']);
      expect(companionsByPrimary(ids, (s) => s), {'meet_1': 'companion:meet_1'});
    });
  });

  group('wire', () {
    test('a request parses, sources in any shape', () {
      final r = CompanionRequest.fromJson({
        'id': 7,
        'status': 'pending',
        'kind': 'meeting',
        'ref_id': 9,
        'sources': 'camera,speaker',
        'origin_label': 'Chrome on Windows',
        'expires_in': 95,
        'pushed': false,
      });
      expect(r.pending, isTrue);
      expect(r.sources, {CompanionSource.camera, CompanionSource.speaker});
      expect(r.pushed, isFalse);
      expect(r.ref.isMeeting, isTrue);
      expect(CompanionSource.parseAll(['microphone', 'nope']), {CompanionSource.microphone});
    });

    test('the QR link goes through the one link scheme', () {
      const link = AppLink.companion('abcDEF_123-xy');
      expect(link.route, '/s/companion/abcDEF_123-xy');
      expect(AppLink.parse(link.url('https://nextbrain.site')), link);
      expect(AppLink.parse('/s/companion/short'), isNull);
    });
  });

  group('handover', () {
    test('the phone taking the mic turns this device off and a dropped phone restores it', () {
      final h = CompanionHandover();
      final a = h.sync(phoneHasMic: true, phoneHasCam: false, phoneSpeaker: false, webMicOn: true, webCamOn: false);
      expect(a.webMic, isFalse);
      expect(h.micHeld, isTrue);
      // The person mutes on the phone: this device's mic stays off.
      expect(h.sync(phoneHasMic: true, phoneHasCam: false, phoneSpeaker: false, webMicOn: false, webCamOn: false).isEmpty, isTrue);
      final back = h.sync(phoneHasMic: false, phoneHasCam: false, phoneSpeaker: false, webMicOn: false, webCamOn: false);
      expect(back.webMic, isTrue);
      expect(h.micHeld, isFalse);
    });

    test('a device that was off stays off when the phone goes', () {
      final h = CompanionHandover();
      final a = h.sync(phoneHasMic: true, phoneHasCam: true, phoneSpeaker: false, webMicOn: false, webCamOn: false);
      expect(a.webMic, isNull);
      expect(a.webCam, isNull);
      final back = h.release();
      expect(back.webMic, isNull);
      expect(back.webCam, isNull);
    });

    test('the camera is handed over and back, the speaker likewise', () {
      final h = CompanionHandover();
      final a = h.sync(phoneHasMic: false, phoneHasCam: true, phoneSpeaker: true, webMicOn: false, webCamOn: true);
      expect(a.webCam, isFalse);
      expect(a.roomAudioMuted, isTrue);
      final back = h.release();
      expect(back.webCam, isTrue);
      expect(back.roomAudioMuted, isFalse);
    });
  });

  test('a split sound path is called out, a whole one is not', () {
    expect(companionSplitsAudio({CompanionSource.microphone}), isTrue);
    expect(companionSplitsAudio({CompanionSource.speaker, CompanionSource.camera}), isTrue);
    expect(companionSplitsAudio({CompanionSource.microphone, CompanionSource.speaker}), isFalse);
    expect(companionSplitsAudio({CompanionSource.camera}), isFalse);
  });
}

void _v2() {
  group('v2 (CONTRACT)', () {
    test('the new states parse, an unknown one is none', () {
      expect(CompanionStatus.parse('scanned'), CompanionStatus.scanned);
      expect(CompanionStatus.parse('approved'), CompanionStatus.approved);
      expect(CompanionStatus.parse('lost'), CompanionStatus.lost);
      expect(CompanionStatus.parse('whatever'), CompanionStatus.none);
    });

    test('a scanned request carries the choices and the phone label', () {
      final r = CompanionRequest.fromJson({
        'id': 812, 'status': 'scanned', 'kind': 'meeting', 'ref_id': 44, 'sources': ['camera'],
        'phone_label': 'Safari · iPhone', 'join_method': 'guest_qr', 'choices': ['47', '12', 85],
        'context': 'live', 'mode': 'companion', 'drops': 0, 'expires_in': 60,
      });
      expect(r.scanned, isTrue);
      expect(r.choices, ['47', '12', '85']);
      expect(r.phoneLabel, 'Safari · iPhone');
      expect(r.joinMethod, 'guest_qr');
      expect(r.expiresIn, 60);
    });

    test('a v1 payload still reads, with the v2 defaults', () {
      final r = CompanionRequest.fromJson({'id': 1, 'status': 'active', 'kind': 'session', 'ref_id': 2, 'sources': 'camera'});
      expect(r.context, 'live');
      expect(r.mode, 'companion');
      expect(r.choices, isEmpty);
      expect(r.code, isNull);
      expect(r.live, isTrue);
      expect(r.isFinal, isFalse);
    });

    test('lost is live, the end states are final, a handoff is a mode', () {
      expect(CompanionRequest.fromJson({'status': 'lost'}).live, isTrue);
      for (final s in ['declined', 'expired', 'ended']) {
        expect(CompanionRequest.fromJson({'status': s}).isFinal, isTrue);
      }
      expect(CompanionRequest.fromJson({'status': 'pending', 'mode': 'handoff'}).isHandoff, isTrue);
      expect(CompanionRequest.fromJson({'status': 'pending', 'code': '604213', 'secret': 'abc'}).code, '604213');
    });

    test('the join carries the resume token and the capture note', () {
      final j = CompanionJoin.fromJson({
        'id': 812, 'status': 'active', 'token': 'eyJ', 'ws_url': 'wss://lk', 'identity': 'companion:examview_17',
        'resume_token': 'Zk9', 'capture_note': {'video_stored': false, 'audio_stored': false, 'photos': true},
      });
      expect(j.resumeToken, 'Zk9');
      expect(j.captureNote!.photos, isTrue);
      expect(j.captureNote!.videoStored, isFalse);
      final old = CompanionJoin.fromJson({'id': 1, 'status': 'active', 'token': 't', 'ws_url': 'w', 'identity': 'i'});
      expect(old.resumeToken, isNull);
      expect(old.captureNote, isNull);
    });

    test('the claim, resume and beat answers parse', () {
      final c = CompanionClaim.fromJson({
        'id': 812, 'claim_token': 'c1a', 'match_code': '47', 'mode': 'companion', 'context': 'live',
        'sources': ['camera', 'microphone'], 'origin_label': 'Chrome on Windows', 'expires_in': 60,
      });
      expect(c.matchCode, '47');
      expect(c.sources, {CompanionSource.camera, CompanionSource.microphone});
      final r = CompanionResume.fromJson({'token': 't', 'ws_url': 'w', 'identity': 'companion:meet_17', 'sources': ['camera'], 'resume_token': 'n0W'});
      expect(r.resumeToken, 'n0W');
      expect(CompanionBeat.fromJson({'status': 'lost', 'sources': ['camera']}).status, CompanionStatus.lost);
    });

    test('ping and pong packets round trip, and do not read as each other', () {
      final ping = companionFromPacket(companionPingPacket(7));
      expect(companionBeatNumber(ping, 'ping'), 7);
      expect(companionBeatNumber(ping, 'pong'), isNull);
      expect(companionBeatNumber(companionFromPacket(companionPongPacket(7)), 'pong'), 7);
      expect(companionBeatNumber(companionFromPacket(companionPacket({'t': 'ping'})), 'ping'), isNull);
      expect(companionBeatNumber(null, 'ping'), isNull);
    });
  });
}
