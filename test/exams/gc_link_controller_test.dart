// Grade Cam phone link (D-2866): the outbox, the cover sync between two devices and the link state, over a fake server
// that keeps covers by rev the way features/exams/api/grade_cam_router.py does (D-2881).

import 'dart:async';

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/live/event_wait.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_api.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_deps.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_rules.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_session.dart';
import 'package:flutter_education_app/features/exams/grade_cam/link/gc_link_api.dart';
import 'package:flutter_education_app/features/exams/grade_cam/link/gc_link_controller.dart';
import 'package:flutter_education_app/features/exams/grade_cam/link/gc_link_outbox.dart';
import 'package:flutter_education_app/features/exams/grade_cam/link/gc_link_web_page.dart';
import 'package:flutter_education_app/utils/live_events.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';
import 'gc_strings.dart';

const _setup = GcSetup(subject: 'Math', questions: 2, questionMax: [10, 10], courseworkMax: 20);
const _quick = [Duration(milliseconds: 5)];

GcValues _v(num a, num b) => GcValues(questions: [a, b], written: a + b, coursework: 10, totalTable: a + b + 10);

/// The server: covers by id with their rev (a lower rev keeps the stored one), tombstones, a version per write.
class FakeServer implements GcLinkApi {
  final Map<String, Map<String, dynamic>> covers = {};
  int version = 1;
  int fetches = 0, posts = 0;

  /// The next calls fail with these (status codes; 0 = no network).
  final List<int> failNext = [];
  int? failAlways;
  final List<(GcLinkDevice, GcLinkState, String?)> links = [];
  Map<String, dynamic> linkReply = const {};

  /// Which link calls carried `ask_again`, in order.
  final List<bool> askAgains = [];

  /// While set, a read answers what the server held when it was asked, once this completes (a slow read).
  Completer<void>? holdFetch;

  void _maybeFail([String? code]) {
    final st = failAlways ?? (failNext.isEmpty ? null : failNext.removeAt(0));
    if (st == null) return;
    throw ApiException(statusCode: st, message: 'x', code: code ?? (st == 403 ? 'feature_disabled' : null));
  }

  /// What the phone's post does, without the await (a widget test's clock only moves on a pump).
  int seed(Map<String, dynamic> cover) {
    covers[cover['id'] as String] = Map.of(cover);
    return ++version;
  }

  @override
  Future<void> start(GcSession s) async {
    try {
      _maybeFail(failNext.isNotEmpty && failNext.first == 409 ? 'session_linked' : null);
    } on ApiException catch (e) {
      throw GcLinkError(gcLinkFailureOf(e), e.code);
    }
  }

  Future<T> _wrap<T>(T Function() run) async {
    await Future<void>.delayed(Duration.zero);
    try {
      _maybeFail();
    } on ApiException catch (e) {
      throw GcLinkError(gcLinkFailureOf(e), e.code);
    }
    return run();
  }

  @override
  Future<GcRemoteSession> fetch(String clientId) async {
    final snap = [for (final c in covers.values) Map.of(c)];
    final v = version;
    final hold = holdFetch;
    if (hold != null) await hold.future;
    return _wrap(() {
      fetches++;
      return GcRemoteSession.parse({
        'client_id': clientId,
        'mode': 'entry',
        'title': 'Math',
        'setup': {..._setup.toJson(), 'linked': true},
        'covers': snap,
        'version': v,
      });
    });
  }

  @override
  Future<GcCoverAck> upsertCover(String clientId, Map<String, dynamic> cover, List<Map<String, dynamic>> audit) => _wrap(() {
        posts++;
        final id = cover['id'] as String;
        final stored = covers[id];
        // only a strictly higher rev applies; a repeat, an equal rev or a tombstone answers `applied: false`
        if (stored != null && ((stored['rev'] as int) > (cover['rev'] as int) || (stored['rev'] == cover['rev'] && stored['deleted'] == true))) {
          return GcCoverAck(version: version, rev: stored['rev'] as int, applied: false);
        }
        covers[id] = Map.of(cover);
        version++;
        return GcCoverAck(version: version, rev: cover['rev'] as int, coversCount: covers.length, applied: true);
      });

