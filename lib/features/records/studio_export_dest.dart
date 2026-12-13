// lib/features/records/studio_export_dest.dart — where a Studio export goes (D-2321, D-2322). Pure: the controller
// the Export panel's "Where should the video go?" reads; the widgets are studio_export_dest_parts.dart.
//
// Five single-choice destinations of a finished Studio draft, each on a call that already exists:
//   module   POST /studio/drafts/{did}/publish {mode: new, title, session_id}   CourseMergeApi.saveToCourse
//   replace  POST /studio/drafts/{did}/publish {mode: replace}                  MaterialStudioApi.publish
//   drive    POST /studio/drafts/{did}/drive {provider} + job_updated{kind: material_drive}   CourseMergeApi.saveToDrive
//   link     /studio/drafts/{did}/guest-links                                   MergeShareLinkApi (merge_share_link.dart)
//   device   POST /studio/drafts/{did}/download + the platform's saver          MaterialStudioApi.downloadDraft
//
// Single choice because publishing revokes the draft's quick link (and a published draft gets no new one). The
// Studio asks [StudioExportDests.confirm] before the render, then hands every job refresh to [jobChanged], which
// runs the picked destination ONCE per finished draft; the job card shows [stateOf] (StudioDestResult) with
// "Another destination". Every failure is that destination's note: nothing throws and nothing else is undone.
// Replace only where the Studio allows it (a single material's Studio, one file): the server refuses it for a
// merged video (422 bad_mode). Kill switch `materials.export_options` (off: the Studio keeps its old pills).
// Strings: `sx_*` (docs/teacher-home/strings/S1.json) and the `vmerge_*` notes. Tests:
// test/ui/studio_export_dest_test.dart.
library;

import 'dart:async' show unawaited;

import 'package:flutter/foundation.dart' show ChangeNotifier, TargetPlatform, VoidCallback, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart' show BuildContext, MaterialPageRoute, Navigator, RouteSettings;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/live/event_wait.dart';
import 'package:flutter_education_app/design/app_kit.dart' show appConfirm, showAppNotice;
import 'package:flutter_education_app/features/live/meeting_recording.dart' show CloudAccount, CloudProvider, RemoteMeetingRecordingApi;
import 'package:flutter_education_app/features/live/meeting_recording_sheets.dart' show CloudDrivesPage;
import 'package:flutter_education_app/features/courses/shared_videos/shared_videos_api.dart' show sharedVideosOn;
import 'package:flutter_education_app/features/records/course_merge_api.dart';
import 'package:flutter_education_app/features/records/material_studio_api.dart';
import 'package:flutter_education_app/features/records/merge_share_link.dart';
import 'package:flutter_education_app/features/records/records_api.dart' show RecordItem;
import 'package:flutter_education_app/features/records/studio_download_io.dart'
    if (dart.library.js_interop) 'package:flutter_education_app/features/records/studio_download_web.dart' as saver;
import 'package:flutter_education_app/features/sessions/material/material_guest_links_api.dart' show MaterialGuestLink, MaterialGuestLinks;

/// The kill switch of the Studio's five export options.
const kStudioExportOptionsKey = 'materials.export_options';

/// The Export panel shows the destinations (off: the old pills after the render).
bool get studioExportOptionsOn => !AppConfig.disableList.contains(kStudioExportOptionsKey);

enum StudioDest { module, replace, drive, link, device }

enum StudioDestPhase { idle, working, done, failed }

/// One draft's destination state: [note] is the working line, the done line or the failure's reason; [progress] 0–1
/// while a file moves; [driveUrl] the drive copy; [link] the draft's live quick link; [dest] the one that ran.
class StudioDestState {
  const StudioDestState({this.phase = StudioDestPhase.idle, this.note, this.progress, this.driveUrl, this.link, this.dest});
  final StudioDestPhase phase;
  final String? note;
  final double? progress;
  final String? driveUrl;
  final MaterialGuestLink? link;
  final StudioDest? dest;

