// Gov timetable T9: TT-F06 (a fix button applies the server's ops and the finding disappears), TT-F07 («نشر» is off with the
// reasons listed while a hard finding exists; 409 publish_blocked and 422 council_decision_required are shown), compare, layout.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_buttons.dart' show AppButton;
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_api.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_compare.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_controller.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_findings.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_models.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_publish.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

Map<String, dynamic> _board({List<Map<String, dynamic>> findings = const [], int unplaced = 0}) => {
      'version': {'id': 7, 'status': 'draft'},
      'revision': 3,
      'days': ['sun', 'mon'],
      'periods': [
        {'id': 1, 'label': '1', 'from': '08:00', 'to': '09:00'}
      ],
      'placements': [
        {'key': 'ga1.1', 'activity_id': 1, 'title': 'Databases', 'day': 'sun', 'period_ids': [1], 'room_id': 4, 'room': 'Hall 1', 'instructor_ids': [9]}
      ],
      'findings': findings,
      'can_edit': true,
      'health': {'hard': findings.where((f) => f['severity'] != 'soft').length, 'soft': 0, 'unplaced': unplaced, 'ready': findings.isEmpty && unplaced == 0},
    };

Map<String, dynamic> _finding() => {
      'code': 'instructor_clash',
      'severity': 'hard',
      'text_ar': 'تعارض محاضر',
      'text_en': 'Instructor clash',
      'keys': ['ga1.1'],
      'fixes': [
        {
          'kind': 'move',
          'label_ar': 'انقل إلى الاثنين',
          'label_en': 'Move to Monday',
          'ops': [
            {'op': 'move', 'key': 'ga1.1', 'day': 'mon', 'period_id': 1}
          ]
        }
      ],
    };

class _Api extends GoTtApi {
  _Api() : super(1);
  Map<String, dynamic> server = _board(findings: [_finding()]);
  final sent = <List<Map<String, dynamic>>>[];

  @override
  Future<GoTtBoard> board(int vid) async => GoTtBoard.fromJson(server);

  @override
  Future<GoTtOpsResult> ops(int vid, List<Map<String, dynamic>> ops, int expectedRevision, {String? label}) async {
    sent.add(ops);
    server = _board();
    return GoTtOpsResult.fromJson({'revision': 4, 'changed': ['ga1.1'], 'findings': []});
  }
}

ApiException _apiErr(int status, Map<String, dynamic> detail) => ApiException(statusCode: status, message: '${detail['message']}', body: {'detail': detail}, code: '${detail['code']}');

Future<void> _pumpHost(WidgetTester tester, Widget w) async {
  await tester.pumpWidget(layoutHost(w));
  await tester.pump();
}

