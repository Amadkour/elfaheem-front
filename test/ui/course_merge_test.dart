// "Merge videos" on the teacher's course page (course_merge_*.dart): the pick's rules, where the Studio's first cuts
// come from, the plain-values widgets on every screen size and language (no overflow, text scale 1.3), the "select
// videos" page (order marks, the bar, a refused merge) and the save sheet (course · device · Drive: each on its own, a
// failed Drive save loses nothing, the Drive hidden behind a quiet link when it is not linked) — and (teacher-home C3)
// a class's videos picked already with each video's number in its class, and the fourth destination, a quick share
// link on the draft: made on its own, found again when the sheet reopens, revoked, hidden by either kill switch.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppButton, AppChip;
import 'package:flutter_education_app/features/courses/course_space/course_teacher_sessions.dart';
import 'package:flutter_education_app/features/live/meeting_recording.dart';
import 'package:flutter_education_app/features/records/course_merge_api.dart';
import 'package:flutter_education_app/features/records/course_merge_page.dart';
import 'package:flutter_education_app/features/records/course_merge_parts.dart';
import 'package:flutter_education_app/features/records/material_studio_api.dart';
import 'package:flutter_education_app/features/records/merge_share_link.dart';
import 'package:flutter_education_app/features/records/records_share_api.dart';
import 'package:flutter_education_app/features/records/studio_project.dart';
import 'package:flutter_education_app/features/records/studio_source.dart';
import 'package:flutter_education_app/features/sessions/material/material_guest_links_api.dart';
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

Map<String, dynamic> _linkJson(int id, {String? expires = '2026-12-20T10:00:00', int views = 0}) => {
      'id': id,
      'token': 'v_${'k' * 31}$id',
      'link': 'https://alfheemacademy.com/s/video/v_${'k' * 31}$id',
      'expires_at': expires,
      'views': views,
      'opened_at': views > 0 ? '2026-12-13T10:00:00' : null,
    };

/// The draft's guest links on a fake server: create adds one, revoke drops it, [createError] refuses.
class _Links implements MergeShareLinkApi {
  _Links({List<Map<String, dynamic>>? have, this.enabled = true}) : rows = [...?have];
  final List<Map<String, dynamic>> rows;
  final bool enabled;
  Object? createError;
  final made = <int?>[];
  final revoked = <int>[];

  MaterialGuestLinks _list([Map<String, dynamic>? created]) =>
      MaterialGuestLinks.fromJson({'links': rows, 'enabled': enabled, 'created': ?created});

  @override
  Future<MaterialGuestLinks> list(int draftId) async => _list();
  @override
  Future<MaterialGuestLinks> create(int draftId, {int? expiresDays = kMergeLinkDefaultDays, bool shareOnly = false}) async {
    if (createError != null) throw createError!;
    made.add(expiresDays);
    final row = _linkJson(40 + made.length);
    rows.insert(0, row);
    return _list(row);
  }

  @override
  Future<MaterialGuestLinks> revoke(int draftId, int linkId) async {
    revoked.add(linkId);
    rows.removeWhere((r) => r['id'] == linkId);
    return _list();
  }
}

Text _line(WidgetTester t, String key) => t.widget<Text>(find.byKey(ValueKey(key)));

