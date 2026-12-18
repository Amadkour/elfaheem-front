// The student's side of a paused exam (E2 / F4): the real ExamTakingScreen over FakeApi.
//
// The save that comes back 423 exam_paused puts the screen into the pause: the overlay covers the paper, the timer
// stays on the frozen time, the answer waits in the queue. The 30 s watch sees the resume, the paper is read again
// and the held answer is sent.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/exams/exam_pause_parts.dart';
import 'package:flutter_education_app/features/exams/exam_taking_screen.dart';
import 'package:flutter_education_app/main.dart' show navigatorKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';

Map<String, dynamic> _paper(String prompt) => {
      'sections': [
        {
          'section_id': 1, 'title': 'Part 1', 'mode': 'online', 'navigation': 'free',
          'questions': [
            {'question_id': 1, 'type': 'true_false', 'points': 1, 'answer': null, 'body': {'prompt': prompt}},
          ],
        },
      ],
    };

Map<String, dynamic> _start() => {
      'exam_session': 's1',
      'attempt': {'id': 7, 'state': 'in_progress', 'remaining_seconds': 1800, 'locked': false, 'paper': _paper('Water is polar.')},
    };

void main() {
  setUpAll(() {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    AppConfig.disableList = [];
    AppConfig.lang = 'en';
  });

  testWidgets('423 exam_paused: overlay, frozen timer, queued answer; the resume reloads the paper and flushes', (tester) async {
    var paused = false;
    var saves = 0;
    final sent = <Object?>[];
    final fake = FakeApi({
      'PUT /api/v1/exam/attempts/7/answers': (o) {
        saves++;
        if (paused) return const FakeResponse(423, {'detail': {'code': 'exam_paused', 'message': 'paused'}});
        final items = (o.data is Map ? (o.data as Map)['items'] : null) as List? ?? const [];
        sent.addAll([for (final i in items) (i as Map)['question_id']]);
        return {'saved': [for (final i in items) (i as Map)['question_id']], 'ignored': [], 'rejected': [], 'remaining_seconds': 1700};
      },
      'GET /api/v1/exam/attempts/7': (o) => paused
          ? {
              'id': 7, 'state': 'in_progress', 'remaining_seconds': null, 'deadline_at': null,
              'paused': {'at': '2026-12-18T10:00:00', 'note': 'Fire drill', 'seconds_left': 1500},
              'paper': {'sections': [], 'hidden': true},
            }
          : {'id': 7, 'state': 'in_progress', 'remaining_seconds': 1500, 'paused': null, 'paper': _paper('Water is polar (v2).')},
      'POST /api/v1/exam/attempts/7/events': (o) => {'actions': [], 'state': 'in_progress'},
      'POST /api/v1/exam/attempts/7/session': (o) => {'exam_session': 's2'},
    }, latency: const Duration(milliseconds: 20))
      ..install();
    addTearDown(fake.uninstall);
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final theme = ThemeConfigProvider(api: ApiClient());
    await tester.pumpWidget(ThemeConfigScope(
      provider: theme,
      child: MaterialApp(navigatorKey: navigatorKey, theme: theme.materialTheme(dark: false), home: ExamTakingScreen(examTitle: 'Chem', startReply: _start(), deviceId: 'd1', examId: 3)),
    ));
    await tester.pump(const Duration(milliseconds: 300));

    // the teacher pauses, then the student answers: the save is refused 423 and the screen goes into the pause
    paused = true;
    await tester.tap(find.text('True'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('exam.paused')), findsOneWidget);
    expect(find.text('Fire drill'), findsOneWidget);
    expect(find.textContaining('25:00'), findsWidgets);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('exam.pending.7'), isNotNull, reason: 'the held answer survives on the device');

    // frozen: ten more seconds change nothing, and the autosave sends nothing while paused
    final savesAtPause = saves;
    await tester.pump(const Duration(seconds: 10));
    expect(find.textContaining('25:00'), findsWidgets);
    expect(saves, savesAtPause, reason: 'no save is attempted while paused');

    // the teacher resumes: the 30 s watch reads the attempt again, the paper comes back, the queue is flushed
    paused = false;
    await tester.pump(const Duration(seconds: 31));
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('exam.paused')), findsNothing);
    expect(find.text('Water is polar (v2).'), findsOneWidget, reason: 'the paper is read again after the resume');
    expect(sent, contains(1), reason: 'the answer held during the pause is sent after it');
    expect(prefs.getString('exam.pending.7'), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
