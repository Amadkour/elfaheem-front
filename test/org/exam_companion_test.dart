import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show EngineResult;
import 'package:flutter_education_app/features/exams/proctor/companion/exam_companion.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_api.dart' show deviceCheckBody;
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';
import 'package:flutter_education_app/features/live/companion/companion_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the device check body says the camera and mic come from the phone', () {
    final base = deviceCheckBody(platform: 'web', deviceId: 'web-1', cameraOk: false, micOk: false);
    final body = deviceCheckVia(base, linkId: 901, camera: true, mic: true);
    expect(body['camera'], {'ok': true, 'via': 'companion', 'link_id': 901});
    expect(body['mic'], {'ok': true, 'via': 'companion', 'link_id': 901});
    expect(base['camera'], {'ok': false}, reason: 'the input is not changed');
    final camOnly = deviceCheckVia(base, linkId: 5, camera: true);
    expect(camOnly['mic'], {'ok': false});
  });

  test('the start carries the link only for a v2 engine', () {
    expect(companionStartExtras(linkId: 901, v2Engine: true), {'companion_link_id': 901});
    expect(companionStartExtras(linkId: 901, handoffLinkId: 7, v2Engine: true), {'companion_link_id': 901, 'handoff_link_id': 7});
    expect(companionStartExtras(linkId: 901, handoffLinkId: 7, v2Engine: false), isEmpty);
    expect(companionStartExtras(v2Engine: true), isEmpty);
  });

  test('an engine is v2 when the options or the brief carry the companion keys', () {
    expect(engineHasCompanion(config: ProctorConfig.fromJson({'preset': 'standard'})), isFalse);
    expect(engineHasCompanion(config: ProctorConfig.fromJson({'companion': {'allowed': true}})), isTrue);
    expect(engineHasCompanion(brief: ProctorBrief.fromJson({'device_check': true, 'companion': false})), isTrue);
    expect(engineHasCompanion(brief: ProctorBrief.fromJson({'device_check': true})), isFalse);
    expect(engineHasCompanion(), isFalse);
  });

  group('the pulse block', () {
    test('lost inside the grace', () {
      final p = PulseCompanion.fromPulse({'state': 'in_progress', 'companion': {'status': 'lost', 'lost_seconds': 12, 'grace_left': 8}})!;
      expect(p.status, CompanionStatus.lost);
      expect(p.lostSeconds, 12);
      expect(p.inGrace, isTrue);
      expect(p.pastGrace, isFalse);
    });

    test('past the grace, connected, and no block at all', () {
      expect(PulseCompanion.maybeFrom({'status': 'lost', 'lost_seconds': 30, 'grace_left': 0})!.pastGrace, isTrue);
      expect(PulseCompanion.maybeFrom({'status': 'active', 'lost_seconds': 0, 'grace_left': 20})!.connected, isTrue);
      expect(PulseCompanion.fromPulse({'state': 'in_progress'}), isNull);
      expect(PulseCompanion.maybeFrom(null), isNull);
    });

    test('a status this app does not know is none, not a crash', () {
      expect(PulseCompanion.maybeFrom({'status': 'unknown'})!.status, CompanionStatus.none);
    });
  });

  test('C9 and C10 replies parse: request + viewer', () {
    final c9 = ExamCompanionLink.fromJson({
      'id': 901, 'status': 'pending', 'kind': 'exam', 'ref_id': 3307, 'context': 'exam', 'mode': 'companion',
      'sources': ['camera', 'microphone'], 'expires_in': 120, 'primary_identity': 'examview_17',
      'secret': 'Hn2', 'code': '118904', 'pushed': false,
      'viewer': {'token': 'eyJ', 'ws_url': 'wss://lk.nextbrain.site', 'identity': 'examview_17'},
    });
    expect(c9.request!.isExam, isTrue);
    expect(c9.request!.code, '118904');
    expect(c9.request!.pushed, isFalse);
    expect(c9.viewer!.identity, 'examview_17');
    final c10 = ExamCompanionLink.fromJson({
      'request': {'id': 901, 'status': 'lost', 'context': 'exam', 'drops': 1, 'sources': ['camera']},
    });
    expect(c10.request!.lost, isTrue);
    expect(c10.request!.live, isTrue);
    expect(c10.viewer, isNull);
    expect(ExamCompanionLink.fromJson({'request': null}).request, isNull);
  });

  test('the handoff answer gives its end time', () {
    expect(handoffUntil(EngineResult.ok({'until': '2026-12-15T10:13:00Z'})), DateTime.utc(2026, 12, 15, 10, 13));
    expect(handoffUntil(EngineResult.fail(409, 'handoff_limit', '')), isNull);
  });
}
