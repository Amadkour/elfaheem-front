// The strict exam hall's pure parts (D-2490 – D-2493): the rules page's rules and ticks, the TOTAL time away in the
// leave countdown, full screen as a leave, the sound rule's thresholds, the strict preset's numbers, the new-exam
// preset and the screen pin's channel.
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/proctor/exam_rules.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_logic.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_settings.dart';
import 'package:flutter_education_app/features/exams/proctor/screen_pin.dart';
import 'package:flutter_education_app/features/exams/proctor/sound_watch.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_test/flutter_test.dart';

/// The rules of a strict exam as the engine's brief / 428 carries them.
const _rules = <Map<String, dynamic>>[
  {'id': 'fullscreen', 'platforms': ['web'], 'seconds': 20, 'total': true, 'consequence': 'lock'},
  {'id': 'no_leave', 'seconds': 20, 'total': true, 'consequence': 'lock'},
  {'id': 'camera', 'look': true, 'seconds': 5.0, 'no_face_seconds': 6, 'max': 1, 'consequence': 'lock'},
  {'id': 'mic', 'sound': true, 'seconds': 3, 'max': 1, 'consequence': 'lock'},
  {'id': 'pin_screen', 'platforms': ['mobile', 'android', 'ios']},
];

/// A hand-moved clock for the countdown.
class _Clock {
  DateTime now = DateTime.utc(2026, 12, 16, 10);
  Duration elapsed = Duration.zero;
  void move(int s) {
    now = now.add(Duration(seconds: s));
    elapsed += Duration(seconds: s);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => AppConfig.lang = 'ar');

  group('the rules page', () {
    test('the web shows full screen, a phone shows the pin; the server order stays', () {
      expect(examRulesFor(_rules, web: true).map((r) => r.id), ['fullscreen', 'no_leave', 'camera', 'mic']);
      expect(examRulesFor(_rules, web: false).map((r) => r.id), ['no_leave', 'camera', 'mic', 'pin_screen']);
    });

    test('the words carry the server numbers, in both languages', () {
      final r = {for (final x in examRulesFor(_rules, web: true)) x.id: x};
      expect(r['no_leave']!.detail, contains(appNumber(20)));
      expect(r['no_leave']!.detail, contains('مجموع'));
      expect(r['camera']!.detail, contains(appNumber(5)));
      expect(r['camera']!.detail, contains(appNumber(6)));
      expect(r['camera']!.detail, contains('تنبيه واحد'));
      expect(r['mic']!.detail, contains(appNumber(3)));
      expect(r['mic']!.detail, contains('لا يُحفَظ أي صوت'));
      expect(r['fullscreen']!.title, 'ابقَ في وضع ملء الشاشة');
      AppConfig.lang = 'en';
      expect(r['no_leave']!.detail, contains('20 seconds away in total'));
      expect(r['camera']!.detail, contains('after one warning'));
      expect(r['mic']!.detail, contains('3 seconds'));
      // one stretch, a flag, more warnings: the words follow the server
      final one = ExamRule.fromJson({'id': 'no_leave', 'seconds': 15, 'total': false, 'consequence': 'flag'});
      expect(one.detail, contains('15 seconds away in one go'));
      expect(one.detail, contains('your teacher is told'));
      expect(ExamRule.fromJson({'id': 'camera', 'look': true, 'seconds': 2.5, 'max': 3}).detail, contains('after 3 warnings'));
      expect(ExamRule.fromJson({'id': 'future_rule'}).title, 'A rule of this exam');
    });

    test('start only once every rule is ticked, one by one; the body names each rule', () {
      final rules = examRulesFor(_rules, web: true);
      final ticks = RulesTicks(rules);
      expect(ticks.all, isFalse);
      for (final r in rules.take(3)) {
        ticks.toggle(r.id);
      }
      expect((ticks.all, ticks.count), (false, 3));
      ticks.toggle('mic');
      expect(ticks.all, isTrue);
      ticks.toggle('camera');
      expect(ticks.all, isFalse);
      expect(RulesTicks(const []).all, isFalse);
      final body = rulesAckBody(rules, now: DateTime.utc(2026, 12, 16, 9))['rules_ack'] as Map<String, dynamic>;
      expect(body['accepted'], ['fullscreen', 'no_leave', 'camera', 'mic']);
      expect(body['client_at'], '2026-12-16T09:00:00.000Z');
      expect(rulesOfRefusal({'rules': _rules}).length, 5);
      expect(rulesOfRefusal(const {}), isEmpty);
    });

    test('the brief carries the rules page and the pin', () {
      final b = ProctorBrief.fromJson({'device_check': true, 'rules_ack': true, 'pin_screen': true, 'rules': _rules});
      expect((b.rulesAck, b.pinScreen, b.rules.length), (true, true, 5));
      final old = ProctorBrief.fromJson({'device_check': true});
      expect((old.rulesAck, old.rules.isEmpty), (false, true));
    });
  });

