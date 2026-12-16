// Gov timetable T6: TT-F04 (a refused op puts the card back and shows the server text), TT-F08 (version_changed
// reloads without losing the open lens), TT-F10 (parsers against payloads; strings have ar + en).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_api.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_controller.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_models.dart';
import 'package:flutter_education_app/features/org/org_v3.dart' show orgErrorText;
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _fx(String n) => jsonDecode(File('test/fixtures/payloads/$n.json').readAsStringSync()) as Map<String, dynamic>;

ApiException _err(String name, int status) {
  final d = (_fx(name)['detail'] as Map<String, dynamic>);
  return ApiException(statusCode: status, message: '${d['message']}', body: _fx(name), code: '${d['code']}');
}

class _FakeApi extends GoTtApi {
  _FakeApi() : super(1);
  GoTtBoard server = GoTtBoard.fromJson(_fx('govorg_tt_board'));
  Object? failWith;
  final sent = <Map<String, dynamic>>[];
  int boardCalls = 0;

  @override
  Future<GoTtBoard> board(int vid) async {
    boardCalls++;
    return server;
  }

  @override
  Future<GoTtOpsResult> ops(int vid, List<Map<String, dynamic>> ops, int expectedRevision, {String? label}) async {
    sent.add({'ops': ops, 'expected_revision': expectedRevision});
    if (failWith != null) throw failWith!;
    return GoTtOpsResult.fromJson(_fx('govorg_tt_ops'));
  }

  @override
  Future<GoTtOpsResult> undo(int vid, int expectedRevision) async {
    sent.add({'undo': true, 'expected_revision': expectedRevision});
    return GoTtOpsResult.fromJson({'revision': expectedRevision + 1, 'changed': [], 'findings': [], 'can_undo': false, 'can_redo': true});
  }
}

void main() {
  setUp(() => AppConfig.lang = 'ar');

  test('TT-F10 parsers read the real payload shapes', () {
    final b = GoTtBoard.fromJson(_fx('govorg_tt_board'));
    expect(b.revision, 4);
    expect(b.places.length, 2);
    expect(b.places[1].locked, true);
    expect(b.places[1].parity, 'odd');
    expect(b.hard, isEmpty);
    expect(b.soft.single.fixes.single.ops.single['op'], 'move');
    expect(b.canUndo, true);
    final m = GoTtLegalMap.fromJson(_fx('govorg_tt_legal'));
    expect(m.at('sun', 1)!.accepts, true);
    expect(m.at('sun', 2)!.status, 'warn');
    expect(m.at('mon', 1)!.accepts, false);
    expect(m.at('mon', 1)!.reasons.single, 'المحاضر لديه لقاء');
  });

  test('TT-F10 coded errors have فصحى and English text; sidecar strings have ar + en', () {
    for (final c in ['publish_blocked', 'council_decision_required', 'revision_required', 'schedule_govorg_owned', 'parity_invalid', 'version_changed']) {
      expect(govTtCodeTexts()[c], isNotEmpty, reason: c);
      expect(orgErrorText(ApiException(statusCode: 409, message: 'x', code: c)), govTtCodeTexts()[c]);
    }
    AppConfig.lang = 'en';
    expect(govTtCodeTexts()['parity_invalid'], contains('odd'));
    final s = <String, dynamic>{for (final e in (jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>).entries) if (e.key.startsWith('gov_tt_')) e.key: e.value};
    for (final e in s.entries) {
      expect((e.value as Map)['ar'], isNotEmpty, reason: e.key);
      expect((e.value as Map)['en'], isNotEmpty, reason: e.key);
    }
  });

  test('every write sends expected_revision; success takes the new revision', () async {
    final api = _FakeApi();
    final c = GoTtController(api, 7);
    await c.load();
    expect(await c.move(c.board!.places[0], 'mon', 1), true);
    expect(api.sent.single['expected_revision'], 4);
    expect(c.revision, 5);
    expect(c.board!.places[0].day, 'mon');
    expect(await c.undo(), true);
    expect(api.sent.last['expected_revision'], 5);
    expect(c.board!.canRedo, true);
  });

  test('TT-F04 a refused op puts the card back and shows the server text', () async {
    final api = _FakeApi()..failWith = _err('govorg_tt_error_conflict', 409);
    final c = GoTtController(api, 7);
    await c.load();
    final p = c.board!.places[0];
    expect(await c.move(p, 'mon', 2), false);
    expect(c.board!.places[0].day, p.day);
    expect(c.board!.places[0].periodIds, p.periodIds);
    expect(c.revision, 4);
    expect(c.notice, govTtCodeTexts()['placement_conflict']);
    expect(c.noticeIsError, true);
  });

  test('TT-F08 version_changed reloads and keeps the open lens', () async {
    final api = _FakeApi()..failWith = _err('govorg_tt_error_changed', 409);
    final c = GoTtController(api, 7);
    await c.load();
    c.setLens(GoTtLens.room, '2');
    api.server = GoTtBoard.fromJson({..._fx('govorg_tt_board'), 'revision': 9});
    expect(await c.lock(c.board!.places[0], true), false);
    expect(api.boardCalls, 2);
    expect(c.revision, 9);
    expect(c.staleReloaded, true);
    expect(c.lens, GoTtLens.room);
    expect(c.lensValue, '2');
    expect(c.notice, govTtCodeTexts()['version_changed']);
  });
}
