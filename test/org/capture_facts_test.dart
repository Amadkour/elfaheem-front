import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/proctor/capture_facts.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _facts({bool photos = true, String source = 'device'}) => {
      'video_stored': false,
      'audio_stored': false,
      'photos': photos,
      'photo_triggers': photos ? ['start', 'looking_away', 'locked'] : [],
      'max_photos': 20,
      'retention_days': 60,
      'review_max_days': 180,
      'viewers': ['exam_managers', 'platform_admins'],
      'student_can_view': false,
      'live_view': false,
      'camera_source': source,
      'consent_version': 2,
    };

void main() {
  setUp(() => AppConfig.lang = 'en');

  test('photos on: the message names triggers, the cap, the days and who sees them', () {
    final m = CaptureFacts.fromJson(_facts()).message();
    expect(m, contains('No video and no audio'));
    expect(m, contains('when you look away'));
    expect(m, contains('At most 20'));
    expect(m, contains('60 days'));
    expect(m, contains('exam managers'));
    expect(m, contains('cannot see'));
    expect(m, isNot(contains('phone camera')));
  });

  test('photos off: no triggers, viewers or days are mentioned', () {
    final f = CaptureFacts.fromJson(_facts(photos: false));
    final m = f.message();
    expect(m, contains('No photos are saved'));
    expect(m, isNot(contains('60 days')));
    expect(m, isNot(contains('exam managers')));
    expect(f.rows().any((r) => r.label == 'Kept for'), isFalse);
  });

  test('companion camera says so, in both languages', () {
    final f = CaptureFacts.fromJson(_facts(source: 'companion'));
    expect(f.viaCompanion, isTrue);
    expect(f.message(), contains('phone camera'));
    expect(f.rows().last, const CaptureRow('Camera', 'Your phone'));
    AppConfig.lang = 'ar';
    expect(f.message(), contains('هاتفك'));
    expect(f.rows().first.label, 'فيديو');
  });

  test('rows follow the facts', () {
    final rows = CaptureFacts.fromJson(_facts()).rows();
    expect(rows.first, const CaptureRow('Video', 'No'));
    expect(rows.firstWhere((r) => r.label == 'Photos').value, 'Up to 20');
    expect(rows.firstWhere((r) => r.label == 'Kept for').value, '60 days');
  });

  test('an older engine without capture reads as unknown and speaks a generic text', () {
    for (final j in [null, <String, dynamic>{}, 'x']) {
      expect(CaptureFacts.fromJson(j).known, isFalse);
    }
    final c = ProctorConfig.fromJson({'preset': 'standard', 'device_check': true});
    expect(c.capture.known, isFalse);
    expect(c.companion, isNull);
    expect(c.capture.message(), contains('did not say'));
    expect(c.capture.message(), isNot(contains('No video')));
    AppConfig.lang = 'ar';
    expect(CaptureFacts.unknown.message(), isNotEmpty);
    expect(CaptureFacts.unknown.rows(), hasLength(1));
  });

  test('the config parses capture and the companion options', () {
    final c = ProctorConfig.fromJson({
      'preset': 'custom',
      'capture': _facts(),
      'companion': {'allowed': true, 'grace_seconds': 5, 'max': 3, 'consequence': 'flag'},
    });
    expect(c.capture.known, isTrue);
    expect(c.capture.maxPhotos, 20);
    expect(c.companion!.allowed, isTrue);
    expect(c.companion!.graceSeconds, 10);
    expect(c.companion!.consequence, ProctorConsequence.flag);
  });

  test('the brief reads companion and handoff, and knows when the engine said nothing', () {
    final b = ProctorBrief.fromJson({'device_check': true, 'companion': true, 'handoff': false});
    expect(b.companion, isTrue);
    expect(b.handoff, isFalse);
    expect(b.companionKnown, isTrue);
    final old = ProctorBrief.fromJson({'device_check': true});
    expect(old.companionKnown, isFalse);
    expect(old.companion, isFalse);
  });
}