void main() {
  setUp(() => AppConfig.lang = 'ar');

  testWidgets('TT-F06 a fix button applies the server ops and the finding disappears', (tester) async {
    final api = _Api();
    final c = GoTtController(api, 7);
    await c.load();
    await _pumpHost(tester, GoTtFindingsPanel(controller: c));
    expect(find.text('تعارض محاضر'), findsOneWidget);
    await tester.tap(find.text('انقل إلى الاثنين'));
    await tester.pump();
    await tester.pump();
    expect(api.sent.single.single['op'], 'move');
    expect(api.sent.single.single['day'], 'mon');
    expect(c.board!.findings, isEmpty);
    await tester.pump();
    expect(find.text('تعارض محاضر'), findsNothing);
  });

  testWidgets('TT-F07 publish is off with the reasons while a hard finding exists, and the blocker links to its finding', (tester) async {
    final b = GoTtBoard.fromJson(_board(findings: [_finding()], unplaced: 2));
    GoTtFinding? opened;
    await _pumpHost(tester, GoTtPublishBody(board: b, refCtrl: TextEditingController(), dateCtrl: TextEditingController(), deanCtrl: TextEditingController(), onPublish: () {}, onOpenFinding: (f) => opened = f));
    final btn = tester.widget<AppButton>(find.byKey(const ValueKey('gov_tt_pub_button')).first);
    expect(btn.onPressed, isNull);
    expect(find.text('تعارض محاضر'), findsOneWidget);
    await tester.tap(find.text('عالج').last);
    expect(opened?.code, 'instructor_clash');
  });

  testWidgets('publish_blocked shows its reason; council_decision_required lands on the field', (tester) async {
    final blocked = _apiErr(409, {'code': 'publish_blocked', 'message': 'لا يمكن نشر الجدول', 'message_en': 'blocked', 'reason': 'signoffs_missing', 'depts': [3]});
    final r1 = GoTtPublishRefusal.from(blocked);
    expect(r1.blocked, isTrue);
    expect(r1.reason, 'signoffs_missing');
    final need = _apiErr(422, {'code': 'council_decision_required', 'message': 'يلزم قرار', 'dean_allowed': true});
    final r2 = GoTtPublishRefusal.from(need);
    expect(r2.field, 'council_ref');
    expect(r2.deanAllowed, isTrue);

    final b = GoTtBoard.fromJson(_board());
    final ref = TextEditingController(), date = TextEditingController(), dean = TextEditingController();
    await _pumpHost(tester, GoTtPublishBody(board: b, refCtrl: ref, dateCtrl: date, deanCtrl: dean, refusal: r1, onPublish: () {}));
    expect(find.byKey(const ValueKey('gov_tt_pub_blocked')), findsOneWidget);
    expect(find.text('لم توقّع كل الأقسام المالكة للمقررات بعد.'), findsOneWidget);
    await _pumpHost(tester, GoTtPublishBody(board: b, refCtrl: ref, dateCtrl: date, deanCtrl: dean, refusal: r2, onPublish: () {}));
    expect(find.byKey(const ValueKey('gov_tt_pub_dean')), findsOneWidget);
    expect(find.textContaining('قرار مجلس الكلية'), findsWidgets);
  });

  test('diff payload parses and counts', () {
    final d = GoTtDiff.fromJson({
      'summary': {'added': 1, 'removed': 0, 'moved': 1, 'room_changed': 0, 'same': 5},
      'items': [
        {'change': 'moved', 'title': 'DB', 'meeting': 1, 'before': {'day': 'sun', 'period_ids': [1], 'room_id': 4}, 'after': {'day': 'mon', 'period_ids': [2], 'room_id': 4}},
        {'change': 'added', 'title': 'Net', 'meeting': 1, 'before': null, 'after': {'day': 'mon', 'period_ids': [3], 'room_id': null}},
      ],
    });
    expect(d.count('moved'), 1);
    expect(d.same, 5);
    expect(d.items.first.after!.periodIds, [2]);
    expect(d.items.last.before, isNull);
  });

  testWidgets('layout: drawer, publish and compare at every size and language', (tester) async {
    final hard = GoTtFinding.fromJson(_finding());
    await expectNoLayoutErrors(tester, () => GoTtFindingsBody(findings: [hard, GoTtFinding.fromJson({..._finding(), 'severity': 'soft', 'dates': ['2026-03-12', '2026-03-19']})], unplaced: 3, onRepairAll: () async {}, onApply: (_) async {}, onLocate: (_) {}));
    final b = GoTtBoard.fromJson(_board(findings: [_finding()], unplaced: 2));
    await expectNoLayoutErrors(tester, () => GoTtPublishBody(board: b, refCtrl: TextEditingController(), dateCtrl: TextEditingController(), deanCtrl: TextEditingController(), refusal: GoTtPublishRefusal.from(_apiErr(422, {'code': 'council_decision_required', 'message': 'يلزم قرار مجلس الكلية وتاريخه', 'dean_allowed': true})), onCompare: () {}, onExport: () {}, onPublish: () {}));
    await expectNoLayoutErrors(
        tester,
        () => GoTtCompareBody(
              versions: const [GoTtVersionRef(id: 1, number: 1, status: 'published'), GoTtVersionRef(id: 2, number: 2, status: 'draft')],
              against: 1,
              diff: GoTtDiff.fromJson({
                'summary': {'moved': 1, 'same': 4},
                'items': [
                  {'change': 'moved', 'title': 'A very long activity title for the overflow check', 'meeting': 1, 'before': {'day': 'sun', 'period_ids': [1], 'room_id': 4}, 'after': {'day': 'mon', 'period_ids': [2], 'room_id': 4}}
                ],
              }),
            ));
  });

  test('strings have ar and en', () {
    final m = jsonDecode(File('assets/_sidecar/gov_tt_strings_t9.json').readAsStringSync()) as Map<String, dynamic>;
    expect(m, isNotEmpty);
    for (final e in m.entries) {
      final v = e.value as Map<String, dynamic>;
      expect((v['ar'] as String).trim(), isNotEmpty, reason: e.key);
      expect((v['en'] as String).trim(), isNotEmpty, reason: e.key);
    }
  });
}
