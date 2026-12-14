// The Studio's export destinations (studio_export_dest*.dart, D-2321 / D-2322): each of the five on its own over
// fakes of the three APIs, the drive rule (one saves with no question, two ask, none offers Connect), Replace
// disabled for a merge and for two files and asked first otherwise, a failed drive that changes nothing else and
// can be tried again, jobChanged running once per draft, a publish after a quick link warning first, the link
// hidden by its kill switch, and the picker, the result and the sheet through the layout harness.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/live/meeting_recording.dart';
import 'package:flutter_education_app/features/records/course_merge_api.dart';
import 'package:flutter_education_app/features/records/material_studio_api.dart';
import 'package:flutter_education_app/features/records/merge_share_link.dart';
import 'package:flutter_education_app/features/records/records_api.dart';
import 'package:flutter_education_app/features/records/studio_export_dest.dart';
import 'package:flutter_education_app/features/records/studio_export_dest_parts.dart';
import 'package:flutter_education_app/features/records/studio_source.dart';
import 'package:flutter_education_app/features/sessions/material/material_guest_links_api.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _long = 'المحاضرة الثالثة: مقدمة طويلة جداً في أساسيات التفاضل والتكامل مع أمثلة محلولة وتمارين إضافية للمراجعة قبل الاختبار';

const _sessions = [MergeSession(id: 1, name: 'Class 1'), MergeSession(id: 2, name: _long), MergeSession(id: 3, name: 'Class 3')];

const _google = CloudAccount(provider: CloudProvider.googleDrive, configured: true, connected: true, email: 'teacher@gmail.com');
const _onedrive = CloudAccount(provider: CloudProvider.onedrive, configured: true, connected: true, email: 'teacher.with.a.long.address@outlook.com');
const _notLinked = CloudAccount(provider: CloudProvider.onedrive, configured: true);

Map<String, dynamic> _draftJson(int id, {String state = 'draft', Map<String, dynamic>? drive}) => {
      'id': id,
      'kind': 'material_draft',
      'title': 'Unit 1',
      'status': 'done',
      'state': state,
      'session_id': 2,
      'duration_seconds': 180.0,
      'can_publish': state == 'draft',
      'can_play': true,
      'drive': drive,
    };

class _Merge implements CourseMergeApi {
  Map<String, dynamic>? driveAnswer = {'status': 'done', 'provider': 'google_drive', 'url': 'https://drive.google.com/file/d/1/view'};
  Object? courseError;
  String state = 'draft';
  Map<String, dynamic>? driveState;
  final courseSaves = <(int, String, int)>[];
  final driveSaves = <CloudProvider>[];

  @override
  Future<MergeDraft?> draft(int draftId) async => MergeDraft.fromJson(_draftJson(draftId, state: state, drive: driveState));
  @override
  Future<(MergeDraft?, int)> saveToCourse(int draftId, {required String title, required int sessionId}) async {
    if (courseError != null) throw courseError!;
    courseSaves.add((draftId, title, sessionId));
    state = 'published';
    return (await draft(draftId), 77);
  }

  @override
  Future<MergeDraft?> saveToDrive(int draftId, {CloudProvider provider = CloudProvider.googleDrive}) async {
    driveSaves.add(provider);
    driveState = driveAnswer; // the job has finished by the first read
    return draft(draftId);
  }

  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('${i.memberName}');
}

class _Drafts implements MaterialStudioApi {
  final published = <(int, MaterialPublishMode)>[];
  final downloads = <int>[];

  @override
  Future<(MaterialDraft?, int)> publish(int draftId, MaterialPublishMode mode) async {
    published.add((draftId, mode));
    return (MaterialDraft.fromJson(_draftJson(draftId, state: 'published')), 5);
  }

  @override
  Future<StudioDownload> downloadDraft(int draftId) async {
    downloads.add(draftId);
    return const StudioDownload(url: 'https://x.test/f', fileName: 'Unit 1.mp4');
  }

  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('${i.memberName}');
}