  bool get idle => phase == StudioDestPhase.idle;
  bool get working => phase == StudioDestPhase.working;
  bool get done => phase == StudioDestPhase.done;
  bool get failed => phase == StudioDestPhase.failed;
}

class StudioExportDests extends ChangeNotifier {
  StudioExportDests({
    required CourseMergeApi api,
    required MaterialStudioApi drafts,
    MergeShareLinkApi? links,
    Future<List<CloudAccount>> Function()? drives,
    Future<String?> Function(String url, String fileName, {void Function(double)? onProgress})? saveFile,
    this.sessions = const [],
    this.sessionId,
    this.canReplace = false,
    VoidCallback? onPublished,
  })  : _api = api,
        _drafts = drafts,
        _links = links ?? RemoteMergeShareLinkApi(),
        _drivesCall = drives ?? (() => RemoteMeetingRecordingApi().cloud()),
        _saveFile = saveFile ?? saver.studioSaveUrl,
        _onPublished = onPublished,
        _session = sessions.any((s) => s.id == sessionId) ? sessionId : sessions.firstOrNull?.id;

  final CourseMergeApi _api;
  final MaterialStudioApi _drafts;
  final MergeShareLinkApi _links;
  final Future<List<CloudAccount>> Function() _drivesCall;
  final Future<String?> Function(String url, String fileName, {void Function(double)? onProgress}) _saveFile;
  final VoidCallback? _onPublished;

  /// The classes a new video can go into (empty: the draft's own class, no picker).
  final List<MergeSession> sessions;

  /// The class offered first (or the draft's own when [sessions] is empty).
  final int? sessionId;

  /// This Studio may put the draft in the original's place (a single material's Studio).
  final bool canReplace;

  StudioDest _picked = StudioDest.module;
  StudioDest get picked => _picked;
  set picked(StudioDest d) => pick(d);

  bool _twoFiles = false;

  /// The export makes two files: Replace is disabled while true.
  bool get twoFiles => _twoFiles;
  set twoFiles(bool v) {
    if (v == _twoFiles) return;
    _twoFiles = v;
    _notify();
  }

  int? _session;

  /// The class picked for [StudioDest.module].
  int? get session => _session;

  List<CloudAccount>? _usable;

  /// The connected drives (null until [load] has an answer; a failed read is an empty list).
  List<CloudAccount>? get drives => _usable;
  CloudProvider? _provider;

  /// The drive a save goes to when two are connected.
  CloudProvider? get provider => _provider;

  int? _linkExpiry = kMergeLinkDefaultDays;

  /// How long a new quick link works, in days (null: never).
  int? get linkExpiry => _linkExpiry;

  /// The server said the quick link is off (a list or a create answered so).
  bool _linkServerOff = false;

  /// The destination armed by [confirm] for the drafts this export renders.
  StudioDest? _armed;
  final _states = <int, StudioDestState>{};
  final _ran = <int>{};
  final _published = <int>{};
  final _watches = <int, JobWatch>{};
  Future<void>? _loading;
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _set(int did, StudioDestState s) {
    if (_disposed) return;
    _states[did] = s;
    notifyListeners();
  }

  /// The connected drives, once (later calls wait on the same read).
  Future<void> load() => _loading ??= _loadDrives();

  Future<void> _loadDrives() async {
    try {
      final all = await _drivesCall();
      _usable = [for (final a in all) if (a.usable) a];
    } catch (_) {
      _usable = const []; // an extra: without an answer the tile offers Connect
    }
    final u = _usable!;
    if (_provider == null || !u.any((a) => a.provider == _provider)) _provider = u.firstOrNull?.provider;
    _notify();
  }

  void pick(StudioDest d) {
    if (d == _picked || !offered(d)) return;
    _picked = d;
    _notify();
  }

  void setSession(int id) {
    if (id == _session) return;
    _session = id;
    _notify();
  }

