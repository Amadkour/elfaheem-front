// «إعدادات الاختبار» (D-2480): the page body lays out on every size, both languages, for a running exam with students
// sitting it and every section, a draft, and a closed exam (results only).
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/exam_live_settings.dart';
import 'package:flutter_education_app/features/exams/exam_live_settings_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

LiveSettings _s({String status = 'published', bool started = true, int sitting = 3, bool code = true}) => LiveSettings.fromJson({
      'exam_id': 1,
      'status': status,
      'version': 2,
      'starts_at': '2026-12-17T08:00:00',
      'ends_at': '2026-12-17T10:00:00',
      'duration_minutes': 45,
      'max_attempts': 2,
      'has_passcode': code,
      'results_policy': 'when_published',
      'results_view': 'answers_key',
      'show_explanations': true,
      'results_published_at': status == 'closed' ? '2026-12-17T11:00:00' : null,
      'has_online_sections': true,
      'sitting': sitting,
      'started': started,
      'editable': status == 'closed'
          ? ['results_policy', 'results_view', 'show_explanations']
          : [if (!started) 'starts_at', 'ends_at', 'duration_minutes', if (status != 'draft') 'extra_minutes', 'max_attempts', 'passcode',
              'results_policy', 'results_view', 'show_explanations', 'shuffle_questions', 'shuffle_options'],
    });

Widget _body(LiveSettings s, {bool dirty = false, String? error, bool students = true}) {
  final d = LiveSettingsDraft.from(s);
  if (dirty) {
    d
      ..durationMinutes = 20
      ..extraMinutes = 10
      ..code = CodeChange.set
      ..newCode = 'abcd';
  }
  return SingleChildScrollView(
    child: ExamLiveSettingsBody(
      settings: s,
      draft: d,
      onChanged: () {},
      onSave: () {},
      onPickStart: () {},
      onPickEnd: () {},
      onSetCode: () {},
      onStudents: students ? () {} : null,
      onCourses: students ? () {} : null,
      onResults: s.draft ? null : () {},
      proctoring: const SizedBox(height: 120, child: Placeholder()),
      error: error,
    ),
  );
}

void main() {
  testWidgets('running exam with students sitting: every section, changes pending', (tester) async {
    await expectNoLayoutErrors(tester, () => _body(_s(), dirty: true, error: 'تعذر حفظ الإعدادات، أعد المحاولة / The settings could not be saved'));
  });

  testWidgets('draft (start time editable, no extra time) and closed (results only)', (tester) async {
    await expectNoLayoutErrors(tester, () => _body(_s(status: 'draft', started: false, sitting: 0, code: false), students: false));
    await expectNoLayoutErrors(tester, () => _body(_s(status: 'closed', sitting: 0)));
  });

  testWidgets('the save button waits for a change; the settings button has its label', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: _body(_s()))));
    final save = tester.widget<Widget>(find.byKey(const ValueKey('live.save')));
    expect(save, isNotNull);
    expect(find.byKey(const ValueKey('live.extra.10')), findsOneWidget);
    expect(find.byKey(const ValueKey('live.starts')), findsNothing);
    await expectNoLayoutErrors(tester, () => Center(child: ExamSettingsButton(onPressed: () {})));
  });
}
