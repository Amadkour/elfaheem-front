// Taking an exam through a lost connection (D-1135): the real ExamTakingScreen over FakeApi.
//
// Saves fail while the network is down, so the answer stays in the queue and on the device, and submit refuses to
// finalise with unsaved answers. Once saves recover, a submit that drops on its way tells the student and leaves the
// exam open. A second submit then goes through exactly once, and a tap while it is on its way sends nothing.
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/exams/exam_result_screen.dart';
import 'package:flutter_education_app/features/exams/exam_taking_screen.dart';
import 'package:flutter_education_app/main.dart' show navigatorKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';

Map<String, dynamic> _start() => {
      'exam_session': 's1',
      'attempt': {
        'id': 7, 'state': 'in_progress', 'remaining_seconds': 1800, 'locked': false,
        'paper': {
          'sections': [
            {
              'section_id': 1, 'title': 'Part 1', 'mode': 'online', 'navigation': 'free',
              'questions': [
                {'question_id': 1, 'type': 'true_false', 'points': 1, 'answer': null, 'body': {'prompt': 'Water is a polar molecule.'}},
              ],
            },
          ],
        },
      },
    };

Never _drop(RequestOptions o) => throw DioException.connectionError(requestOptions: o, reason: 'offline');

/// The same attempt in the exam hall (B7): leave rule 10 s → lock, pulse every 5 s.
Map<String, dynamic> _hallStart() {
  final s = _start();
  (s['attempt'] as Map)['proctoring'] = {
    'preset': 'standard', 'device_check': true, 'fullscreen': true, 'warn_each': true,
    'leave': {'enabled': true, 'seconds': 10, 'consequence': 'lock'},
    'evidence': {'photos': false},
    'pulse_seconds': 5, 'away_since': null, 'lock_in': null,
  };
  return s;
}