  group('the total time away', () {
    final cfg = ProctorConfig.fromJson({
      'preset': 'strict',
      'fullscreen': true,
      'rules_ack': true,
      'pin_screen': true,
      'leave': {'enabled': true, 'seconds': 20, 'consequence': 'lock', 'cumulative': true, 'fullscreen': true},
      'away_left': 12,
    });

    test('the frozen options read the strict parts; an older engine reads them off', () {
      expect((cfg.leave.cumulative, cfg.leave.fullscreen, cfg.rulesAck, cfg.pinScreen, cfg.awayLeft), (true, true, true, true, 12));
      expect(cfg.fullscreenIsLeave, isTrue);
      expect(proctorLeaveKindsOf(cfg), contains('fullscreen_exit'));
      final old = ProctorConfig.fromJson({'preset': 'standard', 'fullscreen': true, 'leave': {'enabled': true, 'seconds': 10}});
      expect((old.leave.cumulative, old.fullscreenIsLeave, old.awayLeft), (false, false, null));
      expect(proctorLeaveKindsOf(old), isNot(contains('fullscreen_exit')));
    });

    test('a new leave counts down from what the sitting still has, never from the full 20 s', () {
      final clock = _Clock();
      final d = LeaveCountdown.provisional(cfg.leave, awayLeft: 12, receivedAt: clock.now, elapsed: () => clock.elapsed, now: () => clock.now);
      expect(d.remaining(), 12);
      clock.move(5);
      expect(d.remaining(), 7);
      clock.move(8);
      expect(d.expired, isTrue);
      // one stretch (standard): the full allowance whatever awayLeft says
      const one = ProctorLeave(enabled: true, seconds: 10);
      final c2 = _Clock();
      expect(LeaveCountdown.provisional(one, awayLeft: 3, receivedAt: c2.now, elapsed: () => c2.elapsed, now: () => c2.now).remaining(), 10);
      // no word from the server yet: the full allowance
      expect(LeaveCountdown.provisional(cfg.leave, receivedAt: c2.now, elapsed: () => c2.elapsed, now: () => c2.now).remaining(), 20);
    });

    test('the pulse reply carries away_left', () {
      expect(PulseReply.fromJson({'state': 'in_progress', 'away_left': 4}).awayLeft, 4);
      expect(PulseReply.fromJson({'state': 'in_progress'}).awayLeft, isNull);
    });
  });

  group('the sound rule', () {
    final t0 = DateTime.utc(2026, 12, 16, 10);
    DateTime at(int ms) => t0.add(Duration(milliseconds: ms));

    /// Feeds [levels] every 100 ms from [fromMs]; → the events.
    List<Map<String, dynamic>> feed(SoundWatch w, List<double> levels, {int fromMs = 0}) => [
          for (var i = 0; i < levels.length; i++)
            if (w.add(levels[i], at(fromMs + i * 100)) case final e?) e,
        ];

    List<double> quiet(int tenths) => List.filled(tenths, -55.0);
    List<double> loud(int tenths) => List.filled(tenths, -22.0);

    test('a cough, a sneeze or a dropped pen never fire', () {
      final w = SoundWatch(seconds: 3);
      expect(feed(w, [...quiet(20), ...loud(8), ...quiet(30), ...loud(5), ...quiet(30)]), isEmpty);
    });

    test('3 s of talk with pauses between words fires once, with its real length', () {
      final w = SoundWatch(seconds: 3);
      // 0.4 s words, 0.1 s pauses, for 4 s: loud 80 % of the time
      final talk = [for (var i = 0; i < 40; i++) i % 5 == 4 ? -55.0 : -24.0];
      final got = feed(w, [...quiet(10), ...talk]);
      expect(got.length, 1);
      expect(got.single['seconds'] as double, greaterThanOrEqualTo(3.0));
      expect(got.single['level_db'] as double, closeTo(-24, 0.1));
    });

    test('one long talk is one event; quiet for 2 s, then the next talk is another', () {
      final w = SoundWatch(seconds: 3);
      expect(feed(w, loud(100)).length, 1);
      expect(w.silent, isTrue);
      expect(feed(w, [...quiet(25), ...loud(35)], fromMs: 10000).length, 1);
    });

    test('a steady noisy room raises the floor instead of firing; a quiet sound under -35 dBFS never counts', () {
      final w = SoundWatch(seconds: 3);
      expect(feed(w, List.filled(200, -42.0)), isEmpty); // a fan: under -35 dBFS
      expect(w.floorDb, closeTo(-42, 1));
      final w2 = SoundWatch(seconds: 3, floorDb: -30);
      expect(w2.isLoud(-20), isFalse); // 10 dB over a loud floor is not "loud"
      expect(SoundWatch.of(const ProctorAudio(enabled: true, sustainSeconds: 3)).seconds, 3);
    });
  });

