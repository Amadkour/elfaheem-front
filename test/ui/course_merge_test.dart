// "Merge videos" on the teacher's course page (course_merge_*.dart): the pick's rules, where the Studio's first cuts
// come from, the plain-values widgets on every screen size and language (no overflow, text scale 1.3), the "select
// videos" page (order marks, the bar, a refused merge) and the save sheet (course · device · Drive: each on its own, a
// failed Drive save loses nothing, the Drive hidden behind a quiet link when it is not linked).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppButton;
import 'package:flutter_education_app/features/courses/course_space/course_teacher_sessions.dart';
import 'package:flutter_education_app/features/live/meeting_recording.dart';
import 'package:flutter_education_app/features/records/course_merge_api.dart';
import 'package:flutter_education_app/features/records/course_merge_page.dart';
import 'package:flutter_education_app/features/records/course_merge_parts.dart';
import 'package:flutter_education_app/features/records/material_studio_api.dart';
import 'package:flutter_education_app/features/records/records_share_api.dart';
import 'package:flutter_education_app/features/records/studio_project.dart';
import 'package:flutter_education_app/features/records/studio_source.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _long = 'المحاضرة الثالثة: مقدمة طويلة جداً في أساسيات التفاضل والتكامل مع أمثلة محلولة وتمارين إضافية للمراجعة قبل الاختبار';

List<MergeVideo> _videos([int n = 6]) => [
      for (var i = 1; i <= n; i++)
        MergeVideo(
          id: i,
          title: i == 3 ? _long : 'Lecture $i — limits and continuity',
          sessionId: (i + 1) ~/ 2,
          sessionName: i == 5 ? _long : 'Class ${(i + 1) ~/ 2}',
          duration: 600.0 * i,
          size: 52428800 * i,
          audio: i == 4,
        ),
    ];

const _sessions = [MergeSession(id: 1, name: 'Class 1'), MergeSession(id: 2, name: _long), MergeSession(id: 3, name: 'Class 3')];

Map<String, dynamic> _draftJson(int id, {String status = 'done', String state = 'draft', Map<String, dynamic>? drive, String? error}) => {
      'id': id,
      'kind': 'material_draft',
      'title': 'Unit 1',
      'status': status,
      'state': state,
      'session_id': 2,
      'duration_seconds': 180.0,
      'operation': 'merge',
      'op_params': {
        'segments': [
          {'id': 2, 'title': 'B', 'duration': 60.0},
          {'id': 1, 'title': 'A', 'duration': 120.0},
        ],
      },
      'can_publish': status == 'done' && state == 'draft',
      'can_play': status == 'done',
      'drive': drive,
      'error': error,
    };

class _Merge implements CourseMergeApi {
  CourseMergeVideos data = CourseMergeVideos(items: _videos(), sessions: _sessions);
  Object? startError;
  CloudAccount? account = const CloudAccount(provider: CloudProvider.googleDrive, configured: true, connected: true, email: 'teacher@gmail.com');
  Map<String, dynamic>? driveAnswer = {'status': 'done', 'provider': 'google_drive', 'url': 'https://drive.google.com/file/d/1/view'};
  Object? courseError;
  String state = 'draft';
  Map<String, dynamic>? driveState;
  final started = <List<int>>[];
  final courseSaves = <(String, int)>[];
  var driveSaves = 0;

  @override
  Future<CourseMergeVideos> videos(int courseId) async => data;
  @override
  Future<MergeDraft?> start(int courseId, List<int> ids, {String? title}) async {
    started.add(ids);
    if (startError != null) throw startError!;
    return MergeDraft.fromJson(_draftJson(9, status: 'failed', error: 'The server stopped'));
  }

  @override
  Future<MergeDraft?> draft(int draftId) async => MergeDraft.fromJson(_draftJson(draftId, state: state, drive: driveState));
  @override
  Future<(MergeDraft?, int)> saveToCourse(int draftId, {required String title, required int sessionId}) async {
    if (courseError != null) throw courseError!;
    courseSaves.add((title, sessionId));
    state = 'published';
    return (await draft(draftId), 77);
  }

  @override
  Future<MergeDraft?> saveToDrive(int draftId, {CloudProvider provider = CloudProvider.googleDrive}) async {
    driveSaves++;
    driveState = driveAnswer; // the job has finished by the first read
    return draft(draftId);
  }

  @override
  Future<CloudAccount?> drive() async => account;
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('${i.memberName}');
}

class _Drafts implements MaterialStudioApi {
  @override
  Future<StudioDownload> downloadDraft(int draftId) async => const StudioDownload(url: 'https://x.test/f', fileName: 'Unit 1.mp4');
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('${i.memberName}');
}