Future<void> _pumpHall(WidgetTester tester, Map<String, FakeHandler> routes) async {
  final fake = FakeApi({
    'PUT /api/v1/exam/attempts/7/answers': (o) => {'saved': [], 'ignored': [], 'rejected': [], 'remaining_seconds': 1700},
    'POST /api/v1/exam/attempts/7/events': (o) => {'actions': [], 'state': 'in_progress'},
    'GET /api/v1/exam/attempts/7': (o) => {'remaining_seconds': 1700},
    'POST /api/v1/exam/attempts/7/session': (o) => {'exam_session': 's2'},
    ...routes,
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
    child: MaterialApp(navigatorKey: navigatorKey, theme: theme.materialTheme(dark: false), home: ExamTakingScreen(examTitle: 'Chemistry', startReply: _hallStart(), deviceId: 'd1', examId: 3)),
  ));
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _end(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 5));
}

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

  testWidgets('answers survive a dropped connection and the exam is submitted exactly once', (tester) async {
    var online = false, submitOnline = false;
    var saves = 0, submits = 0;
    final fake = FakeApi({
      'PUT /api/v1/exam/attempts/7/answers': (o) {
        saves++;
        if (!online) _drop(o);
        final items = (o.data is Map ? (o.data as Map)['items'] : null) as List? ?? const [];
        return {'saved': [for (final i in items) (i as Map)['question_id']], 'ignored': [], 'rejected': [], 'remaining_seconds': 1700};
      },
      'POST /api/v1/exam/attempts/7/submit': (o) {
        submits++;
        if (!submitOnline) _drop(o);
        return {'result': {'visible': false, 'attempt_id': 7, 'state': 'submitted'}};
      },
      'POST /api/v1/exam/attempts/7/events': (o) => {'actions': [], 'state': 'in_progress'},
      'GET /api/v1/exam/attempts/7': (o) => {'remaining_seconds': 1700},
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
      child: MaterialApp(navigatorKey: navigatorKey, theme: theme.materialTheme(dark: false), home: ExamTakingScreen(examTitle: 'Chemistry', startReply: _start(), deviceId: 'd1', examId: 3)),
    ));
    await tester.pump(const Duration(milliseconds: 300));

    // 1 · offline: the answer is taken, the save fails, the answer is kept on the device
    await tester.tap(find.text('True'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(seconds: 5));                  // the autosave tick
    expect(saves, greaterThan(0));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('exam.pending.7'), isNotNull, reason: 'the unsaved answer must survive on the device');

    // 2 · submit while saves still fail: refused, nothing sent to submit
    await tester.tap(find.byKey(const ValueKey('exam.submit')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 600));                // the hand-in sheet rises (M14)
    await tester.tap(find.byKey(const ValueKey('exam.submit.confirm')));   // the hand-in sheet
    await tester.pump(const Duration(seconds: 1));
    expect(submits, 0, reason: 'never finalise with unsaved answers');
    expect(find.byType(ExamTakingScreen), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));                  // the toast goes

    // 3 · saves are back, the submit itself drops: the student is told, the exam stays open
    online = true;
    await tester.pump(const Duration(seconds: 5));
    expect(prefs.getString('exam.pending.7'), isNull, reason: 'saved on the server: the device copy is cleared');
    await tester.tap(find.byKey(const ValueKey('exam.submit')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 600));                // the hand-in sheet rises (M14)
    await tester.tap(find.byKey(const ValueKey('exam.submit.confirm')));
    await tester.pump(const Duration(seconds: 1));
    expect(submits, 1);
    expect(find.textContaining('The connection dropped before the exam was submitted'), findsOneWidget);
    expect(find.byType(ExamTakingScreen), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));

    // 4 · back online: one submit goes through; a second tap while it is on its way sends nothing
    submitOnline = true;
    await tester.tap(find.byKey(const ValueKey('exam.submit')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 600));                // the hand-in sheet rises (M14)
    await tester.tap(find.byKey(const ValueKey('exam.submit.confirm')));
    await tester.pump(const Duration(milliseconds: 5));
    final bar = find.byKey(const ValueKey('exam.submit'));
    if (bar.evaluate().isNotEmpty) await tester.tap(bar.last, warnIfMissed: false);
    await tester.pump(const Duration(seconds: 2));
    expect(submits, 2, reason: 'one failed submit + exactly one that went through');
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byType(ExamResultScreen), findsOneWidget);
    expect(find.byType(ExamTakingScreen), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('exam hall: a heartbeat that keeps failing never locks on the device', (tester) async {
    var pulses = 0;
    await _pumpHall(tester, {
      'POST /api/v1/exam/attempts/7/pulse': (o) {
        pulses++;
        _drop(o);
      },
    });
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 5));
    }
    expect(pulses, greaterThanOrEqualTo(4), reason: 'the heartbeat keeps beating through the failures');
    expect(find.byKey(const ValueKey('proctor.locked')), findsNothing);
    expect(find.byKey(const ValueKey('proctor.checking')), findsNothing);
    expect(find.text('Water is a polar molecule.'), findsOneWidget, reason: 'the paper stays open');
    await _end(tester);
  });

  testWidgets('exam hall: a 423 from the heartbeat shows the lock screen with the reason', (tester) async {
    await _pumpHall(tester, {
      'POST /api/v1/exam/attempts/7/pulse': (o) =>
          const FakeResponse(423, {'detail': {'code': 'attempt_locked', 'message': 'locked', 'reason': 'leave_timeout'}}),
    });
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('proctor.locked')), findsOneWidget);
    expect(find.text('You stayed away from the exam page too long'), findsOneWidget);
    expect(find.textContaining('Only your teacher can reopen it'), findsOneWidget);
    expect(find.text('Water is a polar molecule.'), findsNothing, reason: 'the lock screen replaces the paper');
    await _end(tester);
  });

  testWidgets('exam hall: leaving shows the server\'s countdown, a return hides it, a late return locks', (tester) async {
    var lockOnReturn = false;
    await _pumpHall(tester, {
      'POST /api/v1/exam/attempts/7/pulse': (o) => {'state': 'in_progress', 'away_since': null, 'lock_in': null, 'actions': []},
      'POST /api/v1/exam/attempts/7/events': (o) {
        final kinds = [for (final e in ((o.data as Map)['events'] as List)) (e as Map)['kind']];
        if (kinds.contains('other_app')) {
          return {'actions': [{'consequence': 'warn', 'category': 'other_app', 'lock_in': 6}], 'state': 'in_progress'};
        }
        if (kinds.contains('resumed') && lockOnReturn) {
          return {'actions': [{'consequence': 'lock', 'category': 'other_app', 'reason': 'leave_timeout'}], 'state': 'locked'};
        }
        return {'actions': [], 'state': 'in_progress'};
      },
    });
    // a system sheet over the app (the phone's `inactive`; a hidden app draws no frames to look at)
    final binding = tester.binding;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byKey(const ValueKey('proctor.leave')), findsNothing, reason: 'under 3 s inactive is nothing');
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('proctor.leave')), findsOneWidget);
    expect(find.text('6'), findsOneWidget, reason: 'the server\'s lock_in replaces the app\'s own guess');

    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('proctor.leave')), findsNothing);
    expect(find.byKey(const ValueKey('proctor.locked')), findsNothing);
    await tester.pump(const Duration(seconds: 5));

    lockOnReturn = true;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(milliseconds: 3200));
    await tester.pump(const Duration(milliseconds: 300));
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('proctor.locked')), findsOneWidget, reason: 'the server locked on the return');
    await _end(tester);
  });
}