  void setProvider(CloudProvider p) {
    if (p == _provider) return;
    _provider = p;
    _notify();
  }

  void setLinkExpiry(int? days) {
    if (days == _linkExpiry) return;
    _linkExpiry = days;
    _notify();
  }

  /// The tile shows. Link: both kill switches on and the server has not said off; device: this platform can save.
  bool offered(StudioDest d) => switch (d) {
        StudioDest.link => mergeShareLinkOn && !_linkServerOff,
        StudioDest.device => kIsWeb || defaultTargetPlatform != TargetPlatform.fuchsia,
        _ => true,
      };

  /// Why the tile cannot be picked (null: it can).
  String? disabledReason(StudioDest d) {
    if (d != StudioDest.replace) return null;
    if (!canReplace) return 'sx_replace_merge_off'.tr;
    if (_twoFiles) return 'sx_replace_two_off'.tr;
    return null;
  }

  /// Why Export cannot start with the picked destination (null: it can).
  String? get problem {
    final d = _picked;
    if (!offered(d)) return d == StudioDest.link ? 'vmerge_err_link_off'.tr : null;
    final why = disabledReason(d);
    if (why != null) return why;
    if (d == StudioDest.drive && _usable != null && _usable!.isEmpty) return 'sx_drive_none'.tr;
    return null;
  }

  /// Asked before the render (and before "Go" on a finished draft, [draftId]): Replace says what it means; a
  /// publish on a draft with a live quick link says the link stops. False: the person said no (or Export can't).
  Future<bool> confirm(BuildContext context, {int? draftId}) async {
    final d = _picked;
    if (problem != null) return false;
    if (d == StudioDest.replace) {
      final ok = await appConfirm(context,
          message: '${'sx_replace_confirm'.tr}\n\n${MaterialPublishMode.replace.hint}', danger: true, confirmLabel: 'sx_replace'.tr);
      if (!ok || !context.mounted) return false;
    }
    final link = draftId == null ? null : _states[draftId]?.link;
    if ((d == StudioDest.module || d == StudioDest.replace) && link != null) {
      final ok = await appConfirm(context, message: 'sx_link_stops'.tr);
      if (!ok || !context.mounted) return false;
    }
    if (draftId == null) _armed = d;
    return true;
  }

  /// A job refresh: every draft that finished and has not run yet gets the armed destination, once.
  void jobChanged(List<RecordItem> job, {required String title}) {
    for (final r in job) {
      if (!r.isDone || _ran.contains(r.id)) continue;
      _ran.add(r.id);
      unawaited(run(r.id, _armed ?? _picked, title: title));
    }
  }

  StudioDestState stateOf(int draftId) => _states[draftId] ?? const StudioDestState();

  /// Runs [d] on the finished draft [draftId]. Never throws: a failure is that draft's note.
  Future<void> run(int draftId, StudioDest d, {required String title}) async {
    if (_disposed || stateOf(draftId).working) return;
    _ran.add(draftId);
    final link = _states[draftId]?.link;
    try {
      switch (d) {
        case StudioDest.module:
          await _module(draftId, title);
        case StudioDest.replace:
          await _replace(draftId);
        case StudioDest.drive:
          await _drive(draftId, link);
        case StudioDest.link:
          await _link(draftId);
        case StudioDest.device:
          await _device(draftId, link);
      }
    } catch (_) {
      _set(draftId, StudioDestState(phase: StudioDestPhase.failed, note: 'vmerge_try_again'.tr, dest: d, link: link));
    }
  }

