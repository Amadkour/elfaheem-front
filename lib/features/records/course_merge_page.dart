// lib/features/records/course_merge_page.dart — "Merge videos" on the teacher's course page. Pure parts:
// course_merge_api.dart; plain-values widgets: course_merge_parts.dart; the editor is the Studio itself
// (records_studio.dart) on a MergeStudioSource.
//
//   openCourseMerge(context, courseId:, sessionId:)  the Classes card's "Merge videos" and a class's ⋮ "Merge this
//                                         class's videos" (that class's videos picked already, in their order; the
//                                         teacher can still drop or add one). Kill switch materials.merge. True when
//                                         a merged video was saved in the course, so the page reloads its classes.
//   CourseMergePickPage                   the "select videos" mode: two or more of the course's videos, in order.
//   CourseMergeStudioPage                 the server joins them (a job followed on job_updated{kind: material_edit},
//                                         never a timer alone), then the Studio opens on the merged file with one
//                                         clip per video. Leaving while it is made loses nothing: the merge goes on
//                                         and waits in the class's Studio drafts.
//   showMergeSaveSheet                    an exported video's destinations — in the course (a name, a class) · this
//                                         device · my Drive (only when linked; else a quiet link to Connected drives)
//                                         · a quick share link on the draft itself (merge_share_link.dart: never
//                                         publishes; kill switches materials.merge_link + materials.guest_link).
//                                         Each runs on its own: a failed one never undoes the others, and the draft
//                                         keeps the file until the teacher discards it (or while a link lives).
library;

import 'dart:async' show unawaited;

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/live/event_wait.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_share_sheet.dart' show showAppShareSheet;
import 'package:flutter_education_app/features/live/meeting_recording.dart' show CloudAccount;
import 'package:flutter_education_app/features/live/meeting_recording_sheets.dart' show CloudDrivesPage, openExternalUrl;
import 'package:flutter_education_app/features/records/course_merge_api.dart';
import 'package:flutter_education_app/features/records/course_merge_parts.dart';
import 'package:flutter_education_app/features/records/merge_share_link.dart';
import 'package:flutter_education_app/features/records/material_studio_api.dart';
import 'package:flutter_education_app/features/records/material_studio_page.dart' show materialStudioRevision, playMaterialDraft;
import 'package:flutter_education_app/features/records/records_api.dart';
import 'package:flutter_education_app/features/records/records_studio.dart';
import 'package:flutter_education_app/features/records/studio_export_dest.dart';
import 'package:flutter_education_app/features/records/studio_download_io.dart' if (dart.library.js_interop) 'package:flutter_education_app/features/records/studio_download_web.dart' as saver;
import 'package:flutter_education_app/features/sessions/material/material_guest_links_api.dart' show MaterialGuestLink, MaterialGuestLinks;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

/// This platform can put a file where the person finds it (the browser's download, the Downloads folder, the share
/// sheet): "This device" is offered only then.
bool get mergeDeviceSaveAvailable => kIsWeb || defaultTargetPlatform != TargetPlatform.fuchsia;

/// Opens the pick over the whole app (an editor needs the room the shell's bars take). [sessionId]: that class's
/// videos are picked already, in the class's order.
Future<bool> openCourseMerge(BuildContext context, {required int courseId, int? sessionId, CourseMergeApi? api, MaterialStudioApi? drafts}) async {
  if (!courseMergeOn) return false;
  final changed = await Navigator.of(context, rootNavigator: true).push<bool>(MaterialPageRoute<bool>(
    settings: const RouteSettings(name: '/courses/merge'),
    builder: (_) => CourseMergePickPage(courseId: courseId, sessionId: sessionId, api: api, drafts: drafts),
  ));
  materialStudioRevision.value++; // the classes' draft strips read again
  return changed == true;
}

// ─────────────────────────────────────────────────────────────────────────────
// Select videos
// ─────────────────────────────────────────────────────────────────────────────

class CourseMergePickPage extends StatefulWidget {
  const CourseMergePickPage({super.key, required this.courseId, this.sessionId, this.api, this.drafts});
  final int courseId;

  /// "Merge this class's videos": the class whose videos are picked on the first load.
  final int? sessionId;
  final CourseMergeApi? api;
  final MaterialStudioApi? drafts;

