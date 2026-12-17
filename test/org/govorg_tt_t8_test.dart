// Gov timetable T8: TT-F01 for the landing card, the wizard, the build progress and the result card; the §4.1 table.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_build.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_home.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_models.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_wizard.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

GoTtBoard _board({String status = 'draft', int placed = 0, int unplaced = 0, int hard = 0}) => GoTtBoard(
      versionId: 1,
      revision: 2,
      status: status,
      places: [for (var i = 0; i < placed; i++) GoTtPlace(key: 'k$i')],
      unplaced: unplaced,
      healthHard: hard,
      canEdit: true,
    );

const _pre = GoTtPreflight(lines: [
  GoTtPreflightLine(code: 'cannot_fit', blocker: true, text: 'لا توجد معامل كافية: 14 فترة مطلوبة و8 متاحة فقط.', fixKind: 'add_room'),
  GoTtPreflightLine(code: 'split_mismatch', text: 'المجموعة ب في «برمجة» بلا لقاء عملي.', fixKind: 'open_course'),
], ready: false);

void main() {
  setUp(() => AppConfig.lang = 'ar');

  test('the landing card follows the plan table', () {
    expect(goTtNext().step, GoTtStep.start);
    expect(goTtNext(board: _board(), dataMissing: 4).step, GoTtStep.data);
    expect(goTtNext(board: _board(), total: 182).step, GoTtStep.build);
    expect(goTtNext(board: _board(placed: 176, unplaced: 6)).step, GoTtStep.rest);
    expect(goTtNext(board: _board(placed: 182)).step, GoTtStep.review);
    expect(goTtNext(board: _board(status: 'approved', placed: 1)).step, GoTtStep.publish);
    expect(goTtNext(board: _board(status: 'published', placed: 1)).step, GoTtStep.view);
    expect(goTtNext(board: _board(placed: 176, unplaced: 6)).sentence, contains('176'));
  });

  test('the job and result parse; sidecar strings have ar + en', () {
    final j = GoTtBuildJob.fromJson({'id': 'a', 'status': 'done', 'progress': 100, 'result': {'required': 182, 'placed': 176, 'left': 6, 'summary_ar': 'وُزِّع 176 من 182 لقاءً.', 'summary_en': '176 of 182', 'fallback': 'cancelled'}});
    expect(j.done, true);
    final s = GoTtBuildSummary.fromResult(j.result);
    expect((s.placed, s.left, s.stopped), (176, 6, true));
    final side = <String, dynamic>{for (final e in (jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>).entries) if (e.key.startsWith('gov_tt_')) e.key: e.value};
    expect(side, isNotEmpty);
    for (final e in side.entries) {
      expect((e.value as Map)['ar'], isNotEmpty, reason: e.key);
      expect((e.value as Map)['en'], isNotEmpty, reason: e.key);
    }
  });

  testWidgets('TT-F01 landing card', (tester) async {
    await expectNoLayoutErrors(tester, () => GoTtLandingCard(next: goTtNext(board: _board(placed: 176, unplaced: 6)), onPrimary: () {}));
  });

  for (final step in [0, 1, 2]) {
    testWidgets('TT-F01 wizard step $step', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
          child: GoTtWizard(
            step: step,
            onStep: (_) {},
            termName: 'الفصل الدراسي الأول 2026',
            parity: false,
            onParity: (_) {},
            preflight: _pre,
            onOpenFix: (_) {},
            buildStep: const GoTtBuildProgress(progress: 40, onStop: null),
          ),
        ),
      );
    });
  }

  testWidgets('TT-F01 build progress and result card', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: Column(children: [
          GoTtBuildProgress(progress: 62, onStop: () {}),
          GoTtBuildResultCard(summary: const GoTtBuildSummary(required: 182, placed: 176, left: 6, stopped: true), onUndo: () {}, onFixRest: () {}, onImprove: () {}),
          const GoTtBuildResultCard(summary: GoTtBuildSummary(required: 10, placed: 10)),
        ]),
      ),
    );
  });
}
