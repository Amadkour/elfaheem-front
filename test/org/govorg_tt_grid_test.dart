// Gov timetable T7: the week grid. TT-F01 (no layout error: grid, day view, tray, move sheet), TT-F02 (a drag paints the
// cells from the server's legal map; a blocked cell rejects the drop and shows the reason), TT-F03 (tap-to-move reaches
// the same op with no drag, with semantics labels), TT-F05 (undo / redo buttons and Ctrl+Z / Ctrl+Y), TT-F09 (times
// through AppTime in 12 h / 24 h and the profile's own times), plus the pure helpers and the /ops findings merge.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_api.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_controller.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_grid.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_models.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_move_sheet.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_tray.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

Map<String, dynamic> _fx(String n) => jsonDecode(File('test/fixtures/payloads/$n.json').readAsStringSync()) as Map<String, dynamic>;

/// The real board payload plus a two-period lab and an odd / even pair in one slot.
Map<String, dynamic> _boardJson({List<Map<String, dynamic>>? periods}) {
  final j = _fx('govorg_tt_board');
  if (periods != null) j['periods'] = periods;
  (j['periods'] as List).add({'id': 3, 'label': '3', 'from': '10:00', 'to': '10:50'});
  (j['placements'] as List).addAll([
    {'slot_id': 13, 'key': 'ga7.1', 'period_ids': [2, 3], 'activity_id': 7, 'title': 'عملي البرمجة — مجموعة 4 بعنوان طويل جدًا للتجربة', 'kind': 'lab', 'day': 'sat', 'room_id': 4, 'room': 'معمل 3', 'locked': false, 'parity': null, 'groups': ['الفرقة 2'], 'instructor_ids': [11]},
    {'slot_id': 14, 'key': 'ga8.1', 'period_ids': [1], 'activity_id': 8, 'title': 'الفيزياء', 'kind': 'section', 'day': 'sat', 'room_id': 5, 'room': 'قاعة 5', 'locked': false, 'parity': 'odd', 'groups': ['الفرقة 2'], 'instructor_ids': [12]},
    {'slot_id': 15, 'key': 'ga9.1', 'period_ids': [1], 'activity_id': 9, 'title': 'الكيمياء', 'kind': 'section', 'day': 'sat', 'room_id': 5, 'room': 'قاعة 5', 'locked': false, 'parity': 'even', 'groups': ['الفرقة 2'], 'instructor_ids': [12]},
  ]);
  return j;
}

class _FakeApi extends GoTtApi {
  _FakeApi(this.json) : super(1);
  final Map<String, dynamic> json;
  Map<String, dynamic> opsAnswer = _fx('govorg_tt_ops');
  final sent = <Map<String, dynamic>>[];

  @override
  Future<GoTtBoard> board(int vid) async => GoTtBoard.fromJson(json);

  @override
  Future<GoTtLegalMap> legal(int vid, {int? activityId, int? slotId, String? key}) async => GoTtLegalMap.fromJson(_fx('govorg_tt_legal'));

  @override
  Future<GoTtOpsResult> ops(int vid, List<Map<String, dynamic>> ops, int expectedRevision, {String? label}) async {
    sent.add({'ops': ops, 'expected_revision': expectedRevision});
    return GoTtOpsResult.fromJson(opsAnswer);
  }

  @override
  Future<GoTtOpsResult> undo(int vid, int expectedRevision) async {
    sent.add({'undo': true});
    return GoTtOpsResult.fromJson({'revision': expectedRevision + 1, 'changed': [], 'findings': [], 'can_undo': false, 'can_redo': true});
  }

  @override
  Future<GoTtOpsResult> redo(int vid, int expectedRevision) async {
    sent.add({'redo': true});
    return GoTtOpsResult.fromJson({'revision': expectedRevision + 1, 'changed': [], 'findings': [], 'can_undo': true, 'can_redo': false});
  }
}

