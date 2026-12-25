import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/org/advising/adv_appt_models.dart';
import 'package:flutter_education_app/features/org/advising/adv_models.dart';
import 'package:flutter_education_app/features/org/advising/adv_parts.dart';
import 'package:flutter_education_app/features/org/advising/adv_threads.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

void main() {
  test('confidential flag, queue filter and even-out reach the server only when set', () {
    expect(const AdvThreadDraft().toJson().containsKey('sensitive'), isFalse);
    expect(const AdvThreadDraft(sensitive: true).toJson()['sensitive'], true);
    final q = const AdvThreadQuery().withFilter('unassigned');
    expect(q.filter, 'unassigned');
    expect(q.toQuery()['unassigned'], true);
    expect(const AdvPlanRequest(mode: 'rebalance', even: true).toJson()['even'], true);
    expect(const AdvPlanRequest(mode: 'distribute', even: true).toJson().containsKey('even'), isFalse);
    final d = AdvThreadDetail.fromJson({
      'thread': {'id': 1, 'sensitive': true, 'unassigned': true},
      'steps': [
        {'step': 'vice_dean', 'at': '2026-12-24T10:00:00', 'manual': false},
      ],
      'next_step': 'dean',
    });
    expect(d.thread.sensitive && d.thread.unassigned, isTrue);
    expect(d.steps.single.step, 'vice_dean');
    expect(d.nextStep, 'dean');
  });

  testWidgets('thread head with the ladder and the queue', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: AdvThreadHeader(
          thread: const AdvThread(id: 1, subject: 'تعارض في جدول المقررات الدراسية للفصل الحالي', studentName: 'نور محمود القاضي', sensitive: true, unassigned: true, workItemId: 12),
          steps: [for (final s in ['advisor', 'director', 'vice_dean', 'dean']) AdvThreadStep(step: s, at: DateTime.utc(2026, 12, 24, 10), manual: s == 'dean')],
          onAssign: () {},
        ),
      ),
    );
  });

  testWidgets('a former student\'s conversation: the chip, no composer', (tester) async {
    final thread = AdvThread.fromJson(const {'id': 2, 'subject': 'متابعة', 'student_name': 'سارة محمود', 'removed': true, 'unassigned': true});
    expect(thread.removed, isTrue);
    await expectNoLayoutErrors(
      tester,
      () => AdvThreadView(load: AdvLoad.ready, thread: thread, composer: const Text('composer'), onAssign: () {}),
    );
    await tester.pumpWidget(layoutHost(AdvThreadView(load: AdvLoad.ready, thread: thread, composer: const Text('composer'), onAssign: () {})));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('composer'), findsNothing);
    expect(find.byType(AdvFormerChip), findsOneWidget);
    expect(find.byType(TextButton), findsNothing);
  });
}
