import 'package:flutter_education_app/core/share/app_links.dart';
import 'package:flutter_education_app/features/live/companion/companion_core.dart';
import 'package:flutter_education_app/features/live/companion/companion_link.dart' as link;
import 'package:flutter_education_app/features/live/companion/companion_link.dart' show CompanionDropKeeper, companionRequestWith;
import 'package:flutter_education_app/features/live/companion/companion_sheet.dart' show companionSiteBase, companionTypedAddressOf;
import 'package:flutter_education_app/features/live/companion/companion_words.dart' as words;
import 'package:flutter_test/flutter_test.dart';

void main() {
  _rotate();
  _v2();
  _k9();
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
      expect(AppLink.parse(link.url('https://alfheemacademy.com')), link);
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

/// K9 (plan §4.4): a lost phone keeps the handover 20 s, then this device takes its devices back, and hands them over
/// again when the phone returns.
void _k9() {
  group('a lost phone (K9)', () {
    final t0 = DateTime(2026, 12, 15, 10);

    test('keeps the handover for 20 s, then releases, then re-takes when the phone is back', () {
      final k = CompanionDropKeeper();
      final take = k.present(phoneHasMic: true, phoneHasCam: true, phoneSpeaker: false, webMicOn: true, webCamOn: true);
      expect((take.webMic, take.webCam), (false, false));

      k.lost(t0);
      expect(k.isLost, isTrue);
      expect(k.tick(t0.add(const Duration(seconds: 5))), isNull);
      expect(k.tick(t0.add(const Duration(seconds: 20))), isNull, reason: 'exactly 20 s still waits');
      expect(k.handover.micHeld && k.handover.camHeld, isTrue, reason: 'this device stays off while the phone reconnects');
      k.lost(t0.add(const Duration(seconds: 10))); // a second drop report does not restart the clock

      final back = k.tick(t0.add(const Duration(seconds: 21)))!;
      expect((back.webMic, back.webCam), (true, true));
      expect(k.gaveBack, isTrue);
      expect(k.tick(t0.add(const Duration(seconds: 40))), isNull, reason: 'once');

      // The phone returns: this device's mic and camera (on again) are handed over once more.
      final again = k.present(phoneHasMic: true, phoneHasCam: true, phoneSpeaker: false, webMicOn: true, webCamOn: true);
      expect((again.webMic, again.webCam), (false, false));
      expect(k.isLost || k.gaveBack, isFalse);
    });

    test('a phone back within 20 s changes nothing; an end releases at once', () {
      final k = CompanionDropKeeper();
      k.present(phoneHasMic: true, phoneHasCam: false, phoneSpeaker: true, webMicOn: true, webCamOn: false);
      k.lost(t0);
      expect(k.present(phoneHasMic: true, phoneHasCam: false, phoneSpeaker: true, webMicOn: false, webCamOn: false).isEmpty, isTrue);
      k.lost(t0.add(const Duration(minutes: 1)));
      final end = k.end();
      expect(end.webMic, isTrue);
      expect(end.roomAudioMuted, isFalse);
      expect(k.isLost, isFalse);
      expect(k.tick(t0.add(const Duration(minutes: 5))), isNull);
    });

    test('an event update keeps what it does not carry', () {
      final r = CompanionRequest.fromJson({
        'id': 3, 'status': 'pending', 'kind': 'meeting', 'ref_id': 4, 'sources': ['camera'], 'code': '123456', 'mode': 'companion',
      });
      final s = companionRequestWith(r, status: CompanionStatus.scanned, phoneLabel: 'Safari · iPhone', choices: ['47', '12', '85']);
      expect(s.scanned, isTrue);
      expect(s.choices, ['47', '12', '85']);
      expect(s.code, '123456');
      expect(s.sources, {CompanionSource.camera});
      expect(s.ref.isMeeting, isTrue);
    });

    test('one table of server codes: the link re-exports the words file', () {
      expect(link.companionErrorText('match_wrong'), words.companionErrorText('match_wrong'));
      expect(link.companionErrorText('not_your_request'), isNotNull);
      expect(link.companionErrorText(null), isNull);
    });
  });
}

void _rotate() {
  group('the rotating code and its address', () {
    test('only a timeout of a code nobody used renews, for 15 minutes', () {
      const m = Duration(minutes: 3);
      for (final before in [CompanionStatus.pending, CompanionStatus.scanned, CompanionStatus.approved]) {
        expect(companionShouldRenew(before: before, now: CompanionStatus.expired, waited: m), isTrue, reason: before.name);
        expect(companionShouldRenew(before: before, now: null, waited: m), isTrue, reason: '${before.name}: the row is gone');
      }
      expect(companionShouldRenew(before: CompanionStatus.pending, now: CompanionStatus.pending, waited: m), isFalse);
      expect(companionShouldRenew(before: CompanionStatus.pending, now: CompanionStatus.declined, waited: m), isFalse);
      expect(companionShouldRenew(before: CompanionStatus.scanned, now: CompanionStatus.ended, waited: m), isFalse, reason: 'a wrong number');
      expect(companionShouldRenew(before: CompanionStatus.ended, now: null, waited: m), isFalse);
      expect(companionShouldRenew(before: CompanionStatus.active, now: CompanionStatus.expired, waited: m), isFalse, reason: 'paired');
      expect(companionShouldRenew(before: CompanionStatus.pending, now: CompanionStatus.expired, waited: m, wasLive: true), isFalse);
      expect(companionShouldRenew(before: CompanionStatus.pending, now: CompanionStatus.expired, waited: m, closed: true), isFalse);
      expect(companionShouldRenew(before: CompanionStatus.pending, now: CompanionStatus.expired, waited: const Duration(minutes: 15)), isFalse);
      expect(companionShouldRenew(before: null, now: null, waited: m), isFalse);
    });

    test('the code end time comes from expires_in', () {
      final now = DateTime(2026, 12, 15, 10);
      final r = CompanionRequest.fromJson({'id': 1, 'status': 'pending', 'expires_in': 120});
      expect(companionCodeExpiresAt(r, now), DateTime(2026, 12, 15, 10, 2));
      expect(companionCodeExpiresAt(CompanionRequest.fromJson({'id': 1, 'status': 'pending'}), now), isNull);
      expect(words.pairRenewLine(const Duration(seconds: 99)), contains('1:39'));
      expect(words.pairRenewLine(Duration.zero), isNot(contains(':')));
    });

    test('the web app builds the QR and the typed address on its own origin and base path', () {
      String base(String origin, String path) => companionSiteBase(web: true, origin: origin, basePath: path, apiBaseUrl: 'https://alfheemacademy.com/api');
      expect(base('https://alfheemacademy.com', '/app/'), 'https://alfheemacademy.com', reason: 'nginx maps /k and /s/ on production');
      expect(base('https://alfheemacademy.com', '/app-test/'), 'https://alfheemacademy.com/app-test');
      expect(base('http://localhost:5000', '/'), 'http://localhost:5000');
      expect(companionTypedAddressOf(base('https://alfheemacademy.com', '/app/')), 'alfheemacademy.com/k');
      expect(companionTypedAddressOf(base('https://alfheemacademy.com', '/app-test/')), 'alfheemacademy.com/app-test/k');
      const qr = AppLink.companion('abcDEF_123-xy');
      expect(qr.url(base('https://alfheemacademy.com', '/app-test/')), 'https://alfheemacademy.com/app-test/s/companion/abcDEF_123-xy');
      expect(qr.url(base('https://alfheemacademy.com', '/app/')), 'https://alfheemacademy.com/s/companion/abcDEF_123-xy');
    });

    test('an app uses the host of its API address', () {
      String app(String api) => companionSiteBase(web: false, origin: '', basePath: '/', apiBaseUrl: api);
      expect(app('https://alfheemacademy.com/api'), 'https://alfheemacademy.com');
      expect(app('http://10.0.2.2:18080/api'), 'http://10.0.2.2:18080');
      expect(app(''), AppLink.site);
      expect(companionTypedAddressOf(app('https://alfheemacademy.com/api')), 'alfheemacademy.com/k');
    });
  });
}