Map<String, dynamic> _linkJson(int id) => {
      'id': id,
      'token': 'v_${'k' * 31}$id',
      'link': 'https://alfheemacademy.com/s/video/v_${'k' * 31}$id',
      'expires_at': '2026-12-20T10:00:00',
      'views': 0,
      'opened_at': null,
    };

class _Links implements MergeShareLinkApi {
  final rows = <Map<String, dynamic>>[];
  final made = <(int, int?)>[];
  final shareOnlyFlags = <bool>[];
  final revoked = <int>[];
  Object? createError;

  MaterialGuestLinks _list([Map<String, dynamic>? created]) => MaterialGuestLinks.fromJson({'links': rows, 'enabled': true, 'created': ?created});

  @override
  Future<MaterialGuestLinks> list(int draftId) async => _list();
  @override
  Future<MaterialGuestLinks> create(int draftId, {int? expiresDays = kMergeLinkDefaultDays, bool shareOnly = false}) async {
    if (createError != null) throw createError!;
    shareOnlyFlags.add(shareOnly);
    made.add((draftId, expiresDays));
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

class _Rig {
  _Rig({List<CloudAccount> drives = const [_google], List<MergeSession> sessions = _sessions, int? sessionId = 2, bool canReplace = false}) {
    dests = StudioExportDests(
      api: merge,
      drafts: drafts,
      links: links,
      drives: () async => drives,
      saveFile: (url, name, {onProgress}) async {
        onProgress?.call(0.5);
        files.add(name);
        return name;
      },
      sessions: sessions,
      sessionId: sessionId,
      canReplace: canReplace,
      onPublished: () => publishedTold++,
    );
  }

  final merge = _Merge();
  final drafts = _Drafts();
  final links = _Links();
  final files = <String>[];
  var publishedTold = 0;
  late final StudioExportDests dests;
}

RecordItem _item(int id, String status) => RecordItem(id: id, status: status, kind: 'material_draft', title: 'Unit 1');

/// A button that asks [dests.confirm] and keeps the answer.
Widget _confirmHost(StudioExportDests dests, List<bool> answers, {int? draftId}) => Builder(
      builder: (context) => Center(
        child: TextButton(
          key: const ValueKey('ask'),
          onPressed: () async => answers.add(await dests.confirm(context, draftId: draftId)),
          child: const Text('ask'),
        ),
      ),
    );

void main() {
  setUpAll(() {
    final all = json.decode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    all.addAll(json.decode(File('docs/teacher-home/strings/S1.json').readAsStringSync()) as Map<String, dynamic>);
    translation = all;
  });
  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
  });

