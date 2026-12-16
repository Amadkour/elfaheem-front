import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show EngineResult;
import 'package:flutter_education_app/features/exams/proctor/companion/exam_companion_link.dart';
import 'package:flutter_education_app/features/live/companion/companion_pair_parts.dart' show PairState;
import 'package:flutter_education_app/features/live/companion/companion_words.dart' show companionEndReasonText;
import 'package:flutter_education_app/features/exams/proctor/companion/exam_companion.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_api.dart' show deviceCheckBody;
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';
import 'package:flutter_education_app/features/live/companion/companion_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// C9 hands out codes 100001, 100002, …; C10 answers whatever the test put in [current].
class _FakeExamApi extends ExamCompanionApi {
  int asks = 0;
  ExamCompanionLink current0 = const ExamCompanionLink();

  @override
  Future<ExamCompanionLink> ask(int examId, Set<CompanionSource> sources, {String? originLabel, String? mode, int? attemptId}) async {
    asks++;
    return ExamCompanionLink.fromJson({
      'id': 900 + asks, 'status': 'pending', 'kind': 'exam', 'ref_id': examId, 'context': 'exam', 'mode': 'companion',
      'sources': [for (final s in sources) s.wire], 'expires_in': 120, 'secret': 'sec$asks', 'code': '${100000 + asks}',
      'pushed': false,
    });
  }

  @override
  Future<ExamCompanionLink> current(int examId) async => current0;
}

class _FakeCore extends CompanionApi {
  bool wrong = false;

  @override
  Future<CompanionRequest> approve(int id, String match) async {
    if (wrong) throw const ApiException(statusCode: 409, message: 'match_wrong', code: 'match_wrong');
    return CompanionRequest.fromJson({'id': id, 'status': 'approved', 'context': 'exam'});
  }

  @override
  Future<void> end(int id, {String reason = 'user'}) async {}
}

void main() {
  setUp(() => AppConfig.lang = 'en');

  group('the rotating code (CONTRACT §2)', () {
    ExamCompanionLink row(int id, String status, {String? reason}) =>
        ExamCompanionLink(request: CompanionRequest.fromJson({'id': id, 'status': status, 'context': 'exam', 'reason': ?reason}));

    test('an expired code that nobody used is replaced quietly: new QR, new code, still waiting', () async {
      final api = _FakeExamApi();
      final s = ExamCompanionSession(examId: 3, sources: {CompanionSource.camera}, api: api, core: _FakeCore());
      addTearDown(s.dispose);
      await s.start();
      expect(s.code, '100001');
      expect(s.codeExpiresAt, isNotNull);
      api.current0 = row(901, 'expired');
      await s.refresh();
      expect(api.asks, 2);
      expect(s.code, '100002');
      expect(s.secret, 'sec2');
      expect(s.pairState, PairState.waiting, reason: 'never "ended" for a timeout');
      expect(s.endText, isNull);
      // the row is gone (the sweep) while the second code waits: the same
      api.current0 = const ExamCompanionLink();
      await s.refresh();
      expect(api.asks, 3);
      expect(s.pairState, PairState.waiting);
    });

    test('after 15 minutes of waiting it stops and offers a new code; a new code starts the clock again', () async {
      final api = _FakeExamApi();
      final s = ExamCompanionSession(examId: 3, sources: {CompanionSource.camera}, api: api, core: _FakeCore());
      addTearDown(s.dispose);
      var t0 = DateTime(2026, 12, 15, 10);
      s.now = () => t0;
      await s.start();
      t0 = t0.add(const Duration(minutes: 16));
      api.current0 = row(901, 'expired');
      await s.refresh();
      expect(api.asks, 1);
      expect(s.pairState, PairState.ended);
      expect(s.endText, companionEndReasonText('expired'));
      await s.rePair();
      expect(api.asks, 2);
      expect(s.pairState, PairState.waiting);
    });

    test('a wrong number ends it with its reason and never renews by itself', () async {
      final api = _FakeExamApi();
      final core = _FakeCore()..wrong = true;
      final s = ExamCompanionSession(examId: 3, sources: {CompanionSource.camera}, api: api, core: core);
      addTearDown(s.dispose);
      await s.start();
      api.current0 = ExamCompanionLink(
          request: CompanionRequest.fromJson({'id': 901, 'status': 'scanned', 'context': 'exam', 'choices': ['12', '47', '85']}));
      await s.refresh();
      expect(s.pairState, PairState.scanned);
      await s.approve('12');
      expect(s.pairState, PairState.ended);
      expect(s.endText, companionEndReasonText('mismatch'));
      api.current0 = const ExamCompanionLink();
      await s.refresh();
      expect(api.asks, 1, reason: 'the person asks for the next code');
      await s.rePair();
      expect(s.pairState, PairState.waiting);
      expect(s.code, '100002');
    });

    test('a decline or any other end is shown, not renewed', () async {
      for (final (status, reason) in [('declined', null), ('ended', 'attempt_ended')]) {
        final api = _FakeExamApi();
        final s = ExamCompanionSession(examId: 3, sources: {CompanionSource.camera}, api: api, core: _FakeCore());
        await s.start();
        api.current0 = row(901, status, reason: reason);
        await s.refresh();
        expect(api.asks, 1, reason: status);
        expect(s.pairState, PairState.ended, reason: status);
        s.dispose();
      }
    });
  });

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
      'viewer': {'token': 'eyJ', 'ws_url': 'wss://lk.alfheemacademy.com', 'identity': 'examview_17'},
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