void main() {
  setUpAll(() {
    translation = json.decode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  });
  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
  });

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

    testWidgets('the quick share link: choosing how long, the made link, a refusal', (t) async {
      final link = MaterialGuestLink.fromJson(_linkJson(7, views: 12))!;
      final never = MaterialGuestLink.fromJson(_linkJson(8, expires: null))!;
      Widget sheet(Set<MergeDest> sel, Map<MergeDest, MergeDestState> st, {MaterialGuestLink? l, int? days = 7}) => SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: MergeSaveLayout(
              name: TextEditingController(text: _long),
              sessions: _sessions,
              sessionId: 2,
              selected: sel,
              states: st,
              driveLinked: true,
              showLink: true,
              linkExpiry: days,
              link: l,
              onToggle: (_) {},
              onLinkExpiry: (_) {},
              onCopyLink: () {},
              onShareLink: () {},
              onRevokeLink: () {},
              onSave: () {},
              onDone: () {},
            ),
          );
      await expectNoLayoutErrors(t, () => sheet({MergeDest.link}, const {}));
      await expectNoLayoutErrors(t, () => sheet({MergeDest.course, MergeDest.link}, const {}, days: null));
      await expectNoLayoutErrors(
          t, () => sheet(const {}, {MergeDest.link: MergeDestState(phase: MergeDestPhase.done, note: 'vmerge_link_done'.tr)}, l: link));
      await expectNoLayoutErrors(
          t, () => sheet(const {}, {MergeDest.link: MergeDestState(phase: MergeDestPhase.done, note: 'vmerge_link_live'.tr)}, l: never));
      await expectNoLayoutErrors(
          t, () => sheet({MergeDest.link}, {MergeDest.link: MergeDestState(phase: MergeDestPhase.failed, note: 'vmerge_err_draft_not_ready'.tr)}));
      await expectNoLayoutErrors(t, () => SingleChildScrollView(child: MergeShareLinkPanel(link: link, onCopy: () {}, onRevoke: () {})));
      await expectNoLayoutErrors(t, () => SingleChildScrollView(child: MergeLinkExpiryPicker(onExpiry: (_) {})));
    });

    testWidgets('a video tile with its number in its class', (t) async {
      await expectNoLayoutErrors(t, () => MergeVideoTile(video: _videos()[2], order: 3, number: 12, onTap: () {}));
      await t.pumpWidget(layoutHost(MergeVideoTile(video: _videos()[1], number: 2), scale: 1));
      expect(find.textContaining('Video 2 · '), findsOneWidget);
    });

    testWidgets('the Classes card with Merge videos and Shared videos', (t) async {
      await expectNoLayoutErrors(
          t,
          () => SingleChildScrollView(
                child: CtSessionsCard(
                    count: 12, onAdd: () {}, onMeetNow: () {}, onRepeating: () {}, onMerge: () {}, onShared: () {}, child: const SizedBox(height: 40)),
              ));
      expect(find.byKey(const ValueKey('course_sessions.merge_videos')), findsNothing); // torn down
      // «فيديوهات مُشاركة» sits in the card beside Merge (D-2332); null hides it
      var shared = 0;
      await t.pumpWidget(layoutHost(CtSessionsCard(count: 2, onMerge: () {}, onShared: () => shared++, child: const SizedBox()), scale: 1));
      await t.tap(find.byKey(const ValueKey('course_sessions.shared_videos')));
      expect(shared, 1);
      await t.pumpWidget(layoutHost(CtSessionsCard(count: 2, onMerge: () {}, child: const SizedBox()), scale: 1));
      expect(find.byKey(const ValueKey('course_sessions.shared_videos')), findsNothing);
    });
  });

  group('select videos', () {
    Future<_Merge> open(WidgetTester t, {_Merge? api, int? sessionId}) async {
      final a = api ?? _Merge();
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(420, 900);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(layoutHost(CourseMergePickPage(courseId: 4, sessionId: sessionId, api: a, drafts: _Drafts()), scaffold: false, scale: 1));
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

    testWidgets("a class's Merge: its videos are picked in order, each shows its number in the class", (t) async {
      await open(t, sessionId: 2);
      MergeVideoTile tileOf(int id) => t.widget<MergeVideoTile>(find.ancestor(of: find.byKey(ValueKey('vmerge.video.$id')), matching: find.byType(MergeVideoTile)));
      int order(int id) => tileOf(id).order;
      expect([order(3), order(4), order(1), order(5)], [1, 2, 0, 0]);
      expect([tileOf(3).number, tileOf(4).number, tileOf(5).number], [1, 2, 1]);
      expect(_line(t, 'vmerge.pick.summary').data, contains('2 videos selected'));
      await t.tap(find.byKey(const ValueKey('vmerge.video.3'))); // still the teacher's: drop one
      await t.pump();
      expect(order(4), 1);
    });

    testWidgets('fewer than two videos: nothing to pick', (t) async {
      await open(t, api: _Merge()..data = CourseMergeVideos(items: _videos(1), sessions: _sessions));
      expect(find.text('Not enough videos to merge'), findsOneWidget);
      expect(find.byKey(const ValueKey('vmerge.pick.go')), findsNothing);
    });
  });

  group('the save sheet', () {
    Future<(_Merge, List<String>, List<int>)> open(WidgetTester t, {_Merge? api, bool showDevice = true, _Links? links, bool showLink = false}) async {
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
            links: links ?? _Links(),
            showLink: showLink,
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

    testWidgets('the quick link on its own: 7 days, made and copied, the draft never published', (t) async {
      final links = _Links();
      final (api, files, told) = await open(t, links: links, showLink: true, showDevice: false);
      expect(find.byKey(const ValueKey('vmerge.dest.link')), findsOneWidget);
      await t.tapAt(t.getTopLeft(find.byKey(const ValueKey('vmerge.dest.course'))) + const Offset(24, 24)); // off: only the link
      await t.tap(find.byKey(const ValueKey('vmerge.dest.link')));
      await t.pump();
      expect(find.byKey(const ValueKey('vmerge.link.honest')), findsOneWidget);
      expect(t.widget<AppChip>(find.byKey(const ValueKey('vmerge.link.expiry.7'))).selected, isTrue);
      await t.tap(find.byKey(const ValueKey('vmerge.save.go')));
      await settle(t);
      expect(links.made, [7]);
      expect(api.courseSaves, isEmpty);
      expect(told, isEmpty);
      expect(files, isEmpty);
      expect(_line(t, 'vmerge.dest.link.line').data, 'Link ready and copied');
      expect(find.byKey(const ValueKey('vmerge.link.panel.41')), findsOneWidget);
      expect(find.byKey(const ValueKey('vmerge.save.done')), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('a refused link keeps the course save; reopened, the live link shows; Revoke stops it', (t) async {
      final links = _Links()..createError = ApiException(message: 'x', statusCode: 409, code: 'material_draft_not_ready');
      final (api, _, told) = await open(t, links: links, showLink: true, showDevice: false);
      await t.tap(find.byKey(const ValueKey('vmerge.dest.link')));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('vmerge.save.go')));
      await settle(t);
      expect(told, [1]);
      expect(api.courseSaves.length, 1);
      expect(_line(t, 'vmerge.dest.link.line').data, contains('still being made'));
      expect(find.byKey(const ValueKey('vmerge.save.kept')), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 6));

      final again = _Links(have: [_linkJson(5, views: 3)]);
      await open(t, links: again, showLink: true);
      await settle(t);
      expect(_line(t, 'vmerge.dest.link.line').data, 'A link is live for this video');
      expect(find.byKey(const ValueKey('vmerge.link.panel.5')), findsOneWidget);
      expect(_line(t, 'vmerge.link.facts').data, startsWith('3 views'));
      await t.tap(find.byKey(const ValueKey('vmerge.link.revoke')));
      await t.pump();
      await t.tap(find.text('Revoke').last); // the confirm
      await settle(t);
      expect(again.revoked, [5]);
      expect(find.byKey(const ValueKey('vmerge.link.panel.5')), findsNothing);
      expect(find.byKey(const ValueKey('vmerge.dest.link')), findsOneWidget); // a new one can be made
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('the server has the link off, or a kill switch: no link destination', (t) async {
      await open(t, links: _Links(enabled: false), showLink: true);
      await settle(t);
      expect(find.byKey(const ValueKey('vmerge.dest.link')), findsNothing);
      AppConfig.disableList = ['materials.merge_link'];
      await t.pumpWidget(const SizedBox());
      await open(t, links: _Links());
      await settle(t);
      expect(find.byKey(const ValueKey('vmerge.dest.link')), findsNothing);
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