  group('each destination alone', () {
    testWidgets('module: a new video in the picked class, then onPublished', (t) async {
      final r = _Rig();
      r.dests.setSession(3);
      await r.dests.run(9, StudioDest.module, title: 'Unit 1');
      expect(r.merge.courseSaves, [(9, 'Unit 1', 3)]);
      expect(r.publishedTold, 1);
      final s = r.dests.stateOf(9);
      expect(s.done, isTrue);
      expect(s.dest, StudioDest.module);
      expect(s.note, contains('Class 3'));
    });

    testWidgets("module with no picker: the draft's own class", (t) async {
      final r = _Rig(sessions: const [], sessionId: null);
      await r.dests.run(9, StudioDest.module, title: 'Unit 1');
      expect(r.merge.courseSaves, [(9, 'Unit 1', 2)]);
    });

    testWidgets('replace: publish in the original place, the old file kept', (t) async {
      final r = _Rig(canReplace: true);
      await r.dests.run(9, StudioDest.replace, title: 'Unit 1');
      expect(r.drafts.published, [(9, MaterialPublishMode.replace)]);
      expect(r.publishedTold, 1);
      expect(r.dests.stateOf(9).note, 'sx_replace_done'.tr);
    });

    testWidgets('device: the file is saved with progress', (t) async {
      final r = _Rig();
      await r.dests.run(9, StudioDest.device, title: 'Unit 1');
      expect(r.drafts.downloads, [9]);
      expect(r.files, ['Unit 1.mp4']);
      expect(r.dests.stateOf(9).done, isTrue);
    });

    testWidgets('link: made for the chosen days, never published', (t) async {
      final r = _Rig();
      r.dests.setLinkExpiry(30);
      await r.dests.run(9, StudioDest.link, title: 'Unit 1');
      expect(r.links.made, [(9, 30)]);
      expect(r.merge.courseSaves, isEmpty);
      expect(r.publishedTold, 0);
      final s = r.dests.stateOf(9);
      expect(s.done, isTrue);
      expect(s.link, isNotNull);
      expect(s.note, 'sv_link_done'.tr);
      expect(r.links.shareOnlyFlags, [true]);
    });

    testWidgets('link with the shared-videos switch off: today (not share-only, the old note)', (t) async {
      AppConfig.disableList = ['materials.shared_videos'];
      final r = _Rig();
      await r.dests.run(9, StudioDest.link, title: 'Unit 1');
      expect(r.links.shareOnlyFlags, [false]);
      expect(r.dests.stateOf(9).note, 'vmerge_link_done'.tr);
    });

    testWidgets('a link on a published draft is refused in words', (t) async {
      final r = _Rig();
      await r.dests.run(9, StudioDest.module, title: 'Unit 1');
      await r.dests.run(9, StudioDest.link, title: 'Unit 1');
      expect(r.links.made, isEmpty);
      expect(r.dests.stateOf(9).failed, isTrue);
      expect(r.dests.stateOf(9).note, 'vmerge_err_link_published'.tr);
    });
  });

