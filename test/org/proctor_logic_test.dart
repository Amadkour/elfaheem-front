// The exam hall's pure core (PROCTOR_PLAN B5): the config and its fallback, the leave countdown from the server's
// `lock_in`, the actions with count / max, the warning texts in both languages, the codes, the pacers.
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_api.dart';
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show EngineResult;
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_logic.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_words.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _strict() => {
      'preset': 'strict',
      'device_check': true,
      'camera_required': true,
      'mic_required': true,
      'fullscreen': true,
      'leave': {'enabled': true, 'seconds': 10, 'consequence': 'lock'},
      'look': {'enabled': true, 'seconds': 2.0, 'max': 2, 'consequence': 'lock', 'no_face_seconds': 5, 'sensitivity': 'normal'},
      'audio': {'enabled': true, 'sustain_seconds': 4, 'max': 2, 'consequence': 'flag'},
      'evidence': {'photos': true, 'max_photos': 20},
      'warn_each': true,
      'pulse_seconds': 5,
      'away_since': null,
      'lock_in': null,
      'server_now': '2026-12-14T10:00:00',
    };

/// A hand-moved clock: [now] for the wall, [elapsed] for the monotonic count.
class _Clock {
  DateTime wall = DateTime.utc(2026, 12, 14, 10);
  Duration mono = Duration.zero;
  void tick(int seconds) {
    wall = wall.add(Duration(seconds: seconds));
    mono += Duration(seconds: seconds);
  }

  DateTime now() => wall;
  Duration Function() elapsedFromHere() {
    final start = mono;
    return () => mono - start;
  }
}