Text _line(WidgetTester t, String key) => t.widget<Text>(find.byKey(ValueKey(key)));

void main() {
  setUpAll(() {
    translation = json.decode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  });
  setUp(() => AppConfig.lang = 'en');

  group('the pick', () {
    test('keeps the order of picking, drops on a second tap, stops at the most', () {
      var p = const MergePick();
      p = p.toggle(5, max: 3).toggle(2, max: 3).toggle(9, max: 3);
      expect(p.ids, [5, 2, 9]);
      expect([p.orderOf(5), p.orderOf(2), p.orderOf(9), p.orderOf(1)], [1, 2, 3, 0]);
      expect(identical(p.toggle(1, max: 3), p), isTrue);
      p = p.toggle(5, max: 3);
      expect(p.ids, [2, 9]);
      expect(p.orderOf(9), 2);
      expect(p.ready(2), isTrue);
      expect(const MergePick([4]).ready(2), isFalse);
      expect(p.keep(_videos(2)).ids, [2]);
      expect(const MergePick([1, 3]).totalSeconds(_videos()), 2400);
    });

    test('a merged draft says where each video starts; the Studio opens with one clip per video', () {
      final d = MergeDraft.fromJson(_draftJson(9, drive: {'status': 'failed', 'code': 'cloud_quota', 'error': 'No room'}))!;
      expect(d.cuts, [60.0]);
      expect(d.drive!.failed, isTrue);
      expect(d.drive!.error, 'No room');
      final e = StudioEdit.original(180, cuts: d.cuts);
      expect([for (final c in e.clips) (c.start, c.end)], [(0.0, 60.0), (60.0, 180.0)]);
      expect(e.isOriginal(180), isFalse); // so an untouched merge can still be exported and saved
      expect(StudioEdit.original(180).clips.length, 1);
      expect(StudioEdit.original(180, cuts: const [0.05, 60, 60.1, 179.95, 400]).clips.length, 2);
      expect(StudioHistory.start(180, cuts: d.cuts).current.clips.length, 2);
    });

    test('a refusal reads in the person’s language', () {
      String text(String code) => courseMergeErrorText(ApiException(message: 'x', statusCode: 422, code: code));
      expect(text('merge_other_course'), contains('another course'));
      AppConfig.lang = 'ar';
      expect(text('merge_other_course'), contains('دورة أخرى'));
      expect(text('cloud_not_connected'), contains('Drive'));
    });
  });

  group('layouts', () {
    testWidgets('the select-videos list', (t) async {
      await expectNoLayoutErrors(t, () => MergePickLayout(videos: _videos(), pick: const MergePick(), onToggle: (_) {}, onMerge: () {}));
      await expectNoLayoutErrors(t, () => MergePickLayout(videos: _videos(), pick: const MergePick([3, 1, 4]), max: 3, onToggle: (_) {}, onMerge: () {}));
      await expectNoLayoutErrors(t, () => MergePickLayout(videos: _videos(), pick: const MergePick([3, 1]), busy: true));
      await expectNoLayoutErrors(t, () => MergePickLayout(videos: _videos(1), pick: const MergePick()));
    });

    testWidgets('the joining card', (t) async {
      final running = MergeDraft.fromJson({..._draftJson(9, status: 'assembling'), 'stage': 'processing', 'progress': 42})!.item;
      await expectNoLayoutErrors(t, () => const MergePreparingView(count: 3));
      await expectNoLayoutErrors(t, () => MergePreparingView(item: running, count: 3, onStop: () {}));
      await expectNoLayoutErrors(t, () => MergePreparingView(error: 'vmerge_prep_failed_text'.tr, count: 3, onRetry: () {}, onBack: () {}));
    });

    testWidgets('the destinations', (t) async {
      Widget sheet(Set<MergeDest> sel, Map<MergeDest, MergeDestState> st, {bool linked = true, bool busy = false}) => SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: MergeSaveLayout(
              name: TextEditingController(text: _long),
              sessions: _sessions,
              sessionId: 2,
              selected: sel,
              states: st,
              driveLinked: linked,
              driveCanLink: !linked,
              driveEmail: 'a.very.long.teacher.address@university-example.edu.sa',
              busy: busy,
              onToggle: (_) {},
              onSession: (_) {},
              onLinkDrive: () {},
              onOpenDrive: () {},
              onSave: () {},
              onDone: () {},
            ),
          );
      await expectNoLayoutErrors(t, () => sheet({MergeDest.course}, const {}));
      await expectNoLayoutErrors(t, () => sheet({MergeDest.course, MergeDest.device, MergeDest.drive}, const {}, linked: false));
      await expectNoLayoutErrors(
          t,
          () => sheet({MergeDest.course, MergeDest.device, MergeDest.drive}, {
                MergeDest.course: MergeDestState(phase: MergeDestPhase.done, note: vmergeText('vmerge_course_done_in', {'session': _long})),
                MergeDest.device: MergeDestState(phase: MergeDestPhase.working, note: 'vmerge_device_working'.tr, progress: 0.4),
                MergeDest.drive: MergeDestState(phase: MergeDestPhase.failed, note: 'vmerge_drive_failed'.tr),
              }));
      await expectNoLayoutErrors(
          t,
          () => sheet(const {}, {
                MergeDest.course: MergeDestState(phase: MergeDestPhase.done, note: 'vmerge_course_done'.tr),
                MergeDest.drive: MergeDestState(phase: MergeDestPhase.done, note: 'vmerge_drive_done'.tr),
              }));
    });

    testWidgets('the Classes card with Merge videos', (t) async {
      await expectNoLayoutErrors(
          t,
          () => SingleChildScrollView(
                child: CtSessionsCard(count: 12, onAdd: () {}, onMeetNow: () {}, onRepeating: () {}, onMerge: () {}, child: const SizedBox(height: 40)),
              ));
      expect(find.byKey(const ValueKey('course_sessions.merge_videos')), findsNothing); // torn down
    });
  });

  group('select videos', () {
    Future<_Merge> open(WidgetTester t, {_Merge? api}) async {
      final a = api ?? _Merge();
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(420, 900);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(layoutHost(CourseMergePickPage(courseId: 4, api: a, drafts: _Drafts()), scaffold: false, scale: 1));
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      return a;
    }

    testWidgets('two videos in order, then Merge in the Studio; a failed merge says why and offers Try again', (t) async {
      final api = await open(t);
      AppButton go() => t.widget<AppButton>(find.byKey(const ValueKey('vmerge.pick.go')));
      expect(go().onPressed, isNull);
      expect(_line(t, 'vmerge.pick.summary').data, 'No video selected yet');
      await t.tap(find.byKey(const ValueKey('vmerge.video.2')));
      await t.pump();
      expect(go().onPressed, isNull);
      expect(_line(t, 'vmerge.pick.summary').data, 'Select one more video to merge');
      await t.tap(find.byKey(const ValueKey('vmerge.video.1')));
      await t.pump();
      expect(_line(t, 'vmerge.pick.summary').data, contains('2 videos selected'));
      expect(t.widget<MergeVideoTile>(find.widgetWithText(MergeVideoTile, 'Lecture 2 — limits and continuity')).order, 1);
      expect(t.widget<MergeVideoTile>(find.widgetWithText(MergeVideoTile, 'Lecture 1 — limits and continuity')).order, 2);
      expect(go().onPressed, isNotNull);
      await t.tap(find.byKey(const ValueKey('vmerge.pick.go')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
      expect(api.started, [
        [2, 1]
      ]);
      expect(_line(t, 'vmerge.prep.text').data, 'The server stopped');
      expect(find.byKey(const ValueKey('vmerge.prep.retry')), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('a video of another course is refused in words', (t) async {
      final api = await open(t, api: _Merge()..startError = ApiException(message: 'x', statusCode: 422, code: 'merge_other_course'));
      await t.tap(find.byKey(const ValueKey('vmerge.video.1')));
      await t.tap(find.byKey(const ValueKey('vmerge.video.2')));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('vmerge.pick.go')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
      expect(api.started.length, 1);
      expect(_line(t, 'vmerge.prep.text').data, contains('another course'));
    });

    testWidgets('fewer than two videos: nothing to pick', (t) async {
      await open(t, api: _Merge()..data = CourseMergeVideos(items: _videos(1), sessions: _sessions));
      expect(find.text('Not enough videos to merge'), findsOneWidget);
      expect(find.byKey(const ValueKey('vmerge.pick.go')), findsNothing);
    });
  });

  group('the save sheet', () {
    Future<(_Merge, List<String>, List<int>)> open(WidgetTester t, {_Merge? api, bool showDevice = true}) async {
      final a = api ?? _Merge();
      final files = <String>[];
      final told = <int>[];
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(420, 1400);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(layoutHost(
        SingleChildScrollView(
          child: MergeSaveSheet(
            draftId: 9,
            title: 'Unit 1',
            sessions: _sessions,
            sessionId: 2,
            api: a,
            drafts: _Drafts(),
            showDevice: showDevice,
            onSavedInCourse: () => told.add(1),
            saveFile: (url, name, {onProgress}) async {
              files.add(name);
              return name;
            },
          ),
        ),
        scale: 1,
      ));
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      return (a, files, told);
    }

    Future<void> settle(WidgetTester t) async {
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
    }

    testWidgets('course + device + Drive; a failed Drive save keeps the rest and can be tried again', (t) async {
      final (api, files, told) = await open(t, api: _Merge()..driveAnswer = {'status': 'failed', 'code': 'cloud_quota', 'error': 'No room in your Drive'});
      expect(find.byKey(const ValueKey('vmerge.dest.drive')), findsOneWidget);
      expect(find.byKey(const ValueKey('vmerge.drive.hint')), findsNothing);
      await t.tap(find.byKey(const ValueKey('vmerge.dest.device')));
      await t.tap(find.byKey(const ValueKey('vmerge.dest.drive')));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('vmerge.save.go')));
      await settle(t);
      expect(api.courseSaves, [('Unit 1', 2)]);
      expect(told, [1]);
      expect(files, ['Unit 1.mp4']);
      expect(_line(t, 'vmerge.dest.course.line').data, contains('Saved in the course'));
      expect(_line(t, 'vmerge.dest.device.line').data, 'Saved on this device');
      expect(_line(t, 'vmerge.dest.drive.line').data, 'No room in your Drive');
      expect(find.byKey(const ValueKey('vmerge.save.kept')), findsOneWidget);
      // again: only the Drive runs
      api.driveAnswer = {'status': 'done', 'provider': 'google_drive', 'url': 'https://drive.google.com/file/d/1/view'};
      await t.tap(find.byKey(const ValueKey('vmerge.save.go')));
      await settle(t);
      expect(api.courseSaves.length, 1);
      expect(files.length, 1);
      expect(api.driveSaves, 2);
      expect(_line(t, 'vmerge.dest.drive.line').data, 'Saved to your Drive');
      expect(find.byKey(const ValueKey('vmerge.drive.open')), findsOneWidget);
      expect(find.byKey(const ValueKey('vmerge.save.done')), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 6)); // the notice leaves
    });

    testWidgets('no Drive linked: a quiet link instead of the destination; no device where it cannot save', (t) async {
      final (api, _, _) = await open(t,
          api: _Merge()..account = const CloudAccount(provider: CloudProvider.googleDrive, configured: true), showDevice: false);
      expect(find.byKey(const ValueKey('vmerge.dest.drive')), findsNothing);
      expect(find.byKey(const ValueKey('vmerge.dest.device')), findsNothing);
      expect(find.byKey(const ValueKey('vmerge.drive.hint')), findsOneWidget);
      expect(find.byKey(const ValueKey('vmerge.drive.link')), findsOneWidget);
      expect(api.driveSaves, 0);
    });

    testWidgets('a server that cannot link a drive shows neither; a refused course save says why and loses nothing', (t) async {
      final (api, _, told) = await open(t,
          api: _Merge()
            ..account = const CloudAccount(provider: CloudProvider.googleDrive, configured: false)
            ..courseError = ApiException(message: 'x', statusCode: 422, code: 'session_other_course'));
      expect(find.byKey(const ValueKey('vmerge.dest.drive')), findsNothing);
      expect(find.byKey(const ValueKey('vmerge.drive.hint')), findsNothing);
      await t.tap(find.byKey(const ValueKey('vmerge.save.go')));
      await settle(t);
      expect(told, isEmpty);
      expect(_line(t, 'vmerge.dest.course.line').data, contains('another course'));
      expect(find.byKey(const ValueKey('vmerge.save.kept')), findsOneWidget);
      api.courseError = null;
      await t.tap(find.byKey(const ValueKey('vmerge.save.go')));
      await settle(t);
      expect(told, [1]);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('a draft already in the course opens with that said', (t) async {
      await open(t, api: _Merge()..state = 'published');
      await settle(t);
      expect(_line(t, 'vmerge.dest.course.line').data, 'Saved in the course');
    });
  });

  test('the Studio source of a merged draft: no Merge tool, drafts, its own frames events', () {
    final s = MergeStudioSource(baseDraftId: 9, api: _Merge(), drafts: _Drafts());
    expect(s.drafts, isTrue);
    expect(s.tools.map((x) => x.name), isNot(contains('merge')));
    expect(s.jobEventKind, 'material_edit');
    expect(s.framesEventKind, 'material_draft_frames');
    expect(const RecordFrames(status: 'unavailable').status, 'unavailable');
  });
}