  Future<void> _module(int did, String title) async {
    const d = StudioDest.module;
    _set(did, StudioDestState(phase: StudioDestPhase.working, note: 'vmerge_course_working'.tr, dest: d, link: _states[did]?.link));
    try {
      var sid = sessions.isEmpty ? sessionId : _session;
      if (sid == null || sid <= 0) {
        final own = (await _api.draft(did))?.draft.sessionId ?? 0;
        sid = own > 0 ? own : null;
      }
      if (sid == null) {
        _set(did, StudioDestState(phase: StudioDestPhase.failed, note: 'sx_module_no_class'.tr, dest: d));
        return;
      }
      await _api.saveToCourse(did, title: title, sessionId: sid);
      _publishedNow(did);
      final where = sessions.where((s) => s.id == sid).firstOrNull?.name ?? '';
      _set(did, StudioDestState(
          phase: StudioDestPhase.done,
          note: where.isEmpty ? 'vmerge_course_done'.tr : vmergeText('vmerge_course_done_in', {'session': where}),
          dest: d));
    } catch (e) {
      _set(did, StudioDestState(phase: StudioDestPhase.failed, note: courseMergeErrorText(e), dest: d, link: _states[did]?.link));
    }
  }

  Future<void> _replace(int did) async {
    const d = StudioDest.replace;
    final why = disabledReason(d);
    if (why != null) {
      _set(did, StudioDestState(phase: StudioDestPhase.failed, note: why, dest: d, link: _states[did]?.link));
      return;
    }
    _set(did, StudioDestState(phase: StudioDestPhase.working, note: 'sx_replace_working'.tr, dest: d, link: _states[did]?.link));
    try {
      await _drafts.publish(did, MaterialPublishMode.replace);
      _publishedNow(did);
      _set(did, StudioDestState(phase: StudioDestPhase.done, note: 'sx_replace_done'.tr, dest: d));
    } catch (e) {
      _set(did, StudioDestState(phase: StudioDestPhase.failed, note: materialStudioErrorText(e), dest: d, link: _states[did]?.link));
    }
  }

  /// The draft is in the class now: its quick links stopped (the server revoked them).
  void _publishedNow(int did) {
    _published.add(did);
    _onPublished?.call();
  }

  Future<void> _drive(int did, MaterialGuestLink? link) async {
    const d = StudioDest.drive;
    _set(did, StudioDestState(phase: StudioDestPhase.working, note: 'vmerge_drive_working'.tr, dest: d, link: link));
    if (_usable == null) await load();
    final u = _usable ?? const <CloudAccount>[];
    final to = u.where((a) => a.provider == _provider).firstOrNull ?? (u.length == 1 ? u.first : null);
    if (to == null) {
      _set(did, StudioDestState(phase: StudioDestPhase.failed, note: 'vmerge_err_drive_not_linked'.tr, dest: d, link: link));
      return;
    }
    try {
      await _api.saveToDrive(did, provider: to.provider);
      final dr = await _awaitDrive(did);
      if (dr != null && dr.done) {
        _set(did, StudioDestState(phase: StudioDestPhase.done, note: 'vmerge_drive_done'.tr, driveUrl: dr.url, dest: d, link: link));
        return;
      }
      final why = switch (dr?.code) {
        'cloud_not_connected' => 'vmerge_err_drive_not_linked'.tr,
        _ => dr?.error ?? 'vmerge_drive_failed'.tr,
      };
      _set(did, StudioDestState(phase: StudioDestPhase.failed, note: why, dest: d, link: link));
    } catch (e) {
      _set(did, StudioDestState(phase: StudioDestPhase.failed, note: courseMergeErrorText(e), dest: d, link: link));
    }
  }

  /// Follows the drive copy on job_updated{kind: material_drive} (a slow read only as the fallback).
  Future<MergeDrive?> _awaitDrive(int did) async {
    final w = _watches[did] ??= JobWatch(kind: 'material_drive', id: '$did');
    try {
      while (!_disposed && !w.disposed) {
        final dr = (await _api.draft(did))?.drive;
        if (dr == null || !dr.uploading) return dr;
        await w.next(const Duration(seconds: 5), fallbackEvery: const Duration(seconds: 30));
      }
      return null;
    } finally {
      _watches.remove(did)?.dispose();
    }
  }

