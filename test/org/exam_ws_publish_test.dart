// Exams redesign P3: «أرسله للطلاب» — what is sent for «الآن» and «في موعد», what stops it, and the two calls.
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/publish_sheet.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/settings_logic.dart';
import 'package:flutter_education_app/features/exams/exam_live_settings.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/questions/questions_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/scheduled_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/exam_ws_samples.dart';
import '../support/fake_api.dart';
import '../support/xw_strings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadXwSidecars);
  setUp(() {
    mockRequestPlugins();
    AppConfig.disableList = [];
    AppConfig.lang = 'ar';
  });

  final view = wsExamView(wsExam(ExamStage.draft))!;
  final start = wsNow.add(const Duration(days: 1));

  test('now: nothing to save first; a forgotten start is cleared', () {
    expect(wsPublishBody(view.exam, WsPublishPlan.from(view.exam, now: wsNow)), isEmpty);
    final old = wsExamView({...wsExam(ExamStage.draft), 'starts_at': wsIso(const Duration(days: -1))})!;
    final plan = WsPublishPlan.from(old.exam, now: wsNow);
    expect(plan.scheduled, isFalse);
    final body = wsPublishBody(old.exam, plan);
    expect(body.containsKey('starts_at'), isTrue);
    expect(body['starts_at'], isNull);
    expect(body['expected_version'], 3);
  });

  test('scheduled: the start, the end and the minutes go first', () {
    final body = wsPublishBody(view.exam, WsPublishPlan(scheduled: true, start: start, end: start.add(const Duration(hours: 2)), duration: 45));
    expect(body.keys, containsAll(['starts_at', 'ends_at', 'duration_minutes', 'expected_version']));
    expect(body['duration_minutes'], 45);
  });

  test('what stops it', () {
    expect(wsPublishProblems(view, const WsPublishPlan(duration: 30), now: wsNow), isEmpty);
    expect(wsPublishProblems(view, const WsPublishPlan(scheduled: true, duration: 30), now: wsNow), hasLength(1), reason: 'no start chosen');
    expect(wsPublishProblems(view, WsPublishPlan(scheduled: true, start: wsNow.subtract(const Duration(hours: 1)), duration: 30), now: wsNow), hasLength(1));
    expect(wsPublishProblems(view, const WsPublishPlan(), now: wsNow), hasLength(1), reason: 'neither minutes nor an end');
    expect(wsPublishProblems(view, WsPublishPlan(scheduled: true, start: start, end: start, duration: 30), now: wsNow), hasLength(1));
    expect(wsPublishProblems(wsExamView(wsExam(ExamStage.draft, empty: true))!, const WsPublishPlan(duration: 30), now: wsNow), isNotEmpty);
  });

  test('the calls: times, then publish; a refused save stops there', () async {
    var refuse = false;
    final fake = FakeApi({
      'PUT /api/v1/exam/exams/7/live-settings': (_) =>
          refuse ? const FakeResponse(409, {'detail': {'code': 'stale_version', 'message': 'x'}}) : wsLiveSettings(status: 'draft'),
      'POST /api/v1/exam/exams/7/publish': (_) => wsExam(ExamStage.scheduled),
    }, latency: Duration.zero)
      ..install();
    addTearDown(fake.uninstall);
    expect(await runWsPublish(view.exam, const WsPublishPlan(duration: 30)), isNull);
    expect([for (final c in fake.calls) c.method], ['POST']);
    fake.reset();
    expect(await runWsPublish(view.exam, WsPublishPlan(scheduled: true, start: start, duration: 30)), isNull);
    expect([for (final c in fake.calls) c.method], ['PUT', 'POST']);
    fake.reset();
    refuse = true;
    expect(await runWsPublish(view.exam, WsPublishPlan(scheduled: true, start: start, duration: 30)), isNotEmpty);
    expect([for (final c in fake.calls) c.method], ['PUT', 'GET'], reason: 'a refusal reads the exam again');
  });

  test('a publish that fails after the times were saved: the retry carries the new version, «الآن» clears the saved start', () async {
    final d = wsExamView(wsExam(ExamStage.draft))!.exam;
    // a server that keeps its state: it refuses an old version and the first publish
    var version = 3, publishes = 0;
    Object? startsAt;
    final puts = <Map>[];
    Map<String, dynamic> exam() => {...wsExam(ExamStage.draft), 'version': version, 'starts_at': startsAt};
    final fake = FakeApi({
      'GET /api/v1/exam/exams/7': (_) => exam(),
      'PUT /api/v1/exam/exams/7/live-settings': (o) {
        final b = o.data as Map;
        puts.add(b);
        if (b['expected_version'] != version) return const FakeResponse(409, {'detail': {'code': 'stale_version', 'message': 'x'}});
        if (b.containsKey('starts_at')) startsAt = b['starts_at'];
        version++;
        return wsLiveSettings(status: 'draft', over: {'version': version, 'starts_at': startsAt, 'ends_at': null, 'duration_minutes': 30});
      },
      'POST /api/v1/exam/exams/7/publish': (_) =>
          ++publishes < 3 ? const FakeResponse(422, {'detail': {'code': 'policy_x', 'message': 'x'}}) : {...exam(), 'status': 'published'},
    }, latency: Duration.zero)
      ..install();
    addTearDown(fake.uninstall);
    final later = WsPublishPlan(scheduled: true, start: start, duration: 30);
    expect(await runWsPublish(d, later), isNotNull);
    expect(await runWsPublish(d, later), isNotNull, reason: 'refused by the publish, not by a stale version');
    expect(puts, hasLength(1), reason: 'the times are already right');
    expect(startsAt, isNotNull);
    expect(await runWsPublish(d, const WsPublishPlan(duration: 30)), isNull);
    expect(startsAt, isNull, reason: 'sent now: no start is left behind');
    expect(puts.last['expected_version'], 4);
  });

  test('moving the window keeps its length; model answers are counted', () {
    final end = start.add(const Duration(hours: 2));
    expect(wsShiftedEnd(start: start, end: end, newStart: start.add(const Duration(days: 1))), end.add(const Duration(days: 1)));
    expect(wsMissingAnswers(view), 2);
  });

  test('settings: why a field is locked', () {
    final live = LiveSettings.fromJson(wsLiveSettings());
    final g = wsSample(ExamStage.live).guards;
    expect(wsFieldLock(live, g, 'starts_at'), contains('بدأ الاختبار'));
    expect(wsFieldLock(live, g, 'ends_at'), isNull);
    final paused = wsSample(ExamStage.paused).guards;
    expect(wsFieldLock(live, paused, 'duration_minutes'), 'بعد الاستئناف');
    final closed = LiveSettings.fromJson(wsLiveSettings(status: 'closed'));
    final after = wsSample(ExamStage.results).guards;
    expect(wsFieldLock(closed, after, 'passcode'), contains('مغلق'));
    expect(wsFieldLock(closed, after, 'results_policy'), isNull);
  });
}