  group('the strict preset', () {
    test('the numbers match the engine, the body names every new field', () {
      final s = ProctorOptions.preset('strict');
      expect((s.leave.seconds, s.leave.cumulative, s.leave.fullscreen), (20, true, true));
      expect((s.look.seconds, s.look.noFaceSeconds, s.look.max, s.look.consequence), (5.0, 6, 1, ProctorConsequence.lock));
      expect((s.audio.sustainSeconds, s.audio.max, s.audio.consequence), (3, 1, ProctorConsequence.lock));
      expect((s.rulesAck, s.pinScreen), (true, true));
      expect(s.toBody(), {'preset': 'strict'});
      final j = s.toJson();
      expect((j['rules_ack'], j['pin_screen'], (j['leave'] as Map)['cumulative']), (true, true, true));
      expect(ProctorOptions.fromJson(j).sameAs(s), isTrue);
      final std = ProctorOptions.preset('standard');
      expect((std.rulesAck, std.leave.cumulative, std.leave.seconds), (false, false, 10));
      // an edit keeps the strict parts and makes it custom
      final edited = s.copyWith(leave: s.leave.copyWith(seconds: 30));
      expect((edited.preset, edited.leave.cumulative, edited.rulesAck), ('custom', true, true));
    });

    test('a new exam proposes strict over off / standard; strict switched off → standard', () {
      expect(newExamProctorPreset('off'), 'strict');
      expect(newExamProctorPreset('standard'), 'strict');
      expect(newExamProctorPreset('strict'), 'strict');
      expect(newExamProctorPreset('custom'), 'custom');
      expect(newExamProctorPreset('off', strictOn: false), 'standard');
    });
  });

  group('the screen pin', () {
    const ch = MethodChannel(ScreenPin.kScreenPinChannel);
    final calls = <String>[];
    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async {
        calls.add(c.method);
        return c.method == 'state' ? 'pinned' : true;
      });
    });
    tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, null));

    test('start once, stop releases it; nothing on the web', () async {
      final pin = ScreenPin(supported: true);
      expect(await pin.start(), isTrue);
      expect(await pin.start(), isTrue);
      expect(await pin.state(), PinState.pinned);
      await pin.stop();
      await pin.stop();
      expect(calls, ['start', 'state', 'stop']);
      final web = ScreenPin(supported: false);
      expect(await web.start(), isFalse);
      expect(await web.state(), PinState.none);
      expect(screenPinSupported(web: true), isFalse);
      expect(screenPinSupported(web: false, platform: TargetPlatform.android), isTrue);
      expect(screenPinSupported(web: false, platform: TargetPlatform.iOS), isTrue);
      expect(screenPinSupported(web: false, platform: TargetPlatform.windows), isFalse);
    });

    test('an app build without the channel never throws', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, null);
      final pin = ScreenPin(supported: true);
      expect(await pin.start(), isFalse);
      await pin.stop();
      expect(PinState.parse('single_app'), PinState.locked);
      expect(PinState.parse('guided'), PinState.pinned);
      expect(PinState.parse(null), PinState.none);
    });
  });
}