  @override
  Future<GcCoverAck> deleteCover(String clientId, String coverId, int rev) => _wrap(() {
        final stored = covers[coverId];
        if (stored != null && (stored['rev'] as int) > rev) return GcCoverAck(version: version, rev: stored['rev'] as int);
        covers[coverId] = {...?stored, 'id': coverId, 'rev': rev, 'deleted': true};
        version++;
        return GcCoverAck(version: version, rev: rev);
      });

  @override
  Future<GcLinkStates> setLink(String clientId, GcLinkDevice device, GcLinkState state, {String? tab, bool askAgain = false}) => _wrap(() {
        links.add((device, state, tab));
        askAgains.add(askAgain);
        return GcLinkStates.parse(linkReply);
      });

  @override
  Future<List<GcRemoteSession>> linkedSessions() async => const [];
}

GcSession _session(GcStore store, {String id = 'S1', List<GcCover>? covers}) => GcSession(
      id: id,
      mode: GcMode.entry,
      setup: _setup,
      title: 'Math',
      createdBy: const GcUser('7', 'T'),
      createdAt: DateTime.utc(2026, 12, 23),
      store: store,
      covers: covers,
    );

Future<void> _settle([int rounds = 20]) async {
  for (var i = 0; i < rounds; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 2));
  }
}

Future<void> _pumps(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 10));
  }
}

class _Stream {
  final connected = ValueNotifier<bool>(true);
  LiveStreamHandle get handle => LiveStreamHandle(connected: connected, bind: () {}, release: () {});
}

