// The results archive and the round bar (F3, D-2809): no overflow at 320 and 1400 wide, Arabic and English, text at 130 %.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/exam_rounds.dart';
import 'package:flutter_education_app/features/exams/hub/result/exam_result_widgets.dart';
import 'package:flutter_education_app/features/exams/hub/result/result_archive.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _p1 = 'r1-202612140900', _p2 = 'r1-202612150900', _p3 = 'r2-202612160900';

final _info = RoundsInfo.fromJson({
  'current': 3,
  'rounds': [
    {
      'no': 1,
      'label': 'الدفعة الصباحية للطلاب المتأخرين عن موعد الاختبار الأول',
      'opened_at': '2026-12-14T09:00:00',
      'closed_at': '2026-12-15T12:00:00',
      'students': 132,
      'published_at': '2026-12-15T13:00:00',
      'key': {'all': true, 'count': 132},
      'periods': [
        {'id': _p1, 'from': '2026-12-14T09:10:00', 'to': '2026-12-14T11:40:00', 'students': 98, 'submitted': 98, 'graded': 90, 'average': 71.5, 'pass_rate': 82},
        {'id': _p2, 'from': '2026-12-15T21:05:00', 'to': '2026-12-16T02:30:00', 'students': 34, 'submitted': 34, 'graded': 34, 'average': 64, 'pass_rate': 70},
      ],
    },
    {
      'no': 2,
      'opened_at': '2026-12-16T09:00:00',
      'closed_at': '2026-12-16T12:00:00',
      'students': 1,
      'key': {'all': false, 'count': 0},
      'periods': [
        {'id': _p3, 'from': '2026-12-16T09:10:00', 'to': '2026-12-16T09:10:00', 'students': 1, 'submitted': 1, 'graded': 0},
      ],
    },
    {'no': 3, 'current': true, 'opened_at': '2026-12-17T09:00:00', 'students': 0, 'periods': []},
  ],
  'repeats': {'count': 3, 'student_ids': [11, 12, 13]},
});

void main() {
  testWidgets('archive with a merge selected', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
              child: ResultArchiveView(
                info: _info,
                selection: const PeriodSelection({_p1, _p3}),
                onToggle: (_) {},
                onToggleRound: (_, _) {},
                onShow: () {},
                onExport: () {},
                onRoundAction: (_, _) {},
                busyRound: 2,
              ),
            ));
  });

  testWidgets('archive with nothing selected', (tester) async {
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: ResultArchiveView(info: _info, selection: const PeriodSelection(), onToggle: (_) {})));
  });

  testWidgets('archive empty', (tester) async {
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: ResultArchiveView(info: RoundsInfo.fromJson({'current': 2}), selection: const PeriodSelection(), onToggle: (_) {})));
  });

  testWidgets('round bar with period chips', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => ResultRoundBar(
              archive: false,
              archiveCount: 12,
              onArchive: (_) {},
              line: resultRoundLine(name: 'الدفعة الثالثة للطلاب المتأخرين عن الموعد', openedAt: DateTime.utc(2026, 12, 14, 9), students: 128),
              periods: _info.round(1)!.periods,
              period: _p2,
              onPeriod: (_) {},
            ));
  });

  testWidgets('round bar on the archive', (tester) async {
    await expectNoLayoutErrors(tester, () => ResultRoundBar(archive: true, archiveCount: 2, onArchive: (_) {}));
  });

  testWidgets('board head with the pick rule', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => ArchiveBoardHead(
              line: '٣ فترات · ١٣٣ طالبًا · الدفعة الصباحية للطلاب المتأخرين، الدفعة ٢',
              repeated: 3,
              pick: ResultPick.best,
              onPick: (_) {},
              onBack: () {},
              questionsNote: true,
            ));
  });

  testWidgets('rename sheet', (tester) async {
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: RenameRoundSheet(round: _info.round(1)!)));
  });
}
