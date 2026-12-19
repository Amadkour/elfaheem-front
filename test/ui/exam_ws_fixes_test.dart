// Regressions of the exams redesign's code review: publishing always asks first (and may leave the parents out), the
// results table follows the newest filter, the header's export writes what the table shows, and a student who loses the
// connection still reaches the exams kept on the phone.
import 'dart:io';
import 'dart:typed_data' show Uint8List;

import 'package:dio/dio.dart' show RequestOptions, ResponseBody;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_kit.dart' show showAppSheet;
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/courses/student/my_courses/my_courses_provider.dart';
import 'package:flutter_education_app/features/exams/exam_all.dart' show AllExam;
import 'package:flutter_education_app/features/exams/exam_taking_screen.dart' show ExamSubmitSheet, openEngineExam;
import 'package:flutter_education_app/features/exams/hub/create/create_other_ways.dart' show pickExamToCopy;
import 'package:flutter_education_app/features/exams/offline/offline_exam_screen.dart' show OfflineExamsList;
import 'package:flutter_education_app/features/exams/shared/exam_shared_parts.dart' show ResultCourseFilter;
import 'package:flutter_education_app/features/exams/student_v2/my_exams_screen.dart';
import 'package:flutter_education_app/features/exams/student_v2/stu_exams_view.dart';
import 'package:flutter_education_app/features/exams/workspace/paper/paper_roster.dart' show PaperRosterRow;
import 'package:flutter_education_app/features/exams/workspace/paper/paper_students_tab.dart';
import 'package:flutter_education_app/features/exams/workspace/sheets/results_actions.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/results_data.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/results_tab.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_tab.dart' show LiveStudentsView;
import 'package:flutter_education_app/features/exams/workspace/tabs/students/scheduled_parts.dart' show WsSatEarlier;
import 'package:flutter_education_app/features/exams/workspace/ws_api.dart' show ExamBoard;
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart' show ExamStage;
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';
import 'package:flutter_education_app/features/home/student/home_provider.dart';
import 'package:flutter_education_app/utils/live_events.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../support/stu_exams_samples.dart';
import '../support/xw_live_sample.dart' show xwBoard;
import '../support/xw_results_sample.dart' hide xwBoard;
import '../support/xw_strings.dart';
import 'layout_harness.dart';

const _base = '/api/v1/exam';