  @override
  State<CourseMergePickPage> createState() => _CourseMergePickPageState();
}

class _CourseMergePickPageState extends State<CourseMergePickPage> {
  late final CourseMergeApi _api = widget.api ?? RemoteCourseMergeApi();
  CourseMergeVideos? _data;
  String? _error;
  MergePick _pick = const MergePick();
  bool _opening = false;
  bool _changed = false;

  /// The class's videos were picked once (a reload never picks them again after the teacher changed the pick).
  bool _prepicked = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final v = await _api.videos(widget.courseId);
      if (!mounted) return;
      setState(() {
        _data = v;
        _pick = _pick.keep(v.items);
        final sid = widget.sessionId;
        if (sid != null && _pick.count == 0 && !_prepicked) _pick = MergePick.ofSession(v.items, sid, max: v.max);
        _prepicked = true;
        if (!v.enabled) _error = 'vmerge_err_off'.tr;
      });
    } catch (e) {
      if (mounted) setState(() => _error = courseMergeErrorText(e));
    }
  }

  void _toggle(MergeVideo v) {
    final d = _data!;
    final next = _pick.toggle(v.id, max: d.max);
    if (identical(next, _pick)) {
      showAppNotice(vmergeText('vmerge_pick_max', {'n': d.max}));
      return;
    }
    setState(() => _pick = next);
  }

  Future<void> _merge() async {
    final d = _data;
    if (d == null || _opening || !_pick.ready(d.min)) return;
    setState(() => _opening = true);
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute<bool>(
      settings: const RouteSettings(name: '/courses/merge/studio'),
      builder: (_) => CourseMergeStudioPage(courseId: widget.courseId, ids: _pick.ids, sessions: d.sessions, api: _api, drafts: widget.drafts),
    ));
    if (!mounted) return;
    if (changed == true) {
      _changed = true;
      Navigator.of(context).pop(true); // saved in the course: back on the course page, which reloads
      return;
    }
    setState(() => _opening = false);
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: BasePage(
        appBar: ScreenAppBar(title: 'vmerge_title'.tr),
        child: _error != null
            ? AppEmpty(icon: Icons.movie_edit, title: 'vmerge_load_failed'.tr, message: _error, actionLabel: 'vmerge_try_again'.tr, onAction: _load)
            : d == null
                ? const AppListSkeleton(items: 5)
                : MergePickLayout(videos: d.items, pick: _pick, min: d.min, max: d.max, busy: _opening, onToggle: _toggle, onMerge: _merge),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Joining, then the Studio
// ─────────────────────────────────────────────────────────────────────────────

class CourseMergeStudioPage extends StatefulWidget {
  const CourseMergeStudioPage({super.key, required this.courseId, required this.ids, this.sessions = const [], this.api, this.drafts});
  final int courseId;

  /// The picked videos, in the merge's order.
  final List<int> ids;
  final List<MergeSession> sessions;
  final CourseMergeApi? api;
  final MaterialStudioApi? drafts;

  @override
  State<CourseMergeStudioPage> createState() => _CourseMergeStudioPageState();
}

class _CourseMergeStudioPageState extends State<CourseMergeStudioPage> {
  late final CourseMergeApi _api = widget.api ?? RemoteCourseMergeApi();
  late final MaterialStudioApi _drafts = widget.drafts ?? RemoteMaterialStudioApi();
  MergeDraft? _base;
  MergeStudioSource? _src;
  String? _error;
  bool _changed = false;
  EventOrPoll? _watch;
  StudioExportDests? _destsBox;

  /// The Export panel's five destinations (D-2321); null with `materials.export_options` off (the pills stay).
  StudioExportDests? get _dests => !studioExportOptionsOn
      ? null
      : _destsBox ??= StudioExportDests(
          api: _api,
          drafts: _drafts,
          sessions: widget.sessions,
          sessionId: _base?.draft.sessionId,
          canReplace: false,
          onPublished: () => _changed = true,
        );

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _watch?.dispose();
    _destsBox?.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() => _error = null);
    try {
      final d = await _api.start(widget.courseId, widget.ids);
      if (!mounted) return;
      if (d == null) {
        setState(() => _error = 'vmerge_prep_failed_text'.tr);
        return;
      }
      _took(d);
    } catch (e) {
      if (mounted) setState(() => _error = courseMergeErrorText(e));
    }
  }

  /// The job's latest state: keep following, open the Studio, or say why it failed.
  void _took(MergeDraft d) {
    setState(() {
      _base = d;
      if (d.item.isFailed) {
        _error = d.item.cancelled ? 'vmerge_prep_stopped'.tr : (d.item.error ?? 'vmerge_prep_failed_text'.tr);
      } else if (d.item.isDone) {
        _src ??= MergeStudioSource(baseDraftId: d.id, api: _api, drafts: _drafts);
      }
    });
    if (d.item.inProgress) {
      _watch ??= EventOrPoll(kind: 'material_edit', id: '${d.id}', every: const Duration(seconds: 4), fallbackEvery: const Duration(seconds: 30), poll: _refresh);
      if (!_watch!.running) _watch!.start();
    } else {
      _watch?.stop();
    }
  }

  Future<void> _refresh() async {
    final id = _base?.id;
    if (id == null) return;
    try {
      final d = await _api.draft(id);
      if (mounted && d != null) _took(d);
    } catch (_) {
      // a dropped request: the next event or the slow poll reads it again
    }
  }

  Future<void> _retry() async {
    final b = _base;
    if (b == null) return _start(); // the start itself failed
    setState(() => _error = null);
    try {
      await _drafts.retry(b.id);
      await _refresh();
    } catch (e) {
      if (mounted) setState(() => _error = courseMergeErrorText(e));
    }
  }

  Future<void> _stop() async {
    final b = _base;
    if (b == null || !await appConfirm(context, message: 'vmerge_stop_confirm'.tr, danger: true, confirmLabel: 'vmerge_stop'.tr)) return;
    try {
      await _drafts.cancel(b.id);
      await _refresh();
    } catch (e) {
      showAppNotice(courseMergeErrorText(e), error: true);
    }
  }

  Widget? _jobActions(BuildContext context, RecordItem r) {
    final d = _src?.latest[r.id];
    if (d == null || !r.isDone) return null;
    return AppPill(
      key: ValueKey('vmerge.job.save.${d.id}'),
      icon: Icons.save_alt_rounded,
      label: 'vmerge_save_to'.tr,
      onTap: () => showMergeSaveSheet(
        context,
        draftId: d.id,
        title: d.item.title,
        sessions: widget.sessions,
        sessionId: d.sessionId,
        api: _api,
        drafts: _drafts,
        onSavedInCourse: () => _changed = true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final b = _base, src = _src;
    if (b != null && src != null) {
      return RecordStudioPage(
        item: b.item,
        source: src,
        cuts: b.cuts,
        storeKind: 'material_merge',
        jobActions: _jobActions,
        dests: _dests,
        popResult: () => _changed, // the Studio's own PopScope pops with it: ONE pop per Back
        libraryLabel: 'vmerge_back_to_course'.tr,
        onPlay: (ctx, r) {
          final d = src.latest[r.id];
          if (d != null) playMaterialDraft(ctx, d, _drafts);
        },
      );
    }
    final running = b != null && b.item.inProgress;
    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (running) showAppNotice('vmerge_prep_left'.tr); // the server goes on: nothing is lost
        Navigator.of(context).pop(false);
      },
      child: BasePage(
        appBar: ScreenAppBar(title: 'vmerge_title'.tr),
        child: MergePreparingView(
          item: b?.item,
          error: _error,
          count: widget.ids.length,
          onRetry: _retry,
          onStop: running ? _stop : null,
          onBack: () => Navigator.of(context).pop(false),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Where the exported video goes
// ─────────────────────────────────────────────────────────────────────────────

/// The destinations of the finished draft [draftId]. [onSavedInCourse] is told the moment the course has it (the
/// sheet may be closed while a drive copy still runs on the server).
Future<void> showMergeSaveSheet(
  BuildContext context, {
  required int draftId,
  required String title,
  required List<MergeSession> sessions,
  int? sessionId,
  CourseMergeApi? api,
  MaterialStudioApi? drafts,
  MergeShareLinkApi? links,
  VoidCallback? onSavedInCourse,
}) =>
    showAppSheet<void>(
      context,
      (_) => MergeSaveSheet(
          draftId: draftId, title: title, sessions: sessions, sessionId: sessionId, api: api, drafts: drafts, links: links, onSavedInCourse: onSavedInCourse),
    );

class MergeSaveSheet extends StatefulWidget {
  const MergeSaveSheet({
    super.key,
    required this.draftId,
    required this.title,
    required this.sessions,
    this.sessionId,
    this.api,
    this.drafts,
    this.links,
    this.onSavedInCourse,
    this.saveFile,
    this.showDevice,
    this.showLink,
  });

  final int draftId;
  final String title;
  final List<MergeSession> sessions;

  /// The class offered first (the first merged video's).
  final int? sessionId;
  final CourseMergeApi? api;
  final MaterialStudioApi? drafts;

  /// The quick share link's calls (null: the server's).
  final MergeShareLinkApi? links;
  final VoidCallback? onSavedInCourse;

  /// Puts the file on the device (tests replace it; null: the platform's saver).
  final Future<String?> Function(String url, String fileName, {void Function(double)? onProgress})? saveFile;

  /// Null: [mergeDeviceSaveAvailable].
  final bool? showDevice;

  /// Null: [mergeShareLinkOn] (the server's answer can still hide it).
  final bool? showLink;

  @override
  State<MergeSaveSheet> createState() => _MergeSaveSheetState();
}

class _MergeSaveSheetState extends State<MergeSaveSheet> {
  late final CourseMergeApi _api = widget.api ?? RemoteCourseMergeApi();
  late final MaterialStudioApi _drafts = widget.drafts ?? RemoteMaterialStudioApi();
  late final MergeShareLinkApi _links = widget.links ?? RemoteMergeShareLinkApi();
  late final bool _linkOffered = widget.showLink ?? mergeShareLinkOn;
  late final _name = TextEditingController(text: widget.title);
  late int? _session = widget.sessions.any((s) => s.id == widget.sessionId) ? widget.sessionId : widget.sessions.firstOrNull?.id;
  final _selected = <MergeDest>{MergeDest.course};
  final _states = <MergeDest, MergeDestState>{};
  CloudAccount? _drive;
  String? _driveUrl;
  bool _busy = false;
  JobWatch? _driveWatch;

  /// The quick share link: the server has it on, how long a new one works, the draft's live link.
  bool _linkOn = false;
  int? _linkExpiry = kMergeLinkDefaultDays;
  MaterialGuestLink? _link;

  @override
  void initState() {
    super.initState();
    if (widget.sessions.isEmpty) _selected.clear();
    _loadDrive();
    _loadDraft();
    if (_linkOffered) _loadLinks();
  }

  @override
  void dispose() {
    _driveWatch?.dispose();
    _name.dispose();
    super.dispose();
  }

  void _set(MergeDest d, MergeDestState s) {
    if (mounted) setState(() => _states[d] = s);
  }

  Future<void> _loadDrive() async {
    try {
      final a = await _api.drive();
      if (!mounted) return;
      setState(() {
        _drive = a;
        if (a == null || !a.usable) _selected.remove(MergeDest.drive);
      });
    } catch (_) {
      // the drive is an extra: without an answer neither the destination nor the hint shows
    }
  }

  /// What this draft already has (the sheet was opened again): it is in the course, a drive copy is done or running.
  Future<void> _loadDraft() async {
    try {
      final d = await _api.draft(widget.draftId);
      if (!mounted || d == null) return;
      if (d.draft.state == 'published') {
        _selected.remove(MergeDest.course);
        _set(MergeDest.course, MergeDestState(phase: MergeDestPhase.done, note: 'vmerge_course_done'.tr));
      }
      final dr = d.drive;
      if (dr != null && dr.done) _driveDone(dr);
      if (dr != null && dr.uploading && !_busy) {
        setState(() => _busy = true);
        _set(MergeDest.drive, MergeDestState(phase: MergeDestPhase.working, note: 'vmerge_drive_working'.tr));
        _driveResult(await _awaitDrive());
        if (mounted) setState(() => _busy = false);
      }
    } catch (_) {
      // the sheet still works from a clean state
    }
  }

  /// The draft's links (the sheet was opened again: an existing link shows at once).
  Future<void> _loadLinks() async {
    try {
      final r = await _links.list(widget.draftId);
      if (!mounted) return;
      setState(() => _linkOn = r.enabled);
      _tookLinks(r, made: false);
    } catch (_) {
      // an extra like the drive: without an answer the destination stays hidden
    }
  }

  /// [r]'s newest live link becomes the one shown; none: the destination can make one again.
  void _tookLinks(MaterialGuestLinks r, {required bool made}) {
    final live = liveMergeLinks(r);
    final l = made ? (r.created ?? live.firstOrNull) : live.firstOrNull;
    if (!mounted) return;
    setState(() {
      _link = l;
      if (l != null) {
        _selected.remove(MergeDest.link);
        _states[MergeDest.link] = MergeDestState(phase: MergeDestPhase.done, note: made ? 'vmerge_link_done'.tr : 'vmerge_link_live'.tr);
      } else {
        _states.remove(MergeDest.link);
      }
    });
  }

  Future<void> _saveLink() async {
    _set(MergeDest.link, MergeDestState(phase: MergeDestPhase.working, note: 'vmerge_link_working'.tr));
    try {
      final r = await _links.create(widget.draftId, expiresDays: _linkExpiry);
      _tookLinks(r, made: true);
      final made = r.created ?? liveMergeLinks(r).firstOrNull;
      if (made != null) unawaited(Clipboard.setData(ClipboardData(text: made.link)).catchError((_) {})); // a bonus: Copy stays
    } catch (e) {
      _set(MergeDest.link, MergeDestState(phase: MergeDestPhase.failed, note: mergeLinkErrorText(e)));
    }
  }

  Future<void> _copyLink() async {
    final l = _link;
    if (l == null) return;
    await Clipboard.setData(ClipboardData(text: l.link));
    showAppNotice('vmerge_link_copied'.tr);
  }

  void _shareLink() {
    final l = _link;
    if (l == null) return;
    showAppShareSheet(context, url: l.link, title: _name.text.trim().isEmpty ? widget.title : _name.text.trim(),
        kind: 'vmerge_link_share_kind'.tr, icon: Icons.smart_display_rounded, hint: 'vmerge_link_honest'.tr);
  }

  Future<void> _revokeLink() async {
    final l = _link;
    if (l == null || _busy) return;
    if (!await appConfirm(context, message: 'vmerge_link_revoke_confirm'.tr, danger: true, confirmLabel: 'vmerge_link_revoke'.tr)) return;
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      _tookLinks(await _links.revoke(widget.draftId, l.id), made: false);
      showAppNotice('vmerge_link_revoked'.tr);
    } catch (e) {
      showAppNotice(mergeLinkErrorText(e), error: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  void _toggle(MergeDest d) => setState(() {
        if (!_selected.remove(d)) _selected.add(d);
        if (_states[d]?.failed ?? false) _states.remove(d);
      });

  Future<void> _linkDrive() async {
    await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/settings/cloud_drives'),
      builder: (_) => const CloudDrivesPage(),
    ));
    if (!mounted) return;
    await _loadDrive();
    if (mounted && (_drive?.usable ?? false)) setState(() => _selected.add(MergeDest.drive));
  }

  Future<void> _saveCourse() async {
    _set(MergeDest.course, MergeDestState(phase: MergeDestPhase.working, note: 'vmerge_course_working'.tr));
    try {
      await _api.saveToCourse(widget.draftId, title: _name.text, sessionId: _session!);
      widget.onSavedInCourse?.call();
      final where = widget.sessions.where((s) => s.id == _session).firstOrNull?.name ?? '';
      _set(MergeDest.course, MergeDestState(phase: MergeDestPhase.done, note: where.isEmpty ? 'vmerge_course_done'.tr : vmergeText('vmerge_course_done_in', {'session': where})));
    } catch (e) {
      _set(MergeDest.course, MergeDestState(phase: MergeDestPhase.failed, note: courseMergeErrorText(e)));
    }
  }

  Future<void> _saveDevice() async {
    _set(MergeDest.device, MergeDestState(phase: MergeDestPhase.working, note: 'vmerge_device_working'.tr));
    try {
      final dl = await _drafts.downloadDraft(widget.draftId);
      final save = widget.saveFile ?? saver.studioSaveUrl;
      await save(dl.url, dl.fileName, onProgress: (p) => _set(MergeDest.device, MergeDestState(phase: MergeDestPhase.working, note: 'vmerge_device_working'.tr, progress: p)));
      _set(MergeDest.device, MergeDestState(phase: MergeDestPhase.done, note: kIsWeb ? 'vmerge_device_started'.tr : 'vmerge_device_done'.tr));
    } catch (_) {
      _set(MergeDest.device, MergeDestState(phase: MergeDestPhase.failed, note: 'vmerge_device_failed'.tr));
    }
  }

  /// Follows the drive copy on job_updated{kind: material_drive} (a slow read only as the fallback).
  Future<MergeDrive?> _awaitDrive() async {
    final w = _driveWatch ??= JobWatch(kind: 'material_drive', id: '${widget.draftId}');
    while (mounted && !w.disposed) {
      final d = await _api.draft(widget.draftId);
      final dr = d?.drive;
      if (dr == null || !dr.uploading) return dr;
      await w.next(const Duration(seconds: 5), fallbackEvery: const Duration(seconds: 30));
    }
    return null;
  }

  void _driveDone(MergeDrive dr) {
    _driveUrl = dr.url;
    _selected.remove(MergeDest.drive);
    _set(MergeDest.drive, MergeDestState(phase: MergeDestPhase.done, note: 'vmerge_drive_done'.tr));
  }

  void _driveResult(MergeDrive? dr) {
    if (dr != null && dr.done) return _driveDone(dr);
    final why = switch (dr?.code) {
      'cloud_not_connected' => 'vmerge_err_drive_not_linked'.tr,
      _ => dr?.error ?? 'vmerge_drive_failed'.tr,
    };
    _set(MergeDest.drive, MergeDestState(phase: MergeDestPhase.failed, note: why));
  }

  Future<void> _saveDrive() async {
    _set(MergeDest.drive, MergeDestState(phase: MergeDestPhase.working, note: 'vmerge_drive_working'.tr));
    try {
      await _api.saveToDrive(widget.draftId);
      final dr = await _awaitDrive();
      if (mounted) _driveResult(dr);
    } catch (e) {
      _set(MergeDest.drive, MergeDestState(phase: MergeDestPhase.failed, note: courseMergeErrorText(e)));
    }
  }

  /// Every selected destination that is not saved yet, one after the other; each keeps its own result.
  Future<void> _save() async {
    if (_busy) return;
    bool due(MergeDest d) => _selected.contains(d) && !(_states[d]?.done ?? false);
    setState(() => _busy = true);
    if (due(MergeDest.course)) await _saveCourse();
    if (mounted && due(MergeDest.device)) await _saveDevice();
    if (mounted && due(MergeDest.drive)) await _saveDrive();
    if (mounted && due(MergeDest.link)) await _saveLink();
    if (!mounted) return;
    setState(() => _busy = false);
    final failed = _selected.any((d) => _states[d]?.failed ?? false);
    if (!failed) showAppNotice('vmerge_saved'.tr);
  }

  @override
  Widget build(BuildContext context) {
    final a = _drive;
    return AppSheetContent(
      title: 'vmerge_save_title'.tr,
      icon: Icons.save_alt_rounded,
      children: [
        MergeSaveLayout(
          name: _name,
          sessions: widget.sessions,
          sessionId: _session,
          selected: _selected,
          states: _states,
          showDevice: widget.showDevice ?? mergeDeviceSaveAvailable,
          driveLinked: a != null && a.usable,
          driveCanLink: a != null && a.configured && !a.connected,
          driveEmail: a?.email,
          busy: _busy,
          onToggle: _toggle,
          onSession: (v) => setState(() => _session = v),
          onNameChanged: (_) => setState(() {}),
          onLinkDrive: _linkDrive,
          onOpenDrive: _driveUrl == null ? null : () => openExternalUrl(_driveUrl!),
          onSave: _save,
          onDone: () => Navigator.of(context).pop(),
          showLink: _linkOffered && _linkOn,
          linkExpiry: _linkExpiry,
          link: _link,
          onLinkExpiry: (d) => setState(() => _linkExpiry = d),
          onCopyLink: _copyLink,
          onShareLink: kIsWeb ? null : _shareLink,
          onRevokeLink: _revokeLink,
        ),
      ],
    );
  }
}
