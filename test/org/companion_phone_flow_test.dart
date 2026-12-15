// K8 — the phone page v2 (plan §4.4): the link never ends on a network drop, only on a real end, and says why.
// CompanionPhoneFlow is driven with a fake backend (the public / account routes) and fake room events.
import 'dart:async';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/live/companion/companion_core.dart';
import 'package:flutter_education_app/features/live/companion/companion_guest_page.dart';
import 'package:flutter_education_app/features/live/companion/companion_health.dart';
import 'package:flutter_education_app/features/live/companion/companion_parts.dart' show CompanionPhoneState;
import 'package:flutter_education_app/features/live/companion/companion_screen.dart';
import 'package:flutter_education_app/features/live/companion/companion_words.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';

ApiException _net() => const ApiException(statusCode: 0, message: 'offline');
ApiException _ended(String reason) =>
    ApiException(statusCode: 410, message: 'ended', code: 'companion_ended', body: {'detail': {'code': 'companion_ended', 'reason': reason}});

const _resume = CompanionResume(token: 'lk', url: 'wss://lk.test', identity: 'companion:meet_17', resumeToken: 'r2', sources: {CompanionSource.camera});

class _Backend implements CompanionPhoneBackend {
  final resumes = <Object>[]; // an ApiException to throw, or a CompanionResume to answer
  final beats = <Object>[];
  int resumeCalls = 0;
  int leaves = 0;
  int forgets = 0;

  @override
  Future<CompanionResume> resume() async {
    resumeCalls++;
    final next = resumes.isEmpty ? _resume : resumes.removeAt(0);
    if (next is Exception) throw next;
    return next as CompanionResume;
  }

  @override
  Future<CompanionBeat?> beat() async {
    final next = beats.isEmpty ? const CompanionBeat(status: CompanionStatus.active) : beats.removeAt(0);
    if (next is Exception) throw next;
    return next as CompanionBeat;
  }

  @override
  Future<void> leave() async => leaves++;

  @override
  void forget() => forgets++;
}

/// The public routes of one guest link, tokens rotating like the server's.
class _GuestApi implements CompanionApi {
  final used = <String>[];
  int _n = 1;

  @override
  Future<CompanionResume> resume(int id, String resumeToken, String deviceId) async {
    used.add(resumeToken);
    return CompanionResume(token: 'lk', url: 'wss://lk.test', identity: 'companion:x', resumeToken: 'r${++_n}');
  }

  @override
  Future<CompanionBeat> beat(int id, String resumeToken, {int? battery, bool? charging}) async {
    used.add('beat:$resumeToken');
    return const CompanionBeat(status: CompanionStatus.active);
  }

  @override
  Future<void> leave(int id, String token) async => used.add('leave:$token');

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  setUp(() => AppConfig.lang = 'en');

  late _Backend backend;
  late List<CompanionResume> reconnects;
  late List<Duration> waits;

  CompanionPhoneFlow flow({bool exam = false, Future<void> Function(CompanionResume)? reconnect, Future<void> Function(Duration)? wait}) {
    backend = _Backend();
    reconnects = [];
    waits = [];
    return CompanionPhoneFlow(
      backend: backend,
      reconnect: reconnect ?? (r) async => reconnects.add(r),
      isExam: exam,
      sources: const {CompanionSource.camera, CompanionSource.microphone},
      wait: wait ?? (d) async => waits.add(d),
    )..connected();
  }

  test('a network drop resumes with backoff and comes back connected, never ended', () async {
    final f = flow();
    backend.resumes.addAll([_net(), _net(), _resume]);
    f.disconnected(CompanionDrop.network);
    expect(f.state, CompanionPhoneState.reconnecting);
    expect(f.link, CompanionLinkLevel.reconnecting);
    await _settle();
    expect(f.ended, isFalse);
    expect(f.state, CompanionPhoneState.connected);
    expect(backend.resumeCalls, 3);
    expect(waits, const [Duration(seconds: 1), Duration(seconds: 2), Duration(seconds: 4)]);
    expect(reconnects.single.token, 'lk');
    expect(f.sources, {CompanionSource.camera}, reason: 'the resume answer carries the current rights');
    expect(f.backoff.tries, 0, reason: 'a success starts the backoff again');
  });

  test('a room that fails to open after the resume is tried again', () async {
    var opens = 0;
    final f = flow(reconnect: (_) async {
      if (++opens == 1) throw StateError('ice failed');
    });
    f.disconnected(CompanionDrop.network);
    await _settle();
    expect(f.state, CompanionPhoneState.connected);
    expect(opens, 2);
  });

  test('the server ending the link during a resume ends the page with its reason', () async {
    final f = flow(exam: true);
    backend.resumes.addAll([_net(), _ended('attempt_ended')]);
    f.disconnected(CompanionDrop.network);
    await _settle();
    expect(f.ended, isTrue);
    expect(f.endReason, 'attempt_ended');
    expect(companionPhoneEndText(f.endReason), 'The exam ended. You can close this page');
  });

  test('a removal and a meeting end are real ends; an exam room end asks the server', () async {
    final a = flow()..disconnected(CompanionDrop.removed);
    expect((a.ended, a.endReason), (true, 'removed'));
    final b = flow()..disconnected(CompanionDrop.roomEnded);
    expect((b.ended, b.endReason), (true, 'room_ended'));
    final c = flow(exam: true)..disconnected(CompanionDrop.roomEnded);
    await _settle();
    expect(c.ended, isFalse);
    expect(c.state, CompanionPhoneState.connected);
    expect(backend.resumeCalls, 1);
  });