  Future<void> _link(int did) async {
    const d = StudioDest.link;
    if (_published.contains(did)) {
      _set(did, StudioDestState(phase: StudioDestPhase.failed, note: 'vmerge_err_link_published'.tr, dest: d));
      return;
    }
    _set(did, StudioDestState(phase: StudioDestPhase.working, note: 'vmerge_link_working'.tr, dest: d));
    try {
      final r = await _links.create(did, expiresDays: _linkExpiry, shareOnly: sharedVideosOn);
      _tookServer(r);
      final made = r.created ?? liveMergeLinks(r).firstOrNull;
      if (made == null) {
        _set(did, StudioDestState(phase: StudioDestPhase.failed, note: 'vmerge_err_draft_not_ready'.tr, dest: d));
        return;
      }
      unawaited(Clipboard.setData(ClipboardData(text: made.link)).catchError((_) {})); // a bonus: Copy stays
      _set(did, StudioDestState(phase: StudioDestPhase.done, note: (sharedVideosOn ? 'sv_link_done' : 'vmerge_link_done').tr, link: made, dest: d));
    } catch (e) {
      _set(did, StudioDestState(phase: StudioDestPhase.failed, note: mergeLinkErrorText(e), dest: d));
    }
  }

  void _tookServer(MaterialGuestLinks r) {
    if (!r.enabled) _linkServerOff = true;
  }

  Future<void> _device(int did, MaterialGuestLink? link) async {
    const d = StudioDest.device;
    _set(did, StudioDestState(phase: StudioDestPhase.working, note: 'vmerge_device_working'.tr, dest: d, link: link));
    try {
      final dl = await _drafts.downloadDraft(did);
      await _saveFile(dl.url, dl.fileName,
          onProgress: (p) => _set(did, StudioDestState(phase: StudioDestPhase.working, note: 'vmerge_device_working'.tr, progress: p, dest: d, link: link)));
      _set(did, StudioDestState(phase: StudioDestPhase.done, note: kIsWeb ? 'vmerge_device_started'.tr : 'vmerge_device_done'.tr, dest: d, link: link));
    } catch (_) {
      _set(did, StudioDestState(phase: StudioDestPhase.failed, note: 'vmerge_device_failed'.tr, dest: d, link: link));
    }
  }

  Future<void> copyLink(int draftId) async {
    final l = _states[draftId]?.link;
    if (l == null) return;
    try {
      await Clipboard.setData(ClipboardData(text: l.link));
      showAppNotice('vmerge_link_copied'.tr);
    } catch (_) {
      // the address stays selectable on the card
    }
  }

  /// Stops the draft's quick link at once (asked first).
  Future<void> revokeLink(BuildContext context, int draftId) async {
    final s = stateOf(draftId);
    final l = s.link;
    if (l == null || s.working) return;
    if (!await appConfirm(context, message: 'vmerge_link_revoke_confirm'.tr, danger: true, confirmLabel: 'vmerge_link_revoke'.tr)) return;
    try {
      final r = await _links.revoke(draftId, l.id);
      _tookServer(r);
      final live = liveMergeLinks(r).firstOrNull;
      _set(draftId, StudioDestState(
          phase: live == null ? StudioDestPhase.idle : s.phase, note: 'vmerge_link_revoked'.tr, link: live, dest: s.dest, driveUrl: s.driveUrl));
      showAppNotice('vmerge_link_revoked'.tr);
    } catch (e) {
      showAppNotice(mergeLinkErrorText(e), error: true);
    }
  }

  /// Connected drives in Settings, then the list again (a drive linked there is offered at once).
  Future<void> linkDrive(BuildContext context) async {
    await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/settings/cloud_drives'),
      builder: (_) => const CloudDrivesPage(),
    ));
    if (_disposed) return;
    await (_loading = _loadDrives());
  }

  @override
  void dispose() {
    _disposed = true;
    for (final w in _watches.values) {
      w.dispose();
    }
    _watches.clear();
    super.dispose();
  }
}