void main() {
  setUp(() {
    AppConfig.lang = 'en';
    AppDigits.mode = 'latin';
  });

  group('ProctorConfig', () {
    test('an older engine (no proctoring) is off', () {
      expect(ProctorConfig.fromAttempt({'attempt_id': 1}).active, isFalse);
      expect(ProctorConfig.fromJson(null).preset, 'off');
      expect(ProctorConfig.fromJson(const {}).active, isFalse);
      expect(ProctorConfig.fromJson('junk').active, isFalse);
      final b = ProctorBrief.fromItem({'exam_id': 3});
      expect(b.any, isFalse);
    });

    test('strict reads every part', () {
      final c = ProctorConfig.fromJson(_strict());
      expect(c.active, isTrue);
      expect(c.deviceCheck, isTrue);
      expect(c.usesCamera, isTrue);
      expect(c.usesMic, isTrue);
      expect(c.takesPhotos, isTrue);
      expect(c.leave.seconds, 10);
      expect(c.leave.consequence, ProctorConsequence.lock);
      expect(c.look.max, 2);
      expect(c.look.seconds, 2.0);
      expect(c.audio.consequence, ProctorConsequence.flag);
      expect(c.evidence.maxPhotos, 20);
      expect(c.pulseSeconds, 5);
      expect(c.away, isFalse);
      expect(c.serverNow, DateTime.utc(2026, 12, 14, 10));
    });

    test('missing keys are off, missing numbers take the defaults', () {
      final c = ProctorConfig.fromJson({'preset': 'standard', 'leave': {'enabled': true}, 'pulse_seconds': 0});
      expect(c.leave.enabled, isTrue);
      expect(c.leave.seconds, 10);
      expect(c.usesCamera, isFalse);
      expect(c.usesMic, isFalse);
      expect(c.takesPhotos, isFalse);
      expect(c.pulseSeconds, ProctorRates.pulseSeconds);
    });

    test('an away attempt carries away_since and lock_in', () {
      final c = ProctorConfig.fromJson({..._strict(), 'away_since': '2026-12-14T09:59:56', 'lock_in': 8});
      expect(c.away, isTrue);
      expect(c.lockIn, 8);
    });

    test('the brief', () {
      final b = ProctorBrief.fromJson({'device_check': true, 'camera': true, 'mic': false, 'fullscreen': true});
      expect(b.deviceCheck && b.camera && b.fullscreen, isTrue);
      expect(b.mic, isFalse);
      expect(b.any, isTrue);
    });

    test('the spike rates', () {
      expect(ProctorRates.faceDetectInterval, const Duration(milliseconds: 500));
      expect(ProctorRates.micWatchdog, const Duration(seconds: 2));
    });
  });

  group('LeaveCountdown', () {
    test('counts down from the server time, not the device clock', () {
      final k = _Clock();
      final cd = LeaveCountdown.fromServer(10, receivedAt: k.now(), elapsed: k.elapsedFromHere(), now: k.now);
      expect(cd.confirmed, isTrue);
      expect(cd.remaining(), 10);
      k.tick(4);
      expect(cd.remaining(), 6);
      // the device clock set back by hand: the monotonic count still holds
      k.wall = k.wall.subtract(const Duration(minutes: 5));
      expect(cd.remaining(), 6);
      k.tick(6);
      expect(cd.remaining(), 0);
      expect(cd.expired, isTrue);
      k.tick(5);
      expect(cd.remaining(), 0);
    });

    test('a late lock_in replaces the provisional count, larger or smaller', () {
      final k = _Clock();
      final p = LeaveCountdown.provisional(const ProctorLeave(enabled: true, seconds: 10),
          receivedAt: k.now(), elapsed: k.elapsedFromHere(), now: k.now);
      expect(p.confirmed, isFalse);
      k.tick(3);
      expect(p.remaining(), 7);
      // the server's answer arrives late, with its grace included: it wins
      final s = p.adopt(9, receivedAt: k.now(), elapsed: k.elapsedFromHere(), now: k.now);
      expect(s.confirmed, isTrue);
      expect(s.remaining(), 9);
      k.tick(2);
      expect(s.remaining(), 7);
      // a later, smaller one (the server saw an earlier leave) wins too
      final s2 = s.adopt(3, receivedAt: k.now(), elapsed: k.elapsedFromHere(), now: k.now);
      expect(s2.remaining(), 3);
    });

    test('the provisional count reaching 0 asks the server, which may give time back', () {
      final k = _Clock();
      final p = LeaveCountdown.provisional(const ProctorLeave(enabled: true, seconds: 2),
          receivedAt: k.now(), elapsed: k.elapsedFromHere(), now: k.now);
      k.tick(3);
      expect(p.expired, isTrue);
      final s = p.adopt(1, receivedAt: k.now(), elapsed: k.elapsedFromHere(), now: k.now);
      expect(s.expired, isFalse);
    });

    test('a resume reads lock_in from attempt.proctoring', () {
      final k = _Clock();
      expect(LeaveCountdown.fromConfig(ProctorConfig.fromJson(_strict())), isNull);
      final cd = LeaveCountdown.fromConfig(ProctorConfig.fromJson({..._strict(), 'away_since': '2026-12-14T09:59:58', 'lock_in': 10}),
          receivedAt: k.now(), elapsed: k.elapsedFromHere(), now: k.now)!;
      expect(cd.remaining(), 10);
      final neg = LeaveCountdown.fromServer(-4, receivedAt: k.now(), now: k.now);
      expect(neg.remaining(), 0);
    });
  });

  group('actions and warnings', () {
    test('actions carry count, max, lock_in and reason', () {
      final acts = proctorActionsOf({
        'actions': [
          {'consequence': 'warn', 'category': 'looking_away', 'count': 1, 'max': 2},
          {'consequence': 'warn', 'category': 'tab_switch', 'lock_in': 10},
          {'consequence': 'lock', 'category': 'looking_away', 'reason': 'policy:looking_away'},
        ],
      });
      expect(acts.length, 3);
      expect(acts[0].counted, isTrue);
      expect(acts[0].count, 1);
      expect(acts[0].max, 2);
      expect(acts[1].isLeave, isTrue);
      expect(acts[1].lockIn, 10);
      expect(acts[2].locks, isTrue);
      expect(acts[2].reason, 'policy:looking_away');
      // an older engine's action has none of the new fields
      final old = proctorActionsOf({'actions': [{'consequence': 'flag', 'category': 'copy_paste'}]}).single;
      expect(old.counted || old.isLeave, isFalse);
      expect(old.reason, isNull);
      // a single-object reply is one action
      expect(proctorActionsOf({'consequence': 'warn', 'category': 'tab_switch', 'lock_in': 7}).single.lockIn, 7);
      expect(proctorActionsOf({'accepted': 2}), isEmpty);
    });

    test('a pulse reply', () {
      final p = PulseReply.fromJson({'state': 'in_progress', 'away_since': '2026-12-14T10:00:00', 'lock_in': 6, 'actions': []});
      expect(p.away, isTrue);
      expect(p.lockIn, 6);
      expect(p.locked, isFalse);
      expect(PulseReply.fromJson({'state': 'locked', 'away_since': null, 'lock_in': null}).locked, isTrue);
    });

    test('WarnCounter keeps the newest count and ignores a late, older one', () {
      final w = WarnCounter();
      expect(w.isEmpty, isTrue);
      final shown = w.apply([
        const ProctorAction('warn', 'looking_away', count: 2, max: 2),
        const ProctorAction('warn', 'tab_switch', lockIn: 10),
      ]);
      expect(shown.length, 1);
      expect(w.of('looking_away'), (count: 2, max: 2));
      expect(w.apply([const ProctorAction('warn', 'looking_away', count: 1, max: 2)]), isEmpty);
      expect(w.of('looking_away')!.count, 2);
      expect(w.last!.category, 'looking_away');
    });

    test('"n of max" texts in English', () {
      expect(warnCountText(1, 2), 'Warning 1 of 2');
      expect(warnRemainText(1, 2), '1 more warning, then the exam is locked');
      expect(warnRemainText(2, 2), 'Next time the exam is locked');
      expect(warnRemainText(1, 4, consequence: ProctorConsequence.flag), '3 more warnings, then your teacher is told');
      expect(warnBannerText('looking_away', 1, 2), 'Warning 1 of 2 — Looking away. 1 more warning, then the exam is locked');
      expect(leaveWarningText(10), 'You left the exam page. Return within 10 seconds or the exam will be locked');
      expect(leaveWarningText(1), 'You left the exam page. Return within 1 second or the exam will be locked');
      expect(leaveWarningText(0), 'You left the exam page. Return now or the exam will be locked');
    });

    test('"n of max" texts in Arabic', () {
      AppConfig.lang = 'ar';
      expect(warnCountText(1, 2), 'التنبيه 1 من 2');
      expect(warnRemainText(1, 2), 'بقي تنبيه واحد، وبعده يُقفل الاختبار');
      expect(warnRemainText(0, 2), 'بقي تنبيهان، وبعدهما يُقفل الاختبار');
      expect(warnRemainText(1, 4), 'بقيت 3 تنبيهات، وبعدها يُقفل الاختبار');
      expect(warnRemainText(1, 12), 'بقي 11 تنبيهًا، وبعدها يُقفل الاختبار');
      expect(warnRemainText(2, 2), 'في المرة التالية يُقفل الاختبار');
      expect(leaveWarningText(10), 'خرجت من صفحة الاختبار. عُد خلال 10 ثوانٍ وإلا سيُقفل الاختبار');
      expect(leaveWarningText(2), 'خرجت من صفحة الاختبار. عُد خلال ثانيتين وإلا سيُقفل الاختبار');
      expect(leaveWarningText(15), 'خرجت من صفحة الاختبار. عُد خلال 15 ثانية وإلا سيُقفل الاختبار');
      AppDigits.mode = 'arabic_indic';
      expect(warnCountText(1, 2), 'التنبيه ١ من ٢');
    });
  });

  group('words', () {
    test('lock reasons', () {
      expect(proctorLockReasonText(null), isNull);
      expect(proctorLockReasonText('leave_timeout'), 'You stayed away from the exam page too long');
      expect(proctorLockReasonText('policy:looking_away,other_voice'), 'Over the limit: Looking away, Another voice');
      expect(proctorLockReasonText('mystery'), isNull);
      AppConfig.lang = 'ar';
      expect(proctorLockReasonText('leave_timeout'), contains('غبت'));
    });

    test('codes in both languages', () {
      for (final lang in ['en', 'ar']) {
        AppConfig.lang = lang;
        for (final code in [
          'leave_timeout', 'device_check_required', 'device_check_failed', 'policy_proctoring_locked', 'policy_proctoring_range',
          'policy_proctoring_forced', 'evidence_too_large', 'bad_evidence_type', 'evidence_limit', 'event_not_consented',
          'feature_disabled', 'attempt_locked',
        ]) {
          expect(proctorCodeText(code), isNotEmpty, reason: '$lang $code');
        }
      }
      AppConfig.lang = 'en';
      expect(proctorCodeText('something_else'), isNull);
      expect(proctorCodeText('device_check_failed', {'missing': ['camera', 'mic']}),
          'The device check did not pass: it needs the camera, the microphone');
      expect(proctorCodeText('policy_proctoring_range', {'field': 'leave.seconds', 'min': 5, 'max': 60}),
          '"Seconds to return" must be between 5 and 60');
      expect(proctorCodeText('policy_proctoring_forced', {'field': 'device_check'}), contains('Device check'));
      AppConfig.lang = 'ar';
      expect(proctorCodeText('device_check_failed', {'missing': ['camera', 'mic']}), 'لم يكتمل فحص الجهاز: يلزم الكاميرا والميكروفون');
    });
  });

  group('phase', () {
    test('from the flags', () {
      final strict = ProctorConfig.fromJson(_strict());
      expect(proctorPhase(config: ProctorConfig.off, started: true), ProctorPhase.off);
      expect(proctorPhase(config: strict, started: false), ProctorPhase.deviceCheck);
      expect(proctorPhase(config: strict, started: false, deviceChecked: true), ProctorPhase.sitting);
      expect(proctorPhase(config: strict, started: true, away: true), ProctorPhase.away);
      expect(proctorPhase(config: strict, started: true, away: true, locked: true), ProctorPhase.locked);
      expect(proctorPhase(config: strict, started: true, locked: true, finished: true), ProctorPhase.finished);
      // an old engine's lock still shows as locked
      expect(proctorPhase(config: ProctorConfig.off, started: true, locked: true), ProctorPhase.locked);
    });
  });

  group('pacers', () {
    test('face detection at 2 per second, one at a time', () {
      final t0 = DateTime.utc(2026);
      final f = FacePacer();
      expect(f.begin(t0), isTrue);
      expect(f.begin(t0.add(const Duration(milliseconds: 600))), isFalse); // still running
      f.end();
      expect(f.begin(t0.add(const Duration(milliseconds: 300))), isFalse); // too soon
      expect(f.begin(t0.add(const Duration(milliseconds: 500))), isTrue);
    });

    test('the microphone watchdog: 2 s without a chunk is lost, once', () {
      final t0 = DateTime.utc(2026);
      DateTime at(int ms) => t0.add(Duration(milliseconds: ms));
      final w = MicWatchdog()..start(t0);
      expect(w.chunk(at(50)), MicWatch.ok);
      expect(w.check(at(1900)), MicWatch.ok);
      expect(w.check(at(2050)), MicWatch.lost);
      expect(w.check(at(2500)), MicWatch.ok); // reported once
      expect(w.lost, isTrue);
      expect(w.event(at(3050)), {'kind': 'mic_off', 'meta': {'seconds': 3}});
      w..restartFailed()..restartFailed();
      expect(w.tellStudent, isFalse);
      w.restartFailed();
      expect(w.tellStudent, isTrue);
      expect(w.chunk(at(4000)), MicWatch.back);
      expect(w.lost, isFalse);
      expect(w.tellStudent, isFalse);
    });
  });

  group('api bodies', () {
    test('device check body and reply', () {
      expect(
          deviceCheckBody(platform: 'web', deviceId: 'd1', cameraOk: true, micOk: true, levelDb: -32.5, faceOk: true, faceCount: 1),
          {
            'platform': 'web', 'device_id': 'd1', 'camera': {'ok': true}, 'mic': {'ok': true, 'level_db': -32.5},
            'face': {'ok': true, 'count': 1},
          });
      expect(deviceCheckBody(platform: 'android', deviceId: 'd', cameraOk: false, micOk: true, fullscreen: false),
          {'platform': 'android', 'device_id': 'd', 'camera': {'ok': false}, 'mic': {'ok': true}, 'fullscreen': false});
      final ok = DeviceCheckReply.of(EngineResult.ok({'token': 'abc', 'expires_in': 600}));
      expect(ok.ok, isTrue);
      expect(ok.expiresIn, 600);
      final bad = DeviceCheckReply.of(EngineResult.fail(422, 'device_check_failed', '', {'code': 'device_check_failed', 'missing': ['mic']}));
      expect(bad.ok, isFalse);
      expect(bad.missing, ['mic']);
      final t0 = DateTime.utc(2026);
      final tok = DeviceCheckToken('abc', expiresIn: 600, receivedAt: t0);
      expect(tok.validAt(t0.add(const Duration(minutes: 9))), isTrue);
      expect(tok.validAt(t0.add(const Duration(seconds: 590))), isFalse);
      expect(proctorCounts({'looking_away': 2, 'tab_switch': '1'}), {'looking_away': 2, 'tab_switch': 1});
    });
  });
}