  test('a refused resume token ends; 429 and 5xx keep trying', () async {
    expect(companionEndFromError(const ApiException(statusCode: 429, message: '')), isNull);
    expect(companionEndFromError(const ApiException(statusCode: 503, message: '')), isNull);
    expect(companionEndFromError(const ApiException(statusCode: 401, message: '', code: 'resume_invalid')), 'resume_invalid');
    expect(
        companionEndFromError(const ApiException(statusCode: 410, message: '', body: {'detail': {'code': 'companion_ended', 'status': 'expired'}})),
        'expired');
    expect(companionPhoneEndText('resume_invalid'), 'Could not resume, scan the code again');
  });

  test('coming back to the page skips the backoff wait', () async {
    final gate = Completer<void>();
    final f = flow(wait: (_) => gate.future);
    f.disconnected(CompanionDrop.network);
    await _settle();
    expect(backend.resumeCalls, 0, reason: 'still waiting');
    f.wake();
    await _settle();
    expect(backend.resumeCalls, 1);
    expect(f.state, CompanionPhoneState.connected);
  });

  test('pings: an old peer that never answers is not a lost link; a v2 peer that goes quiet is', () {
    final f = flow();
    for (var i = 0; i < 6; i++) {
      f.nextPing();
    }
    expect(f.link, CompanionLinkLevel.good, reason: 'no pong ever: an older page on the other side');
    expect(f.packet({'t': 'ping', 'n': 3}), 3, reason: 'a ping is answered with the same counter');
    expect(f.packet({'t': 'pong', 'n': 6}), isNull);
    expect(f.link, CompanionLinkLevel.good);
    f
      ..nextPing()
      ..nextPing();
    expect(f.link, CompanionLinkLevel.weak);
    f
      ..nextPing()
      ..nextPing();
    expect(f.link, CompanionLinkLevel.lost);
    expect(f.ended, isFalse, reason: 'a quiet peer never closes the phone page');
    f.packet({'t': 'pong', 'n': 10});
    expect(f.link, CompanionLinkLevel.good);
  });

  test('the beat: rights follow the server, a 410 ends, a failed beat changes nothing', () async {
    final f = flow();
    backend.beats.addAll([
      const CompanionBeat(status: CompanionStatus.active, sources: {CompanionSource.microphone}),
      _net(),
      _ended('primary_left'),
    ]);
    await f.beat();
    expect(f.sources, {CompanionSource.microphone});
    await f.beat();
    expect(f.ended, isFalse);
    await f.beat();
    expect((f.ended, f.endReason), (true, 'primary_left'));
  });

  test('the other device leaving is not an end (the server keeps its 60 s grace)', () {
    final f = flow()..setPrimaryAway(true);
    expect(f.ended, isFalse);
    expect(f.primaryAway, isTrue);
  });

  test('Leave ends at once, tells the server, and nothing resumes after it', () async {
    final f = flow();
    await f.leave();
    expect((f.ended, f.endReason), (true, 'phone'));
    expect(backend.leaves, 1);
    f.disconnected(CompanionDrop.network); // the room closing after Leave
    await _settle();
    expect(backend.resumeCalls, 0);
    expect(f.packet({'t': 'ping', 'n': 1}), isNull);
  });

  test('"bye" from the other device ends the link', () {
    final f = flow();
    f.packet({'t': 'bye'});
    expect((f.ended, f.endReason), (true, 'web'));
    expect(companionPhoneEndText('web'), 'You stopped using this phone from your other device.');
  });

  test('a guest link rotates its resume token and keeps the newest for a reload', () async {
    final api = _GuestApi();
    final kept = <String>[];
    var forgot = 0;
    final g = GuestPhoneBackend(api: api, id: 812, resumeToken: 'r1', deviceId: 'web-1', onToken: kept.add, onEnd: () => forgot++);
    await g.resume();
    await g.beat();
    await g.resume();
    await g.leave();
    expect(api.used, ['r1', 'beat:r2', 'r2', 'leave:r3']);
    expect(kept, ['r2', 'r3']);
    expect(forgot, 1);
  });

  test('the /k route and the kept link', () {
    expect(companionCodeFromRoute('/k'), '');
    expect(companionCodeFromRoute('/k/'), '');
    expect(companionCodeFromRoute('/k?c=604213'), '604213');
    expect(companionCodeFromRoute('/k/604213'), '604213');
    expect(companionCodeFromRoute('/k?c=12'), '');
    expect(companionCodeFromRoute('/kids'), isNull);
    expect(companionCodeFromRoute('/s/companion/abc'), isNull);
    expect(companionPhoneLabel('safari', TargetPlatform.iOS), 'Safari · iPhone');
    expect(companionPhoneLabel('', TargetPlatform.android), 'Android');

    final now = DateTime(2026, 12, 15, 10);
    final s = CompanionPhoneSaved(id: 812, resumeToken: 'r3', context: 'exam', photos: true, savedAt: now);
    final back = CompanionPhoneSaved.fromJson(s.toJson(), now: now.add(const Duration(hours: 1)))!;
    expect((back.id, back.resumeToken, back.context, back.photos), (812, 'r3', 'exam', true));
    expect(CompanionPhoneSaved.fromJson(s.toJson(), now: now.add(const Duration(hours: 9))), isNull, reason: 'past the 8 h cap');
    expect(CompanionPhoneSaved.fromJson({'id': 1}), isNull);
  });
}