void main() {
  setUpAll(loadXwSidecars);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    AppConfig.lang = 'ar';
    AppConfig.disableList = [];
  });

  Widget page(Widget w) => SingleChildScrollView(padding: const EdgeInsets.all(12), child: w);

  Future<void> settle(WidgetTester t, [int n = 30]) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> end(WidgetTester t, FakeApi fake) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
    fake.uninstall();
  }

  void big(WidgetTester t) {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1400, 2400);
    addTearDown(t.view.reset);
  }

  /// The results routes; [attempts] answers the table's read.
  Map<String, FakeHandler> routes(Map<String, dynamic> exam, FakeHandler attempts) => {
        'GET $_base/exams/9': (_) => exam,
        'GET $_base/exams/9/attempts': attempts,
        'GET $_base/exams/9/analytics': (_) => xwAnalytics,
        'GET $_base/exams/9/degrees': (_) => {'items': []},
        'GET /api/v1/courses/7/students': (_) => [for (final e in xwNameMap.entries) {'id': e.key, 'name': e.value}],
      };

  Widget tab(ExamWsContext ws) => page(Builder(builder: (c) => const ResultsTab().build(c, ws)));

  testWidgets('1: the now card publishes nothing by itself; the sheet can leave the parents out', (t) async {
    big(t);
    final bodies = <Object?>[];
    final fake = FakeApi({'POST $_base/exams/9/results/publish': (o) {
      bodies.add(o.data);
      return {'results_published_at': '2026-12-19T10:00:00'};
    }}, latency: const Duration(milliseconds: 5), fallback: (o) {
      bodies.add('${o.method} ${o.uri.path}');
      return const FakeResponse(404, {'detail': 'Not Found'});
    })
      ..install();
    final log = <String>[];
    final ws = ExamWsContext.fake(raw: xwExam(), now: xwNow, log: log);
    await t.pumpWidget(layoutHost(
        page(Column(children: [
          ResultsNowCard(ws: ws),
          Builder(builder: (c) => TextButton(onPressed: () => openResultsSheet(c, ws, WsSheet.publishResults), child: const Text('go'))),
        ])),
        scale: 1));
    await t.tap(find.byKey(const ValueKey('xw.now.primary')));
    await settle(t);
    expect(log, ['sheet:publishResults']);
    expect(bodies, isEmpty);

    await t.tap(find.text('go'));
    await settle(t);
    expect(bodies, isEmpty);
    await t.tap(find.text('أبلِغ أولياء الأمور أيضًا'));
    await settle(t, 6);
    await t.tap(find.byKey(const ValueKey('xw.publish.go')));
    await settle(t);
    expect(bodies, hasLength(1));
    expect('${bodies.single}', isNot(contains('notify_parents: true')));
    expect(log.last, 'refresh');
    await end(t, fake);
  });

  testWidgets('1: telling the parents afterwards asks first', (t) async {
    big(t);
    final exam = xwExam(published: true);
    final fake = FakeApi(routes(exam, (_) => xwAttempts()), latency: const Duration(milliseconds: 5))..install();
    await t.pumpWidget(layoutHost(tab(ExamWsContext.fake(raw: exam, now: xwNow)), scale: 1));
    await settle(t);
    final tool = find.byKey(const ValueKey('xw.res.tool.parents'));
    if (tool.evaluate().isEmpty) {
      await t.tap(find.byKey(const ValueKey('xw.res.moreTools')));
      await settle(t, 8);
    }
    await t.ensureVisible(tool);
    await t.tap(tool);
    await settle(t, 8);
    expect(find.textContaining('سنُبلغ أولياء أمور'), findsOneWidget);
    expect(fake.calls.where((c) => c.method == 'POST'), isEmpty);
    await end(t, fake);
  });

  testWidgets('1: publishing an earlier round from the archive names it and asks first', (t) async {
    big(t);
    final exam = xwExam(round: 3);
    final rounds = {...xwRounds, 'rounds': [for (final r in xwRounds['rounds'] as List) {...(r as Map), if (r['no'] == 2) 'published_at': null}]};
    final sent = <Object?>[];
    final fake = FakeApi({
      ...routes(exam, (_) => xwAttempts(round: 3)),
      'GET $_base/exams/9/rounds': (_) => rounds,
      'POST $_base/exams/9/results/publish': (o) {
        sent.add(o.data);
        return {'results_published_at': '2026-12-19T10:00:00'};
      },
    }, latency: const Duration(milliseconds: 5))
      ..install();
    await t.pumpWidget(layoutHost(tab(ExamWsContext.fake(raw: exam, now: xwNow, round: 1)), scale: 1));
    await settle(t);
    Future<void> ask() async {
      await t.tap(find.byKey(const ValueKey('xw.arc.menu.2')));
      await settle(t, 10);
      await t.tap(find.text('نشر نتائج هذه الدفعة'));
      await settle(t, 10);
      expect(find.textContaining('ستُنشر نتائج الدفعة الثانية (١٨ طالبًا)'), findsOneWidget);
      expect(sent, isEmpty);
    }

    await ask();
    await t.tapAt(const Offset(5, 5)); // closed without an answer
    await settle(t, 10);
    expect(sent, isEmpty);
    await ask();
    await t.tap(find.text('انشر النتائج').last);
    await settle(t);
    expect(sent, hasLength(1));
    expect('${sent.single}', allOf(contains('2'), isNot(contains('notify_parents: true'))));
    await end(t, fake);
  });

  testWidgets('7 + 8: the newest filter wins, a failed one says so, and the export follows the table', (t) async {
    big(t);
    final exam = xwExam()..['course_ids'] = [7, 8];
    List<Map<String, dynamic>> some(int n) => [...(xwAttempts()['items'] as List).take(n).cast<Map<String, dynamic>>()];
    final fake = _SlowApi(
        routes(exam, (o) => switch ('${o.queryParameters['course_id']}') { '7' => {'items': some(3)}, '8' => throw const SocketException('down'), _ => {'items': some(5)} }),
        slow: (o) => '${o.queryParameters['course_id']}' == '7');
    fake.install();
    await t.pumpWidget(layoutHost(tab(ExamWsContext.fake(raw: exam, now: xwNow)), scale: 1));
    await settle(t);
    Future<ResultsFailure?> failure() async {
      try {
        await ResultsOnScreen.of(9);
        return null;
      } on ResultsFailure catch (e) {
        return e;
      }
    }

    final filter = t.widget<ResultCourseFilter>(find.byType(ResultCourseFilter));
    expect((await ResultsOnScreen.of(9))!.stats.entries, hasLength(5));

    filter.onSelect(7); // slow
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('xw.res.loading')), findsOneWidget, reason: 'the old course is not drawn under the new filter');
    filter.onSelect(null);
    await settle(t, 60);
    expect((await ResultsOnScreen.of(9))!.stats.entries, hasLength(5), reason: 'the slower reply of course 7 is dropped');

    filter.onSelect(7);
    await settle(t, 60);
    expect((await ResultsOnScreen.of(9))!.stats.entries, hasLength(3), reason: 'the export has the chosen course');

    filter.onSelect(8);
    await settle(t, 60);
    expect(find.byKey(const ValueKey('xw.res.error')), findsOneWidget);
    expect(await failure(), isNotNull);
    await t.pumpWidget(const SizedBox());
    expect(await ResultsOnScreen.of(9), isNull, reason: 'a closed tab shows nothing');
    await end(t, fake);
  });

  testWidgets('9: graded and hidden while answers wait: the tab offers to publish the graded ones', (t) async {
    big(t);
    final exam = xwExam(open: 2);
    final fake = FakeApi(routes(exam, (_) => xwAttempts(open: 2)), latency: const Duration(milliseconds: 5))..install();
    await t.pumpWidget(layoutHost(tab(ExamWsContext.fake(raw: exam, now: xwNow)), scale: 1));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('xw.res.tool.publishGraded')));
    await settle(t, 10);
    expect(find.byType(PublishResultsSheet), findsOneWidget);
    expect(t.widget<PublishResultsSheet>(find.byType(PublishResultsSheet)).gradedOnly, isTrue);
    await end(t, fake);
  });

  testWidgets('2: the connection goes after the list was read: the exams of the phone come above it', (t) async {
    big(t);
    final storage = await StorageService.getInstance();
    var down = false;
    final fake = FakeApi({'GET $_base/student/exams/all': (_) => down ? throw const SocketException('down') : {'items': stuListItems()}})..install();
    await t.pumpWidget(MultiProvider(providers: [
      ChangeNotifierProvider(create: (_) => MyAuthProvider(storage: storage)),
      ChangeNotifierProvider(create: (_) => HomeProvider()),
      ChangeNotifierProvider(create: (_) => MyCoursesProvider()),
    ], child: layoutHost(const MyExamsScreen(), scaffold: false, scale: 1)));
    await settle(t);
    expect(find.byType(OfflineExamsList), findsNothing);
    down = true;
    LiveEvents.instance.emit(LiveEvents.connectivity, const {});
    await settle(t, 100);
    expect(find.byType(OfflineExamsList), findsOneWidget);
    expect(find.byType(StuExamsView), findsOneWidget);
    down = false;
    LiveEvents.instance.emit(LiveEvents.connectivity, const {});
    await settle(t, 100);
    expect(find.byType(OfflineExamsList), findsNothing);
    await end(t, fake);
  });

  testWidgets('2: a start with no connection turns to the saved copy; a refusal of the server does not', (t) async {
    big(t);
    var down = true;
    final fake = FakeApi({}, fallback: (_) => down ? throw const SocketException('down') : const FakeResponse(409, {'detail': {'code': 'exam_closed', 'message': 'closed'}}))..install();
    late BuildContext ctx;
    await t.pumpWidget(layoutHost(Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    }), scale: 1));
    var turned = 0;
    Future<void> start() async {
      openEngineExam(ctx, {'id': 1, 'title': 'x'}, onUnreachable: () async {
        turned++;
        return true;
      });
      await settle(t, 100);
    }

    await start();
    expect(turned, 1);
    down = false;
    await start();
    expect(turned, 1);
    await end(t, fake);
  });

  testWidgets('11: the paper roster is read again once the exam was', (t) async {
    var reads = 0;
    Widget at(Map<String, dynamic> raw) => layoutHost(
        page(Builder(
            builder: (c) => PaperStudentsTab(loader: (_) async {
                  reads++;
                  return const <PaperRosterRow>[];
                }).build(c, ExamWsContext.fake(raw: raw, now: xwNow)))),
        scale: 1);
    final raw = xwExam()..['delivery'] = 'paper';
    await t.pumpWidget(at(raw));
    await settle(t, 4);
    await t.pumpWidget(at(raw));
    await settle(t, 4);
    expect(reads, 1);
    await t.pumpWidget(at(xwExam()..['delivery'] = 'paper'));
    await settle(t, 4);
    expect(reads, 2);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('who sat an earlier round: one quiet line, only when there is somebody', (t) async {
    Widget view(int n) => page(LiveStudentsView(
        board: ExamBoard.fromJson(xwBoard()..['sat_earlier'] = n), stage: ExamStage.live, onFilter: (_) {}, onRow: (_) {}));
    await expectNoLayoutErrors(t, () => view(12), act: (t) async => expect(find.byType(WsSatEarlier), findsOneWidget));
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(layoutHost(view(0), scale: 1));
    expect(find.byType(WsSatEarlier), findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('the hand-in sheet of 48 questions on a small phone: both buttons are in view', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 640);
    addTearDown(t.view.reset);
    bool? out;
    await t.pumpWidget(layoutHost(Builder(
        builder: (c) => TextButton(
            onPressed: () async => out = await showAppSheet<bool>(
                c,
                (_) => ExamSubmitSheet(answered: 46, left: 2, firstLeft: 4, remainingSeconds: 1934, saved: 1, current: 47,
                    answeredMap: {for (var i = 1; i <= 48; i++) i: i != 4 && i != 9}, flagged: const {6}, onJump: (_) {})),
            child: const Text('go'))), scale: 1.3));
    await t.tap(find.text('go'));
    await settle(t, 20);
    expect(t.takeException(), isNull);
    expect(find.text('ارجع إلى الأسئلة').hitTestable(), findsOneWidget);
    final yes = find.byKey(const ValueKey('exam.submit.confirm'));
    expect(yes.hitTestable(), findsOneWidget);
    await t.tap(yes);
    await settle(t, 20);
    expect(out, isTrue);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('13: the copy picker says the load failed and tries again', (t) async {
    big(t);
    var n = 0;
    await t.pumpWidget(layoutHost(Builder(
        builder: (c) => TextButton(
            onPressed: () => pickExamToCopy(c, load: () async {
                  if (n++ == 0) throw Exception('x');
                  return <AllExam>[];
                }),
            child: const Text('go'))), scale: 1));
    await t.tap(find.text('go'));
    await settle(t, 10);
    expect(find.byKey(const ValueKey('create.copy.error')), findsOneWidget);
    await t.tap(find.descendant(of: find.byKey(const ValueKey('create.copy.error')), matching: find.byType(InkWell)).last);
    await settle(t, 10);
    expect(n, 2);
    expect(find.byKey(const ValueKey('create.copy.error')), findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });
}

/// A [FakeApi] whose [slow] requests answer after the others.
class _SlowApi extends FakeApi {
  _SlowApi(super.routes, {required this.slow}) : super(latency: const Duration(milliseconds: 5));
  final bool Function(RequestOptions o) slow;

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    if (slow(o)) await Future<void>.delayed(const Duration(seconds: 1));
    return super.fetch(o, requestStream, cancelFuture);
  }
}