Future<(GoTtController, _FakeApi)> _loaded([Map<String, dynamic>? json]) async {
  final api = _FakeApi(json ?? _boardJson());
  final c = GoTtController(api, 7);
  await c.load();
  return (c, api);
}

Widget _host(GoTtController c, {bool? phone}) => SingleChildScrollView(padding: const EdgeInsets.all(8), child: GoTtGrid(controller: c, phone: phone));

Future<void> _frames(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void _size(WidgetTester t, Size s) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = s;
  addTearDown(() {
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
  });
}

void main() {
  setUp(() {
    AppConfig.lang = 'ar';
    AppTime.configurePlatform(timeFormat: '12h');
  });

  group('pure helpers', () {
    final b = GoTtBoard.fromJson(_boardJson());
    final order = [for (final p in b.periods) p.id];

    test('lanes: an odd / even pair sits side by side, a two-period lab keeps its length', () {
      final sat = [for (final p in b.places) if (p.day == 'sat') p];
      final l = goTtLanes(sat, order);
      expect(l.count, 2);
      expect(l.lane['ga8.1'] == l.lane['ga9.1'], false);
      final one = goTtLanes([b.places.firstWhere((p) => p.key == 'ga7.1')], order);
      expect(one.count, 1);
      expect(b.places.firstWhere((p) => p.key == 'ga7.1').periodIds, [2, 3]);
    });

    test('best slots: only the server\'s accepting cells, ok before warn, its own slot left out', () {
      final m = GoTtLegalMap.fromJson(_fx('govorg_tt_legal'));
      final p = b.places.firstWhere((x) => x.key == 'ga5.1');
      final best = goTtBestSlots(b, m, current: p);
      expect([for (final c in best) '${c.day}${c.periodId}'], ['sun2']);
      final all = goTtBestSlots(b, m);
      expect([for (final c in all) c.status], ['ok', 'warn']);
    });

    test('lenses filter the same grid', () {
      expect(goTtLensOptions(b, GoTtLens.group).single.value, 'الفرقة 2');
      expect(goTtLensPlaces(b, GoTtLens.room, '5').length, 2);
      expect(goTtLensPlaces(b, GoTtLens.instructor, '9').length, 2);
      expect(goTtLensPlaces(b, GoTtLens.group, null).length, b.places.length);
    });

    test('lock ops skip what is locked already', () {
      expect(goTtLockOps(b.places).any((o) => o['key'] == 'ga6.1'), false);
      expect(goTtLockOps(b.places).length, b.places.length - 1);
    });

    test('/ops findings are merged: the changed blocks replaced, the rest kept', () {
      const keep = GoTtFinding(code: 'room_small', keys: ['ga6.1']);
      const old = GoTtFinding(code: 'load_excess', severity: 'soft', keys: ['ga5.1']);
      const fresh = GoTtFinding(code: 'fit', severity: 'soft', keys: ['ga5.1']);
      final m = goTtMergeFindings([keep, old], ['ga5.1'], [fresh]);
      expect([for (final f in m) f.code], ['room_small', 'fit']);
      expect([for (final f in goTtMergeFindings([keep, old], ['ga5.1'], const [])) f.code], ['room_small']);
    });

    test('the controller merges instead of overwriting', () async {
      final j = _boardJson();
      (j['findings'] as List).add({'code': 'room_small', 'severity': 'hard', 'keys': ['ga6.1'], 'text_ar': 'القاعة صغيرة', 'text_en': 'Room too small'});
      final (c, _) = await _loaded(j);
      expect(c.board!.findings.length, 2);
      await c.move(c.board!.places.first, 'sun', 2);
      expect([for (final f in c.board!.findings) f.code], ['room_small']);
    });

    test('sidecar strings have ar + en', () {
      final s = <String, dynamic>{for (final e in (jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>).entries) if (e.key.startsWith('gov_tt_')) e.key: e.value};
      expect(s.length, greaterThan(40));
      for (final e in s.entries) {
        expect((e.value as Map)['ar'], isNotEmpty, reason: e.key);
        expect((e.value as Map)['en'], isNotEmpty, reason: e.key);
      }
    });
  });

  testWidgets('TT-F01 the grid (wide week and phone day view)', (tester) async {
    final (c, _) = await _loaded();
    await expectNoLayoutErrors(tester, () => _host(c));
  });

  testWidgets('TT-F01 the day view on its busy day and the tray', (tester) async {
    final (c, _) = await _loaded();
    await expectNoLayoutErrors(tester, () => _host(c, phone: true), act: (t) async {
      await t.tap(find.byKey(const ValueKey('tt-day-sat')));
    });
    final b = c.board!;
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: GoTtTray(items: [...goTtTrayOf(b), const GoTtTrayItem(activityId: 3, title: 'دورة باسم طويل جدًا جدًا جدًا يحتاج إلى سطرين', left: 12)], onPick: (_) {})));
  });

  testWidgets('TT-F01 the move sheet body (loading, slots, blocked note)', (tester) async {
    final (c, _) = await _loaded();
    final b = c.board!;
    final p = b.places.firstWhere((x) => x.key == 'ga5.1');
    final m = GoTtLegalMap.fromJson(_fx('govorg_tt_legal'));
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: GoTtMovePanel(board: b, place: p, title: p.title, onAction: (_) {})));
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: GoTtMovePanel(board: b, place: b.places.firstWhere((x) => x.key == 'ga8.1'), title: '', legal: m, lensPlaces: b.places, onAction: (_) {})),
        act: (t) async {
      await t.ensureVisible(find.byKey(const ValueKey('tt-mini-mon-1')));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('tt-mini-mon-1')));
    });
  });

  testWidgets('TT-F02 a drag paints the legal map; ok / warn accept, blocked rejects with its reason', (tester) async {
    _size(tester, const Size(1400, 900));
    final (c, api) = await _loaded();
    await tester.pumpWidget(layoutHost(_host(c)));
    await _frames(tester, 3);

    // a blocked cell: the drop is refused, nothing is sent, the reason shows
    var g = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey('tt-card-ga5.1'))));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
    await _frames(tester, 2);
    expect(find.byKey(const ValueKey('tt-legal-sun-2-warn')), findsOneWidget);
    expect(find.byKey(const ValueKey('tt-legal-mon-1-blocked')), findsOneWidget);
    await g.moveTo(tester.getCenter(find.byKey(const ValueKey('tt-cell-mon-1'))));
    await _frames(tester, 2);
    await g.up();
    await _frames(tester, 3);
    expect(api.sent, isEmpty);
    expect(find.textContaining('المحاضر لديه لقاء'), findsWidgets);
    expect(find.byKey(const ValueKey('tt-legal-sun-2-warn')), findsNothing);    // the paint is gone after the drop

    // an amber cell accepts: one move op, the server's best room, the current revision
    g = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey('tt-card-ga5.1'))));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
    await _frames(tester, 2);
    await g.moveTo(tester.getCenter(find.byKey(const ValueKey('tt-cell-sun-2'))));
    await _frames(tester, 2);
    await g.up();
    await _frames(tester, 3);
    expect(api.sent.single['expected_revision'], 4);
    expect((api.sent.single['ops'] as List).single, {'op': 'move', 'key': 'ga5.1', 'day': 'sun', 'period_id': 2, 'room_id': 2});
    expect(c.board!.places.firstWhere((p) => p.key == 'ga5.1').periodIds, [2]);
  });

  testWidgets('TT-F03 tap-to-move on a phone reaches the same op, with semantics labels', (tester) async {
    _size(tester, const Size(320, 640));
    final (c, api) = await _loaded();
    final h = tester.ensureSemantics();
    await tester.pumpWidget(layoutHost(_host(c)));
    await _frames(tester, 3);
    await tester.tap(find.byKey(const ValueKey('tt-day-sun')));
    await _frames(tester, 2);
    expect(find.bySemanticsLabel(RegExp('قواعد البيانات.*الأحد')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tt-card-ga5.1')));
    await _frames(tester, 8);
    final best = find.byKey(const ValueKey('tt-best-sun-2'));
    expect(best, findsOneWidget);
    await tester.ensureVisible(best);
    await _frames(tester, 2);
    await tester.tap(best);
    await _frames(tester, 8);
    expect((api.sent.single['ops'] as List).single, {'op': 'move', 'key': 'ga5.1', 'day': 'sun', 'period_id': 2, 'room_id': 2});
    h.dispose();
  });

  testWidgets('TT-F03 a two-period lab keeps its length when moved', (tester) async {
    final (c, api) = await _loaded();
    final lab = c.board!.places.firstWhere((p) => p.key == 'ga7.1');
    await goTtRunAction(c, GoTtMoveTo(const GoTtCell(day: 'sun', periodId: 1, status: 'ok', roomId: 4)), place: lab);
    expect(c.board!.places.firstWhere((p) => p.key == 'ga7.1').periodIds, [1, 2]);
    expect((api.sent.single['ops'] as List).single['period_id'], 1);
  });

  testWidgets('parity back to every week is sent explicitly', (tester) async {
    final (c, api) = await _loaded();
    final odd = c.board!.places.firstWhere((p) => p.key == 'ga8.1');
    await goTtRunAction(c, const GoTtMoveTo(GoTtCell(day: 'sun', periodId: 2, status: 'ok'), parity: null, parityChanged: true), place: odd);
    final op = (api.sent.single['ops'] as List).single as Map;
    expect(op.containsKey('parity'), true);
    expect(op['parity'], isNull);
  });

  testWidgets('TT-F05 undo / redo buttons and Ctrl+Z / Ctrl+Y', (tester) async {
    _size(tester, const Size(1400, 900));
    final (c, api) = await _loaded();
    await tester.pumpWidget(layoutHost(_host(c)));
    await _frames(tester, 3);
    await tester.tap(find.byKey(const ValueKey('tt-undo')));
    await _frames(tester, 3);
    expect(api.sent.last, {'undo': true});
    expect(c.board!.canRedo, true);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyY);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await _frames(tester, 3);
    expect(api.sent.last, {'redo': true});
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await _frames(tester, 3);
    expect(api.sent.last, {'undo': true});
    expect(api.sent.length, 3);
  });

  testWidgets('TT-F09 period times go through AppTime (12 h / 24 h) and keep the profile\'s own times', (tester) async {
    _size(tester, const Size(1400, 900));
    AppDigits.configure('latin');            // the product default may be Arabic-Indic; this test reads Latin digits
    addTearDown(() => AppDigits.configure(null));
    final (c, _) = await _loaded();
    AppTime.configurePlatform(timeFormat: '24h');
    await tester.pumpWidget(layoutHost(_host(c)));
    await _frames(tester, 3);
    expect(find.text('08:00 – 08:50'), findsOneWidget);
    AppTime.configurePlatform(timeFormat: '12h');
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(layoutHost(_host(c)));
    await _frames(tester, 3);
    expect(find.text('8:00 – 8:50\u00A0ص'), findsOneWidget);

    // a Ramadan profile: the server sends other clock times for the same periods; the grid shows them as they are
    final (r, _) = await _loaded(_boardJson(periods: [
      {'id': 1, 'label': '1', 'from': '09:30', 'to': '10:10'},
      {'id': 2, 'label': '2', 'from': '10:15', 'to': '10:55'},
    ]));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(layoutHost(_host(r)));
    await _frames(tester, 3);
    expect(find.text('9:30 – 10:10\u00A0ص'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
