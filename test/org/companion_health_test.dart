import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/live/companion/companion_health.dart';
import 'package:flutter_education_app/features/live/companion/companion_core.dart';
import 'package:flutter_education_app/features/live/companion/companion_words.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => AppConfig.lang = 'en');

  group('missed pings', () {
    test('answered pings keep the link good', () {
      final h = CompanionHealth();
      for (var i = 0; i < 5; i++) {
        h.pong(h.nextPing());
      }
      expect(h.missed, 0);
      expect(h.level, CompanionLinkLevel.good);
    });

    test('2 missed is weak, 4 missed is lost, a pong recovers', () {
      final h = CompanionHealth();
      h.nextPing();
      expect(h.level, CompanionLinkLevel.good);
      h.nextPing();
      expect(h.level, CompanionLinkLevel.weak);
      h.nextPing();
      expect(h.level, CompanionLinkLevel.weak);
      final n = h.nextPing();
      expect(h.level, CompanionLinkLevel.lost);
      h.pong(n);
      expect(h.missed, 0);
      expect(h.level, CompanionLinkLevel.good);
    });

    test('an old or repeated pong changes nothing; a late one answers the older ones too', () {
      final h = CompanionHealth();
      h.nextPing();
      h.nextPing();
      h.nextPing();
      h.pong(2);
      expect(h.missed, 1);
      h.pong(1);
      h.pong(99);
      expect(h.missed, 1);
    });

    test('the media layer reconnecting shows, lost wins over it, the server can say lost', () {
      final h = CompanionHealth();
      h.mediaReconnecting(true);
      expect(h.level, CompanionLinkLevel.reconnecting);
      for (var i = 0; i < 4; i++) {
        h.nextPing();
      }
      expect(h.level, CompanionLinkLevel.lost);
      h.reset();
      h.serverSaysLost(true);
      expect(h.level, CompanionLinkLevel.lost);
      h.pong(h.nextPing());
      expect(h.level, CompanionLinkLevel.good);
    });
  });

  test('the resume backoff is 1, 2, 4, 8, 15, 15 … and starts over after a success', () {
    final b = CompanionBackoff();
    expect([for (var i = 0; i < 7; i++) b.next().inSeconds], [1, 2, 4, 8, 15, 15, 15]);
    b.reset();
    expect(b.next().inSeconds, 1);
  });

  test('the screen dims after 20 s without a touch', () {
    final t0 = DateTime.utc(2026, 12, 15, 10);
    final d = CompanionDim(t0);
    expect(d.dimmed(t0.add(const Duration(seconds: 19))), isFalse);
    expect(d.dimmed(t0.add(const Duration(seconds: 20))), isTrue);
    d.touch(t0.add(const Duration(seconds: 25)));
    expect(d.dimmed(t0.add(const Duration(seconds: 30))), isFalse);
  });

  test('one charger hint: low, known, not charging', () {
    final c = CompanionChargerHint();
    expect(c.shouldShow(battery: 50, charging: false), isFalse);
    expect(c.shouldShow(battery: 20, charging: true), isFalse);
    expect(c.shouldShow(battery: null, charging: false), isFalse);
    expect(c.shouldShow(battery: 20, charging: false), isTrue);
    expect(c.shouldShow(battery: 10, charging: false), isFalse);
  });

  test('a meeting gives the devices back after 20 s lost', () {
    expect(companionGiveBackDue(const Duration(seconds: 20)), isFalse);
    expect(companionGiveBackDue(const Duration(seconds: 21)), isTrue);
  });

  test('every status, level and known code has words in both languages', () {
    for (final lang in ['ar', 'en']) {
      AppConfig.lang = lang;
      for (final s in CompanionStatus.values.where((s) => s != CompanionStatus.none)) {
        expect(companionStatusText(s), isNotEmpty);
      }
      for (final l in CompanionLinkLevel.values) {
        expect(companionLinkText(l), isNotEmpty);
      }
      for (final r in ['user', 'mismatch', 'lost_timeout', 'resume_reuse', 'attempt_ended', 'nope', null]) {
        expect(companionEndReasonText(r), isNotEmpty);
      }
      expect(companionErrorText('match_wrong'), isNotEmpty);
      expect(companionErrorText('unheard_of'), isNull);
    }
    expect(companionLinkText(CompanionLinkLevel.lost), isNot(contains('كورسات')));
  });
}