void main() {
  gcLoadStrings();

  testWidgets('the web page: back to a linked session, a cover from the phone fills its row on the event', (tester) async {
    final server = FakeServer();
    final store = MemoryGcStore();
    final phone = _session(MemoryGcStore());
    final first = phone.addCover(seat: '101', values: _v(4, 4), status: GcCoverStatus.clean);
    server.seed(gcCoverWire(first, 1));
    final deps = GradeCamDeps(
      access: () async => GcAccessResult.yes,
      repo: () async => GcSessionRepo(store),
      user: (_) => const GcUser('7', 'T'),
    );
    final stream = _Stream();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(layoutHost(
        GcLinkWebPage(clientId: 'S1', deps: deps, api: server, kv: MemoryGcLinkKv(), online: ValueNotifier(true), stream: stream.handle),
        scaffold: false));
    await _pumps(tester);
    await tester.pump();
    expect(find.byKey(const ValueKey('gc.link.status')), findsOneWidget);
    expect(find.byKey(ValueKey('gc.link.row.${first.id}')), findsOneWidget);
    expect(server.links.last.$2, GcLinkState.waiting);
    expect(find.byKey(const ValueKey('gc.link.phase.waiting')), findsOneWidget);

    final second = phone.addCover(seat: '102', values: _v(5, 5), status: GcCoverStatus.clean);
    final version = server.seed(gcCoverWire(second, 1));
    LiveEvents.instance.emit(LiveEvents.gradeCamLink, {'client_id': 'S1', 'device': 'phone', 'state': 'scanning'});
    LiveEvents.instance.emit(LiveEvents.gradeCamCover, {'client_id': 'S1', 'version': '$version', 'cover_id': second.id});
    await _pumps(tester);
    await tester.pump();
    expect(find.byKey(ValueKey('gc.link.row.${second.id}')), findsOneWidget);
    expect(find.byKey(const ValueKey('gc.link.phase.scanning')), findsOneWidget);
    expect(find.byKey(const ValueKey('gc.link.last')), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await _pumps(tester);
    expect(server.links.last.$2, GcLinkState.closed, reason: 'leaving the page releases the phone');
    await tester.pump(const Duration(seconds: 3));
  });

  group('outbox', () {
    test('a dropped network loses nothing and doubles nothing; the queue survives a restart', () async {
      final server = FakeServer()..failNext.addAll([0, 0, 503]);
      final kv = MemoryGcLinkKv();
      final s = _session(MemoryGcStore());
      final sync = GcLinkSync(session: s, api: server, kv: kv, backoff: _quick);
      await sync.start();
      final c = s.addCover(seat: '101', values: _v(5, 5), status: GcCoverStatus.clean);
      expect(sync.outbox.pending, 1);
      await _settle(40);
      expect(sync.outbox.pending, 0);
      expect(server.covers.keys, [c.id]);
      expect(server.covers[c.id]!['rev'], 1);
      expect(server.posts, 1, reason: 'the three failures never reached the store');

      // the app is killed with a change still queued: a new sync on the same disk sends it once
      server.failAlways = 0;
      s.updateCoverValues(c.id, 'q1', 6);
      await _settle();
      expect(sync.outbox.pending, 1);
      sync.dispose();
      server.failAlways = null;
      final again = GcLinkSync(session: s, api: server, kv: kv, backoff: _quick);
      await again.start();
      await _settle();
      expect(again.outbox.pending, 0);
      expect(server.covers[c.id]!['rev'], 2);
      expect((server.covers[c.id]!['values'] as Map)['questions'], [6, 5]);
      again.dispose();
    });

    test('one cover has one queued change: the newest replaces the older', () async {
      final server = FakeServer()..failAlways = 0;
      final s = _session(MemoryGcStore());
      final sync = GcLinkSync(session: s, api: server, kv: MemoryGcLinkKv(), backoff: const [Duration(hours: 1)]);
      await sync.start();
      final c = s.addCover(seat: '1', values: _v(1, 1), status: GcCoverStatus.clean);
      s.updateCoverValues(c.id, 'q1', 2);
      s.updateCoverValues(c.id, 'q2', 3);
      expect(sync.outbox.pending, 1);
      expect(sync.outbox.ops.single.rev, 3);
      sync.dispose();
    });

    test('an undone scan is removed on the server and a late replay cannot bring it back', () async {
      final server = FakeServer();
      final s = _session(MemoryGcStore());
      final sync = GcLinkSync(session: s, api: server, kv: MemoryGcLinkKv(), backoff: _quick);
      await sync.start();
      final c = s.addCover(seat: '1', values: _v(1, 1), status: GcCoverStatus.clean);
      await _settle();
      s.undo();
      await _settle();
      expect(server.covers[c.id]!['deleted'], true);
      expect(server.covers[c.id]!['rev'], 2);
      // the old upsert replayed (rev 1) keeps the tombstone
      await server.upsertCover('S1', gcCoverWire(c, 1), const []);
      expect(server.covers[c.id]!['deleted'], true);
      sync.dispose();
    });

    test('route missing / switched off stop the queue and keep it on disk', () async {
      final server = FakeServer()..failAlways = 404;
      final kv = MemoryGcLinkKv();
      final s = _session(MemoryGcStore());
      final sync = GcLinkSync(session: s, api: server, kv: kv, backoff: _quick);
      await sync.start();
      s.addCover(seat: '1', values: _v(1, 1), status: GcCoverStatus.clean);
      await _settle();
      expect(sync.failure, GcLinkFailure.routeMissing);
      expect(sync.outbox.pending, 1);
      await sync.outbox.written;
      expect(kv.data['gc.link.outbox.S1'], isNotNull);
      sync.dispose();

      final off = FakeServer()..failAlways = 403;
      final s2 = _session(MemoryGcStore(), id: 'S2');
      final sync2 = GcLinkSync(session: s2, api: off, kv: MemoryGcLinkKv(), backoff: _quick);
      await sync2.start();
      s2.addCover(seat: '1', values: _v(1, 1), status: GcCoverStatus.clean);
      await _settle();
      expect(sync2.failure, GcLinkFailure.featureOff);
      sync2.dispose();
    });
  });

  group('two devices', () {
    test("a fix made on the web reaches the phone; the phone's stale replay never undoes it", () async {
      final server = FakeServer();
      final phone = _session(MemoryGcStore());
      final web = _session(MemoryGcStore());
      final ps = GcLinkSync(session: phone, api: server, kv: MemoryGcLinkKv(), backoff: _quick);
      final ws = GcLinkSync(session: web, api: server, kv: MemoryGcLinkKv(), backoff: _quick);
      await ps.start();
      await ws.start(remote: await server.fetch('S1'));
      final c = phone.addCover(seat: '101', values: _v(4, 4), status: GcCoverStatus.clean);
      await _settle();
      await ws.refresh();
      expect(web.coverById(c.id)!.values!.questions, [4, 4]);
      expect(ws.lastFromOther, c.id);
      expect(ws.changedByOther, contains(c.id));

      web.updateCoverValues(c.id, 'q1', 9);
      await _settle();
      expect(server.covers[c.id]!['rev'], 2);
      await ps.refresh();
      expect(phone.coverById(c.id)!.values!.questions, [9, 4]);
      expect(phone.covers.length, 1);

      // a replay of the phone's first send (rev 1) after the fix: the server keeps rev 2
      await server.upsertCover('S1', gcCoverWire(c, 1), const []);
      await ps.refresh();
      expect(phone.coverById(c.id)!.values!.questions, [9, 4]);
      ps.dispose();
      ws.dispose();
    });

    test('a cover the phone removed disappears from the web', () async {
      final server = FakeServer();
      final phone = _session(MemoryGcStore());
      final web = _session(MemoryGcStore());
      final ps = GcLinkSync(session: phone, api: server, kv: MemoryGcLinkKv(), backoff: _quick);
      final ws = GcLinkSync(session: web, api: server, kv: MemoryGcLinkKv(), backoff: _quick);
      await ps.start();
      await ws.start();
      final c = phone.addCover(seat: '1', values: _v(1, 1), status: GcCoverStatus.clean);
      await _settle();
      await ws.refresh();
      expect(web.covers.length, 1);
      phone.undo();
      await _settle();
      await ws.refresh();
      expect(web.coverById(c.id), isNull);
      expect(ws.outbox.pending, 0, reason: 'applying the server never sends anything back');
      ps.dispose();
      ws.dispose();
    });

    test('a duplicate event is ignored, a newer one is news; a version gap reads the session again', () async {
      final server = FakeServer();
      final web = _session(MemoryGcStore());
      final ws = GcLinkSync(session: web, api: server, kv: MemoryGcLinkKv(), backoff: _quick);
      await ws.start(remote: await server.fetch('S1'));
      ws.serverVersion = 5;
      expect(ws.isNews(const LiveEvent(LiveEvents.gradeCamCover, {'client_id': 'S1', 'version': '5'})), isFalse);
      expect(ws.isNews(const LiveEvent(LiveEvents.gradeCamCover, {'client_id': 'S1', 'version': '4'})), isFalse);
      expect(ws.isNews(const LiveEvent(LiveEvents.gradeCamCover, {'client_id': 'S1', 'version': '6'})), isTrue);
      expect(ws.isNews(const LiveEvent(LiveEvents.gradeCamCover, {'client_id': 'S2', 'version': '9'})), isFalse);

      // the other device wrote twice since: our ack jumps the version by more than one → a read
      final fetches = server.fetches;
      ws.serverVersion = server.version;
      server.version += 2;
      web.addCover(seat: '2', values: _v(2, 2), status: GcCoverStatus.clean);
      await _settle();
      expect(server.fetches, greaterThan(fetches));
      expect(ws.serverVersion, server.version);
      ws.dispose();
    });

    test('a 409 on a cover drops it and reads the session', () async {
      final server = FakeServer();
      final web = _session(MemoryGcStore());
      final ws = GcLinkSync(session: web, api: server, kv: MemoryGcLinkKv(), backoff: _quick);
      await ws.start();
      final before = server.fetches;
      server.failNext.add(409);
      web.addCover(seat: '3', values: _v(3, 3), status: GcCoverStatus.clean);
      await _settle();
      expect(ws.outbox.pending, 0);
      expect(server.fetches, greaterThan(before));
      ws.dispose();
    });

    test('a read that started before an ack does not remove the cover the server just took', () async {
      final server = FakeServer();
      final web = _session(MemoryGcStore());
      final ws = GcLinkSync(session: web, api: server, kv: MemoryGcLinkKv(), backoff: _quick);
      await ws.start(remote: await server.fetch('S1'));
      server.holdFetch = Completer<void>();
      final read = ws.refresh(); // asks while the server has no cover yet
      final c = web.addCover(seat: '7', values: _v(5, 5), status: GcCoverStatus.clean);
      await _settle();
      expect(server.covers, contains(c.id), reason: 'acked while the read is on its way');
      final hold = server.holdFetch!;
      server.holdFetch = null;
      hold.complete();
      await read;
      await _settle();
      expect(web.coverById(c.id), isNotNull, reason: 'the stale reply removes nothing');
      expect(server.fetches, 3, reason: 'the start, the stale read and one more after it');
      expect(ws.serverVersion, server.version);
      ws.dispose();
    });

    test('a write the server did not apply (applied: false) reads the session and takes the server copy', () async {
      final server = FakeServer();
      final phone = _session(MemoryGcStore());
      final ps = GcLinkSync(session: phone, api: server, kv: MemoryGcLinkKv(), backoff: _quick);
      await ps.start();
      final c = phone.addCover(seat: '8', values: _v(1, 2), status: GcCoverStatus.clean);
      await _settle();
      // the web removed it meanwhile: a tombstone at rev 2, no event seen here
      server.covers[c.id] = {...server.covers[c.id]!, 'rev': 2, 'deleted': true};
      server.version++;
      final before = server.fetches;
      phone.updateCoverValues(c.id, 'q1', 6); // rev 2 here too: refused, cover null
      await _settle();
      expect(server.fetches, greaterThan(before));
      expect(phone.coverById(c.id), isNull, reason: 'the tombstone wins');
      expect(ps.outbox.pending, 0);
      ps.dispose();
    });

    test('a closed page with unsent covers keeps draining, and reopening takes that sync back', () async {
      final server = FakeServer()..failAlways = 0;
      final online = ValueNotifier<bool>(false);
      final phone = _session(MemoryGcStore(), id: 'S9');
      final ps = GcLinkSync(session: phone, api: server, kv: MemoryGcLinkKv(), backoff: _quick);
      await ps.start();
      phone.addCover(seat: '9', values: _v(1, 1), status: GcCoverStatus.clean);
      await _settle();
      expect(ps.outbox.pending, 1);
      GcLinkDrains.add(ps, online);
      expect(GcLinkDrains.has('S9'), isTrue);
      expect(GcLinkDrains.take('S9'), same(ps));
      expect(GcLinkDrains.has('S9'), isFalse);
      expect(GcLinkDrains.take('S9'), isNull);
      // taken back: it is not disposed when its outbox empties
      server.failAlways = null;
      ps.outbox.retryNow();
      await _settle();
      expect(ps.outbox.pending, 0);
      phone.addCover(seat: '10', values: _v(2, 2), status: GcCoverStatus.clean);
      await _settle();
      expect(server.covers.length, 2, reason: 'the taken-back sync still works');

      // left to drain: disposed once the server has everything
      server.failAlways = 0;
      phone.addCover(seat: '11', values: _v(3, 3), status: GcCoverStatus.clean);
      await _settle();
      GcLinkDrains.add(ps, online);
      server.failAlways = null;
      online.value = true;
      await _settle();
      expect(server.covers.length, 3);
      expect(GcLinkDrains.has('S9'), isFalse);
    });

    test('the hub reads the session on a cover event (EventOrPoll), not on a duplicate', () async {
      final server = FakeServer();
      final bus = LiveEvents.instance;
      final stream = _Stream();
      final web = _session(MemoryGcStore());
      final ws = GcLinkSync(session: web, api: server, kv: MemoryGcLinkKv(), backoff: _quick);
      await ws.start(remote: await server.fetch('S1'));
      final presence = GcLinkPresence(api: server, clientId: 'S1', device: GcLinkDevice.web);
      final hub = GcLinkHub(sync: ws, presence: presence, bus: bus, stream: stream.handle, every: const Duration(hours: 1), fallbackEvery: const Duration(hours: 1))..start();
      final n = server.fetches;
      bus.emit(LiveEvents.gradeCamCover, {'client_id': 'S1', 'version': '${ws.serverVersion}'});
      await _settle();
      expect(server.fetches, n, reason: 'a duplicate');
      bus.emit(LiveEvents.gradeCamCover, {'client_id': 'S1', 'version': '${ws.serverVersion + 1}'});
      await _settle();
      expect(server.fetches, n + 1);
      hub.dispose();
      presence.dispose();
      ws.dispose();
    });
  });

  group('presence', () {
    test('no answer 15 s after waiting turns the QR into the main action; an answer cancels it', () async {
      final server = FakeServer();
      final p = GcLinkPresence(api: server, clientId: 'S1', device: GcLinkDevice.web, answerWait: const Duration(milliseconds: 30));
      await p.set(GcLinkState.waiting);
      expect(p.phase, GcLinkPhase.waiting);
      expect(server.links.single.$2, GcLinkState.waiting);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(p.qrPrimary, isTrue);

      p.onEvent(const LiveEvent(LiveEvents.gradeCamLink, {'client_id': 'S1', 'device': 'phone', 'state': 'scanning'}));
      expect(p.qrPrimary, isFalse);
      expect(p.phase, GcLinkPhase.scanning);

      // the phone goes silent: the server's reply names the web only
      server.linkReply = {'web': {'state': 'waiting'}};
      await p.set(GcLinkState.waiting, again: true);
      expect(p.phase, GcLinkPhase.lost);
      p.onEvent(const LiveEvent(LiveEvents.gradeCamLink, {'client_id': 'S1', 'device': 'phone', 'state': 'closed'}));
      expect(p.phase, GcLinkPhase.closed);
      p.dispose();
    });

    test('a store that cannot tell says unknown, never an error; another tab takes the session over', () async {
      final server = FakeServer()..linkReply = {'state': 'unknown'};
      final p = GcLinkPresence(api: server, clientId: 'S1', device: GcLinkDevice.web, tab: 'mine', answerWait: const Duration(hours: 1));
      await p.set(GcLinkState.waiting);
      expect(p.phase, GcLinkPhase.unknown);
      expect(p.failure, isNull);
      p.onEvent(const LiveEvent(LiveEvents.gradeCamLink, {'client_id': 'S1', 'device': 'web', 'state': 'waiting', 'tab': 'mine'}));
      expect(p.takenOver, isFalse);
      p.onEvent(const LiveEvent(LiveEvents.gradeCamLink, {'client_id': 'S1', 'device': 'web', 'state': 'waiting', 'tab': 'other'}));
      expect(p.takenOver, isTrue);
      p.dispose();
    });

    test('the phone sees the web finish; a missing route is a failure, no network is not', () async {
      final server = FakeServer();
      final phone = GcLinkPresence(api: server, clientId: 'S1', device: GcLinkDevice.phone);
      await phone.set(GcLinkState.open);
      phone.onEvent(const LiveEvent(LiveEvents.gradeCamLink, {'client_id': 'S1', 'device': 'web', 'state': 'open'}));
      expect(phone.otherEnded, isFalse);
      phone.onEvent(const LiveEvent(LiveEvents.gradeCamLink, {'client_id': 'S1', 'device': 'web', 'state': 'closed'}));
      expect(phone.otherEnded, isTrue);
      phone.dispose();

      // the web only ever says `waiting` / `closed`: its `waiting` is the web being there
      final p2 = GcLinkPresence(api: FakeServer()..linkReply = {'device': 'phone', 'state': 'open', 'peer': {'device': 'web', 'state': 'waiting', 'tab': 't1'}}, clientId: 'S1', device: GcLinkDevice.phone);
      await p2.set(GcLinkState.open);
      expect(p2.peer, GcLinkState.waiting);
      expect(p2.otherEnded, isFalse);
      p2.onEvent(const LiveEvent(LiveEvents.gradeCamLink, {'client_id': 'S1', 'device': 'web', 'state': 'closed', 'tab': 't1'}));
      expect(p2.otherEnded, isTrue);
      p2.dispose();

      final s2 = FakeServer()..failNext.add(0);
      final a = GcLinkPresence(api: s2, clientId: 'S1', device: GcLinkDevice.web);
      await a.set(GcLinkState.waiting);
      expect(a.sendFailed, isTrue);
      expect(a.failure, isNull);
      s2.failNext.add(405);
      await a.set(GcLinkState.open);
      expect(a.failure, GcLinkFailure.routeMissing);
      a.dispose();
    });

    test('the web closes the link after two hours without a change', () async {
      var now = DateTime.utc(2026, 12, 23, 9);
      final server = FakeServer();
      final p = GcLinkPresence(api: server, clientId: 'S1', device: GcLinkDevice.web, clock: () => now, beatEvery: const Duration(milliseconds: 10), answerWait: const Duration(hours: 1));
      p.touch();
      await p.set(GcLinkState.waiting);
      now = now.add(const Duration(hours: 2, minutes: 1));
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(p.idleEnded, isTrue);
      expect(server.links.last.$2, GcLinkState.closed);
      p.dispose();
    });
  });

  test("the server's reply (D-2881): peer, a missing phone, unknown, no phone to push to", () async {
    final st = GcLinkStates.parse({'client_id': 'S1', 'device': 'web', 'state': 'waiting', 'peer': {'device': 'phone', 'state': 'scanning'}, 'linked': true, 'pushed': true});
    expect(st.phone!.state, GcLinkState.scanning);
    expect(st.web!.state, GcLinkState.waiting);
    expect(st.pushed, isTrue);
    expect(GcLinkStates.parse({'device': 'phone', 'state': 'open', 'peer': {'device': 'web', 'state': 'unknown'}}).unknown, isTrue);
    expect(GcLinkStates.parse({'device': 'web', 'state': 'open', 'peer': {'device': 'phone', 'state': null}}).phone!.state, GcLinkState.waiting);

    final server = FakeServer()..linkReply = {'device': 'web', 'state': 'waiting', 'peer': {'device': 'phone', 'state': null}, 'pushed': false};
    final p = GcLinkPresence(api: server, clientId: 'S1', device: GcLinkDevice.web, answerWait: const Duration(hours: 1));
    await p.set(GcLinkState.waiting);
    expect(p.qrPrimary, isTrue, reason: 'no phone to push to: the QR at once');
    // asking again stays `waiting` with ask_again (the phone never reads the web as gone) and the server pushes
    server.linkReply = {'device': 'web', 'state': 'waiting', 'peer': {'device': 'phone', 'state': null}, 'pushed': true};
    await p.set(GcLinkState.waiting, again: true);
    expect([for (final l in server.links.skip(1)) l.$2], [GcLinkState.waiting]);
    expect(server.askAgains.skip(1), [true]);
    expect(p.qrPrimary, isFalse);

    // a server that ignores ask_again does not push: one step through closed asks once more
    server.linkReply = {'device': 'web', 'state': 'waiting', 'peer': {'device': 'phone', 'state': null}, 'pushed': false};
    final n = server.links.length;
    await p.set(GcLinkState.waiting, again: true);
    expect([for (final l in server.links.skip(n)) l.$2], [GcLinkState.waiting, GcLinkState.closed, GcLinkState.waiting]);
    expect(server.askAgains.skip(n), [true, false, false]);
    p.dispose();
  });

  test('parsing tolerates a server that says less', () {
    expect(GcLinkStates.parse(null).unknown, isTrue);
    expect(GcLinkStates.parse({'link': {'phone': 'scanning'}}).phone!.state, GcLinkState.scanning);
    expect(GcLinkStates.parse({'phone': {'state': 'open', 'at': '2026-12-23T09:00:00Z'}}).phone!.at, DateTime.utc(2026, 12, 23, 9));
    expect(gcCoverFromWire({'id': 'a', 'values': <String, dynamic>{}, 'status': 'clean'})!.cover.values, isNull);
    expect(gcCoverFromWire('junk'), isNull);
    expect(gcLinkFailureOf(const ApiException(statusCode: 404, message: 'Not Found')), GcLinkFailure.routeMissing);
    expect(gcLinkFailureOf(const ApiException(statusCode: 404, message: '', code: 'session_not_found')), GcLinkFailure.notFound);
    expect(gcLinkFailureOf(const ApiException(statusCode: 409, message: '', code: 'session_linked')), GcLinkFailure.linked);
    expect(gcLinkFailureOf(const ApiException(statusCode: 0, message: '')), GcLinkFailure.offline);
  });
}
