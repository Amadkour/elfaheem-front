// Companion v2, a phone-page reload during an exam (bug of 2026-12-16): the reload must resume the kept link, never
// end it. Only the person's own Leave / Cancel may call `leave`; closing the page (dispose, a reload, a tab close) never
// does, and the page's URL is `/k`, so a reload lands back on the page that resumes.

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/live/companion/companion_core.dart';
import 'package:flutter_education_app/features/live/companion/companion_guest_page.dart';
import 'package:flutter_education_app/features/live/companion/companion_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart' show layoutHost;

ApiException _net() => const ApiException(statusCode: 0, message: 'offline');

class _Backend implements CompanionPhoneBackend {
  int leaves = 0;
  int forgets = 0;

  @override
  Future<CompanionResume> resume() async => throw _net();

  @override
  Future<CompanionBeat?> beat() async => null;

  @override
  Future<void> leave() async => leaves++;

  @override
  void forget() => forgets++;
}

/// The public routes, recording every call; nothing answers with a room (a resume / join fails on the network).
class _Api implements CompanionApi {
  final calls = <String>[];

  @override
  Future<CompanionClaim> claim({String? secret, String? code, required String deviceId, required String deviceLabel}) async {
    calls.add('claim');
    return const CompanionClaim(id: 812, claimToken: 'c1', matchCode: '47', context: 'exam', expiresIn: 60);
  }

  @override
  Future<CompanionPhoneJoin> join(int id, String claimToken) async {
    calls.add('join');
    throw _net();
  }

  @override
  Future<CompanionResume> resume(int id, String resumeToken, String deviceId) async {
    calls.add('resume:$id:$resumeToken:$deviceId');
    throw _net();
  }

  @override
  Future<void> leave(int id, String token) async => calls.add('leave:$token');

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

class _Store implements CompanionPhoneStore {
  _Store([this.saved]);
  CompanionPhoneSaved? saved;
  int clears = 0;

  @override
  Future<CompanionPhoneSaved?> read() async => saved;

  @override
  Future<void> write(CompanionPhoneSaved s) async => saved = s;

  @override
  Future<void> clear() async {
    clears++;
    saved = null;
  }
}

/// The page's start reads the device id through plugins (no channel in a test): let those real futures finish.
Future<void> _letRun(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 10));
  }
}

void main() {
  setUp(() => AppConfig.lang = 'en');

  test('disposing the phone flow (the page closing, a reload) never calls leave', () async {
    final backend = _Backend();
    final f = CompanionPhoneFlow(backend: backend, reconnect: (_) async {}, isExam: true, wait: (_) async {})..connected();
    f.disconnected(CompanionDrop.network); // the room drops as the tab goes away
    f.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(backend.leaves, 0);
    expect(backend.forgets, 0, reason: 'the kept link must survive for the reload');
    expect(f.ended, isFalse);
  });

  testWidgets('disposing the guest page while it waits never calls leave', (tester) async {
    final api = _Api();
    await tester.pumpWidget(layoutHost(CompanionGuestPage(code: '604213', api: api, store: _Store()), scale: 1));
    await _letRun(tester);
    expect(api.calls, contains('claim'));
    await tester.pumpWidget(const SizedBox()); // the page goes away (a reload, the tab closed)
    await tester.pump(const Duration(seconds: 3));
    expect(api.calls.where((c) => c.startsWith('leave')), isEmpty);
  });

  testWidgets('a reload resumes the kept link with the kept device id and keeps it on a network failure', (tester) async {
    final api = _Api();
    final store = _Store(CompanionPhoneSaved(id: 812, resumeToken: 'r3', context: 'exam', deviceId: 'dev-A', savedAt: DateTime.now()));
    await tester.pumpWidget(layoutHost(CompanionGuestPage(api: api, store: store), scale: 1));
    await _letRun(tester);
    expect(api.calls, ['resume:812:r3:dev-A'], reason: 'the resume comes first, bound to the claim-time device id');
    expect(store.clears, 0, reason: 'a network failure keeps the link for the next try');
    expect(store.saved, isNotNull);
    await tester.pumpWidget(const SizedBox());
  });

  test('the phone page URL is /k, and the old /live/companion addresses open it', () {
    expect(kCompanionPhoneRoute, '/k');
    expect(companionCodeFromRoute(kCompanionPhoneRoute), '');
    expect(companionCodeFromRoute('/live/companion'), '');
    expect(companionCodeFromRoute('/live/companion/guest'), '');
    expect(companionCodeFromRoute('/app/live/companion'), '');
    expect(companionCodeFromRoute('/live/abc123'), isNull, reason: 'a live guest link stays a live guest link');

    final now = DateTime(2026, 12, 16, 10);
    final s = CompanionPhoneSaved(id: 812, resumeToken: 'r3', context: 'exam', deviceId: 'dev-A', savedAt: now);
    final back = CompanionPhoneSaved.fromJson(s.toJson(), now: now)!;
    expect(back.deviceId, 'dev-A');
    expect(back.withToken('r4').deviceId, 'dev-A');
    expect(CompanionPhoneSaved.fromJson({'id': 1, 'resume_token': 'r', 'saved_at': now.toIso8601String()}, now: now)!.deviceId, isNull);
  });
}