  group('the drive', () {
    testWidgets('one connected: saved there with no question', (t) async {
      final r = _Rig(drives: const [_google, _notLinked]);
      await r.dests.load();
      expect(r.dests.drives!.length, 1);
      r.dests.pick(StudioDest.drive);
      expect(r.dests.problem, isNull);
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: StudioDestPicker(r.dests)), scale: 1));
      expect(find.byKey(const ValueKey('sx.drive.to')), findsOneWidget);
      expect(find.byKey(const ValueKey('sx.drive.google_drive')), findsNothing);
      await r.dests.run(9, StudioDest.drive, title: 'Unit 1');
      expect(r.merge.driveSaves, [CloudProvider.googleDrive]);
      expect(r.dests.stateOf(9).driveUrl, startsWith('https://drive.google.com'));
    });

    testWidgets('two connected: the chosen one', (t) async {
      final r = _Rig(drives: const [_google, _onedrive]);
      await r.dests.load();
      r.dests.pick(StudioDest.drive);
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: StudioDestPicker(r.dests)), scale: 1));
      expect(find.byKey(const ValueKey('sx.drive.google_drive')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('sx.drive.onedrive')));
      await t.pump();
      expect(r.dests.provider, CloudProvider.onedrive);
      await r.dests.run(9, StudioDest.drive, title: 'Unit 1');
      expect(r.merge.driveSaves, [CloudProvider.onedrive]);
    });

    testWidgets('none connected: Export cannot start, the tile offers Connect', (t) async {
      final r = _Rig(drives: const [_notLinked]);
      await r.dests.load();
      r.dests.pick(StudioDest.drive);
      expect(r.dests.problem, 'sx_drive_none'.tr);
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: StudioDestPicker(r.dests)), scale: 1));
      expect(find.byKey(const ValueKey('sx.drive.connect')), findsOneWidget);
      await r.dests.run(9, StudioDest.drive, title: 'Unit 1');
      expect(r.merge.driveSaves, isEmpty);
      expect(r.dests.stateOf(9).failed, isTrue);
    });

    testWidgets('a failed drive changes nothing else and can be tried again from the card', (t) async {
      final r = _Rig();
      r.merge.driveAnswer = {'status': 'failed', 'code': 'cloud_quota', 'error': 'No room in your Drive'};
      await r.dests.run(9, StudioDest.drive, title: 'Unit 1');
      expect(r.dests.stateOf(9).failed, isTrue);
      expect(r.dests.stateOf(9).note, 'No room in your Drive');
      expect(r.merge.courseSaves, isEmpty);
      expect(r.drafts.published, isEmpty);
      expect(r.files, isEmpty);
      r.merge.driveAnswer = {'status': 'done', 'provider': 'google_drive', 'url': 'https://drive.google.com/file/d/1/view'};
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: StudioDestResult(r.dests, 9, 'Unit 1')), scale: 1));
      await t.tap(find.byKey(const ValueKey('sx.result.9.retry')));
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(r.merge.driveSaves.length, 2);
      expect(r.dests.stateOf(9).done, isTrue);
      expect(find.byKey(const ValueKey('sx.result.9.drive')), findsOneWidget);
    });
  });

  group('replace', () {
    testWidgets('disabled for a merged video and for two files', (t) async {
      final merge = _Rig();
      expect(merge.dests.disabledReason(StudioDest.replace), 'sx_replace_merge_off'.tr);
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: StudioDestPicker(merge.dests)), scale: 1));
      await t.tap(find.byKey(const ValueKey('sx.dest.replace')));
      await t.pump();
      expect(merge.dests.picked, StudioDest.module);
      expect(t.widget<Text>(find.byKey(const ValueKey('sx.dest.replace.line'))).data, 'sx_replace_merge_off'.tr);

      final one = _Rig(canReplace: true);
      expect(one.dests.disabledReason(StudioDest.replace), isNull);
      one.dests.pick(StudioDest.replace);
      one.dests.twoFiles = true;
      expect(one.dests.disabledReason(StudioDest.replace), 'sx_replace_two_off'.tr);
      expect(one.dests.problem, 'sx_replace_two_off'.tr);
      await one.dests.run(9, StudioDest.replace, title: 'Unit 1');
      expect(one.drafts.published, isEmpty);
    });

    testWidgets('asks first; No stops the export', (t) async {
      final r = _Rig(canReplace: true);
      r.dests.pick(StudioDest.replace);
      final answers = <bool>[];
      await t.pumpWidget(layoutHost(_confirmHost(r.dests, answers), scale: 1));
      await t.tap(find.byKey(const ValueKey('ask')));
      await t.pumpAndSettle();
      expect(find.textContaining('sx_replace_confirm'.tr), findsOneWidget);
      await t.tap(find.text('sx_replace'.tr).last);
      await t.pumpAndSettle();
      expect(answers, [true]);
      await t.tap(find.byKey(const ValueKey('ask')));
      await t.pumpAndSettle();
      await t.tapAt(const Offset(2, 2)); // the scrim: no
      await t.pumpAndSettle();
      expect(answers, [true, false]);
    });
  });

  testWidgets('jobChanged runs the armed destination once per finished draft', (t) async {
    final r = _Rig();
    r.dests.jobChanged([_item(9, 'done'), _item(10, 'uploading'), _item(11, 'failed')], title: 'Unit 1');
    await t.pump();
    r.dests.jobChanged([_item(9, 'done'), _item(10, 'uploading')], title: 'Unit 1');
    await t.pump();
    expect(r.merge.courseSaves, [(9, 'Unit 1', 2)]);
    r.dests.jobChanged([_item(9, 'done'), _item(10, 'done')], title: 'Unit 1');
    await t.pump();
    expect(r.merge.courseSaves.map((e) => e.$1), [9, 10]);
    expect(r.dests.stateOf(11).idle, isTrue);
  });

  testWidgets('a quick link, then a publish on the same draft: it warns that the link stops', (t) async {
    final r = _Rig();
    await r.dests.run(9, StudioDest.link, title: 'Unit 1');
    r.dests.pick(StudioDest.module);
    final answers = <bool>[];
    await t.pumpWidget(layoutHost(_confirmHost(r.dests, answers, draftId: 9), scale: 1));
    await t.tap(find.byKey(const ValueKey('ask')));
    await t.pumpAndSettle();
    expect(find.text('sx_link_stops'.tr), findsOneWidget);
    await t.tapAt(const Offset(2, 2));
    await t.pumpAndSettle();
    expect(answers, [false]);
    await r.dests.run(9, StudioDest.module, title: 'Unit 1');
    expect(r.dests.stateOf(9).link, isNull); // the server revoked it on publish
  });

  testWidgets('the link kill switch hides the tile', (t) async {
    AppConfig.disableList = [kMergeLinkFeatureKey];
    final r = _Rig();
    expect(r.dests.offered(StudioDest.link), isFalse);
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: StudioDestPicker(r.dests)), scale: 1));
    expect(find.byKey(const ValueKey('sx.dest.link')), findsNothing);
    expect(find.byKey(const ValueKey('sx.dest.module')), findsOneWidget);
    AppConfig.disableList = [kStudioExportOptionsKey];
    expect(studioExportOptionsOn, isFalse);
  });

  testWidgets('a refused course save says why', (t) async {
    final r = _Rig();
    r.merge.courseError = ApiException(message: 'x', statusCode: 400, code: 'session_other_course');
    await r.dests.run(9, StudioDest.module, title: 'Unit 1');
    expect(r.dests.stateOf(9).failed, isTrue);
    expect(r.dests.stateOf(9).note, 'vmerge_err_session_other_course'.tr);
    expect(r.publishedTold, 0);
  });

  group('layouts', () {
    testWidgets('the picker: each tile picked, two drives, the class list', (t) async {
      for (final d in StudioDest.values) {
        await expectNoLayoutErrors(t, () {
          final r = _Rig(drives: const [_google, _onedrive], canReplace: d == StudioDest.replace);
          r.dests.load();
          r.dests.pick(d);
          return SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(16), child: StudioDestPicker(r.dests)));
        });
      }
    });

    testWidgets('the picker with no drive', (t) async {
      await expectNoLayoutErrors(t, () {
        final r = _Rig(drives: const []);
        r.dests.load();
        r.dests.pick(StudioDest.drive);
        return SingleChildScrollView(child: StudioDestPicker(r.dests));
      });
    });

    testWidgets('the result: a made link, a drive copy, a failure', (t) async {
      final link = _Rig();
      final drive = _Rig();
      final failed = _Rig();
      failed.merge.courseError = ApiException(message: 'x', statusCode: 400, code: 'session_other_course');
      await link.dests.run(9, StudioDest.link, title: 'Unit 1');
      await drive.dests.run(9, StudioDest.drive, title: 'Unit 1');
      await failed.dests.run(9, StudioDest.module, title: 'Unit 1');
      await expectNoLayoutErrors(
        t,
        () => SingleChildScrollView(
          child: Column(children: [
            StudioDestResult(link.dests, 9, _long),
            StudioDestResult(drive.dests, 9, 'Unit 1'),
            StudioDestResult(failed.dests, 9, 'Unit 1'),
            StudioDestResult(failed.dests, 99, 'Unit 1'), // not run: nothing
          ]),
        ),
      );
    });

    testWidgets('the sheet from Another destination, then Go', (t) async {
      final r = _Rig();
      await r.dests.run(9, StudioDest.device, title: 'Unit 1');
      await expectNoLayoutErrors(
        t,
        () => SingleChildScrollView(child: StudioDestResult(r.dests, 9, 'Unit 1')),
        act: (t) async {
          await t.tap(find.byKey(const ValueKey('sx.result.9.other')));
          await t.pump(const Duration(milliseconds: 400));
          expect(find.byKey(const ValueKey('sx.picker')), findsOneWidget);
        },
      );
      r.dests.pick(StudioDest.module);
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: StudioDestResult(r.dests, 9, 'Unit 1')), scale: 1));
      await t.tap(find.byKey(const ValueKey('sx.result.9.other')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('sx.sheet.go')));
      await t.pumpAndSettle();
      expect(r.merge.courseSaves, [(9, 'Unit 1', 2)]);
      expect(find.byKey(const ValueKey('sx.picker')), findsNothing);
    });
  });
}
