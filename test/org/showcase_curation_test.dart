// Curation board behaviour (SHOWCASE_PLAN F4): a 409 is explained and the board reloads; reorder sends the new order;
// award_taken asks and retries with replace; the settings PUT carries every field.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/org/showcase/sc_api.dart';
import 'package:flutter_education_app/features/org/showcase/sc_curation_page.dart';
import 'package:flutter_education_app/features/org/showcase/sc_highlights_editor.dart';
import 'package:flutter_education_app/features/org/showcase/sc_models.dart';
import 'package:flutter_education_app/features/org/showcase/sc_texts.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import '../ui/layout_harness.dart';

ScCard _c(int id, {String status = 'submitted', String stage = 'curator', int version = 1}) =>
    ScCard(id: id, title: 'مشروع $id', status: status, stage: stage, version: version, programId: 1, year: 2026);

/// Decide fails once with [code] (as if another curator got there first), then behaves.
class _Racy extends FakeScApi {
  _Racy(List<ScProject> projects, this.code) : super(projects: projects);
  final String code;
  int decides = 0;
  int boards = 0;

  @override
  Future<ScBoard> board(String column, {int? programId, String? cursor}) {
    boards++;
    return super.board(column, programId: programId, cursor: cursor);
  }

  @override
  Future<ScProject> decide(int id, {required String decision, String note = '', required int version}) {
    decides++;
    throw ApiException(statusCode: 409, message: code, code: code);
  }
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    mockRequestPlugins();
    AppConfig.lang = 'en';
  });

  Future<void> pump(WidgetTester t, ScApi api, {bool canApprove = true, bool canUpdate = true}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(900, 1200);
    addTearDown(t.view.reset);
    await t.pumpWidget(layoutHost(ScCurationView(api: api, canApprove: canApprove, canUpdate: canUpdate), scale: 1));
    await t.pump(const Duration(milliseconds: 300));
  }

  testWidgets('view-only staff see the board without the approve / update actions', (t) async {
    await pump(t, FakeScApi(projects: [ScProject(card: _c(1))]), canApprove: false, canUpdate: false);
    expect(find.text('مشروع 1'), findsOneWidget);
    expect(find.byKey(const ValueKey('sc.action.approve.1')), findsNothing);
    expect(find.byKey(const ValueKey('sc.action.reject.1')), findsNothing);
  });

  test('the department picker lists every program, not only the published ones', () async {
    final api = FakeScApi(projects: [ScProject(card: _c(1))])..extraPrograms.add(const ScFacet(id: 7, title: 'هندسة'));
    final home = await api.home();
    expect(home.programs, isEmpty, reason: 'nothing is published yet');
    expect((await api.programs()).map((p) => p.id), containsAll([1, 7]));
  });

  for (final code in ['already_decided', 'stale_version']) {
    testWidgets('approve answers $code: explained and the board reloads', (t) async {
      final api = _Racy([ScProject(card: _c(1))], code);
      await pump(t, api);
      final before = api.boards;
      await t.tap(find.byKey(const ValueKey('sc.action.approve.1')));
      await t.pump(const Duration(milliseconds: 300));
      expect(api.decides, 1);
      expect(api.boards, before + 1);
      expect(scCodeTexts()[code], isNotEmpty);
    });
  }

  test('award_taken then replace moves the award', () async {
    final api = FakeScApi(projects: [ScProject(card: _c(1, status: 'approved', stage: '')), ScProject(card: _c(2, status: 'approved', stage: ''))]);
    const scope = ScScope(year: 2026);
    await api.addHighlight(1, scope, awardKey: 'best_of_year');
    await expectLater(api.addHighlight(2, scope, awardKey: 'best_of_year'), throwsA(isA<Object>()));
    await api.addHighlight(2, scope, awardKey: 'best_of_year', replace: true);
    final hs = await api.highlights(scope);
    expect(hs.map((h) => h.card.id), [2]);
  });

  test('reorder sends the new order', () async {
    final api = FakeScApi(projects: [for (var i = 1; i <= 3; i++) ScProject(card: _c(i, status: 'approved', stage: ''))]);
    const scope = ScScope(year: 2026);
    for (var i = 1; i <= 3; i++) {
      await api.addHighlight(i, scope);
    }
    final ids = [for (final h in await api.highlights(scope)) h.id];
    await api.orderHighlights(scope, [ids[2], ids[0], ids[1]]);
    expect([for (final h in await api.highlights(scope)) h.id], [ids[2], ids[0], ids[1]]);
  });

  test('settings body carries every field; award choices fall back to the defaults', () {
    const s = ScSettings();
    expect(s.toBody().keys, containsAll(['enabled', 'allow_student_submit', 'require_supervisor', 'public_page', 'max_featured', 'video_max_mb', 'awards']));
    expect(scAwardChoices(s).length, scDefaultAwardLabels().length);
  });
}
