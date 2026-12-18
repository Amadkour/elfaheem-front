// lib/features/courses/projects/workspace/prj_workspace_page.dart — «مساحة العمل» of a course project (D-2763 –
// D-2766): the team's files, the code editor (Python / C++) or the document editor (report.md), uploads, the run
// panel, versions and the submit button, on one full-width page.
//
//   Navigator.push(…, PrjWorkspacePage(courseId: cid, projectId: pid))      (F6 wires the route / deep link)
//
// Layout (AppWidth.full): from 1100 px the files (240) · the editor · the run panel (380, the divider drags it);
// 600 – 1100 the files open in a drawer and the output docks under the editor; under 600 one of «الملفات · المحرر ·
// المخرجات» at a time, the code keys over the keyboard and a Run button floating.
//
// Saving: every file has its own PrjAutosaver (2 s after typing, at once when leaving it), the text is kept on the
// device until the server has it (PrjDraftStore: offline, a crash), and a teammate's save meanwhile opens the
// conflict sheet (409 `file_changed`) — there is no co-editing (D-2766). Running sends the unsaved buffers with
// the run, so «تشغيل» never waits for a save. A teammate's save of a file open here and unchanged reloads it
// (`project_workspace_changed`, to the other members only).
library;

import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/display/app_fonts.dart';
import 'package:flutter_education_app/core/share/external_link.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/utils/live_events.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:re_editor/re_editor.dart';

import '../prj_api.dart';
import '../prj_models.dart';
import '../prj_texts.dart';
import 'prj_code_editor.dart';
import 'prj_doc_editor.dart';
import 'prj_draft_store.dart';
import 'prj_file_tree.dart';
import 'prj_key_bar.dart';
import 'prj_run_panel.dart';
import 'prj_runner.dart';
import 'prj_versions_sheet.dart';

/// The live event a teammate's save sends (../back features/courses/projects/events.py EVENT_WORKSPACE).
const kPrjWorkspaceEvent = LiveEvents.projectWorkspaceChanged;

/// The widths the layout switches at, and the panes' sizes.
abstract final class PrjWorkspaceLayout {
  static const double wideFrom = 1100;
  static const double phoneBelow = 600;
  static const double tree = 240;
  static const double run = 380;
  static const double runMin = 300;
  static const double runMax = 560;

  /// The docked output under the editor (600 – 1100).
  static const double dockHeight = 280;

  /// A direct upload above this goes through the presigned URL.
  static const int multipartMax = 25 * 1024 * 1024;
}

/// The page's one save line from every open file's state.
(String, AppTone) prjSaveLabel(PrjSaveState s, {DateTime? savedAt, DateTime? now}) => switch (s) {
      PrjSaveState.saving => (t('يُحفظ…', 'Saving…'), AppTone.info),
      PrjSaveState.dirty => (t('تغييرات للحين ما انحفظت', 'Unsaved changes'), AppTone.neutral),
      PrjSaveState.offline => (t('غير متصل — محفوظ على الجهاز', 'Offline — kept on this device'), AppTone.warning),
      PrjSaveState.conflict => (t('تعارض مع زميل — اختر نسخة', 'Conflict with a teammate — choose a copy'), AppTone.danger),
      PrjSaveState.error => (t('تعذّر الحفظ', 'Could not save'), AppTone.danger),
      PrjSaveState.saved => savedAt == null || (now ?? DateTime.now()).difference(savedAt).inSeconds < 60
          ? (t('حُفظ قبل لحظات', 'Saved just now'), AppTone.success)
          : (t('حُفظ ${AppTime.time(savedAt.toUtc())}', 'Saved ${AppTime.time(savedAt.toUtc())}'), AppTone.success),
    };

/// The worst state among [states] (what the header says).
PrjSaveState prjWorstState(Iterable<PrjSaveState> states) {
  const order = [PrjSaveState.conflict, PrjSaveState.error, PrjSaveState.offline, PrjSaveState.saving, PrjSaveState.dirty];
  for (final s in order) {
    if (states.contains(s)) return s;
  }
  return PrjSaveState.saved;
}

/// The header of the workspace from plain values (the layout test pumps it).
class PrjWorkspaceHeader extends StatelessWidget {
  const PrjWorkspaceHeader({
    super.key,
    required this.title,
    this.dueAt,
    this.members = const [],
    this.saveState = PrjSaveState.saved,
    this.savedAt,
    this.onBack,
    this.onRun,
    this.running = false,
    this.onSubmit,
    this.submitPrimary = false,
    this.submitLabel,
    this.onVersions,
    this.onFiles,
    this.help,
    this.readOnlyNote,
  });

  final String title;
  final DateTime? dueAt;
  final List<PrjMember> members;
  final PrjSaveState saveState;
  final DateTime? savedAt;
  final VoidCallback? onBack;

  /// Null hides «تشغيل» (no code kind, nothing runnable open).
  final VoidCallback? onRun;
  final bool running;
  final VoidCallback? onSubmit;

  /// The last 24 h before the deadline: «سلّم» becomes the primary action.
  final bool submitPrimary;
  final String? submitLabel;
  final VoidCallback? onVersions;

  /// The files drawer (600 – 1100).
  final VoidCallback? onFiles;

  /// A help button (F6 passes `HelpInfoButton(pageId: kPrjHelpWorkspace)`).
  final Widget? help;

  /// «للقراءة فقط» with the reason (a closed project / course).
  final String? readOnlyNote;

  static const int _maxAvatars = 4;

  /// The team's faces join the header row from this width (the phone and a narrow tablet keep the room for actions).
  static const double _avatarsFrom = 900;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(builder: (context, box) {
      final phone = box.maxWidth < PrjWorkspaceLayout.phoneBelow;
      final (saveText, saveTone) = prjSaveLabel(saveState, savedAt: savedAt);
      final due = dueAt;
      final meta = [
        if (due != null) t('التسليم ${AppTime.dateTime(due)}', 'Due ${AppTime.dateTime(due)}'),
        ?readOnlyNote,
      ].join(' · ');
      final avatars = members.isEmpty
          ? null
          : Semantics(
              label: t('الفريق: ${members.map((m) => m.name).join('، ')}', 'Team: ${members.map((m) => m.name).join(', ')}'),
              excludeSemantics: true,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (final m in members.take(_maxAvatars))
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: AppSpace.hair),
                    child: AppAvatar(name: m.name, url: m.avatar, size: AppIconSize.xl - AppSpace.xxs),
                  ),
                if (members.length > _maxAvatars) Text('+${members.length - _maxAvatars}', style: AppType.meta(context)),
              ]),
            );
      final submitText = submitLabel ?? t('سلّم', 'Submit');
      final size = phone ? AppButtonSize.sm : AppButtonSize.md;
      final submit = onSubmit == null
          ? null
          : submitPrimary
              ? AppButton.primary(key: const ValueKey('prj.ws.submit'), label: submitText, icon: Icons.send_rounded, size: size, onPressed: onSubmit)
              : AppButton.secondary(key: const ValueKey('prj.ws.submit'), label: submitText, icon: Icons.send_rounded, size: size, onPressed: onSubmit);
      final run = onRun == null || phone
          ? null
          : (submitPrimary
              ? AppButton.secondary(key: const ValueKey('prj.ws.run'), label: t('تشغيل', 'Run'), icon: Icons.play_arrow_rounded, busy: running, onPressed: onRun)
              : AppButton.primary(key: const ValueKey('prj.ws.run'), label: t('تشغيل', 'Run'), icon: Icons.play_arrow_rounded, busy: running, onPressed: onRun));
      final tools = <Widget>[
        if (onFiles != null) AppIconButton(key: const ValueKey('prj.ws.files'), icon: Icons.folder_open_rounded, tooltip: t('الملفات', 'Files'), onPressed: onFiles),
        if (onVersions != null)
          AppIconButton(key: const ValueKey('prj.ws.versions'), icon: Icons.history_rounded, tooltip: t('النسخ السابقة', 'Earlier versions'), onPressed: onVersions),
        ?help,
      ];
      final saveBadge = AppStatusBadge(key: const ValueKey('prj.ws.save'), label: saveText, tone: saveTone, dense: true, dot: true);
      final titleBlock = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(title, style: AppType.section(context), maxLines: 1, overflow: TextOverflow.ellipsis),
        if (meta.isNotEmpty) Text(meta, style: AppType.meta(context), maxLines: 1, overflow: TextOverflow.ellipsis),
      ]);
      final back = onBack == null ? null : AppBackButton(onPressed: onBack);
      final bar = phone
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [?back, Expanded(child: titleBlock), ...tools]),
              AppSpace.gapXs,
              Row(children: [
                Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: saveBadge)),
                if (submit != null) ...[AppSpace.gapXs, Flexible(child: submit)],
              ]),
            ])
          : Row(children: [
              ?back,
              Expanded(child: titleBlock),
              if (avatars != null && box.maxWidth >= _avatarsFrom) ...[AppSpace.gapSm, avatars],
              AppSpace.gapSm,
              Flexible(child: saveBadge),
              ...tools,
              if (run != null) ...[AppSpace.gapXs, run],
              if (submit != null) ...[AppSpace.gapXs, submit],
            ]);
      return DecoratedBox(
        decoration: BoxDecoration(
          color: c.cardBg,
          border: Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline)),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: AppSpace.xs, end: AppSpace.sm, top: AppSpace.xs, bottom: AppSpace.xs),
          child: bar,
        ),
      );
    });
  }
}

/// One open file.
class _Buf {
  _Buf(this.file);
  PrjWorkspaceFile file;
  bool loading = true;
  String? error;
  CodeLineEditingController? code;
  TextEditingController? doc;
  PrjAutosaver? saver;
  String? uploadUrl;

  String get text => code?.text ?? doc?.text ?? '';

  set text(String s) {
    if (code != null) code!.text = s;
    if (doc != null) doc!.text = s;
  }

  void dispose() {
    saver?.dispose();
    code?.dispose();
    doc?.dispose();
  }
}

class PrjWorkspacePage extends StatefulWidget {
  const PrjWorkspacePage({
    super.key,
    required this.courseId,
    required this.projectId,
    this.api,
    this.me,
    this.drafts,
    this.runner,
    this.help,
    this.onSubmit,
    this.listenLive = true,
  });

  final int courseId;
  final int projectId;
  final PrjApi? api;

  /// The `/me` body when the caller has it (the project page); else the page reads it.
  final PrjMeUnlocked? me;
  final PrjDraftStore? drafts;
  final PrjRunner? runner;
  final Widget? help;

  /// F3's submit sheet; null = a plain confirm + `POST …/me/submit`. Resolves with the new `/me` body (or null).
  final Future<PrjMe?> Function(BuildContext context, PrjMeUnlocked me)? onSubmit;
  final bool listenLive;

  @override
  State<PrjWorkspacePage> createState() => _PrjWorkspacePageState();
}

class _PrjWorkspacePageState extends State<PrjWorkspacePage> with WidgetsBindingObserver {
  late final PrjApi _api = widget.api ?? RemotePrjApi();
  late final PrjDraftStore _drafts = widget.drafts ?? PrjDraftStore.instance;
  late final PrjRunner _runner =
      widget.runner ?? PrjServerRunner(_api, courseId: widget.courseId, projectId: widget.projectId);

  PrjMeUnlocked? _me;
  PrjLockedCard? _locked;
  PrjFilesBody? _files;
  String? _error;
  final Map<String, _Buf> _bufs = {};
  final Set<String> _draftPaths = {};
  String? _open;
  final _stdin = TextEditingController();
  PrjRunView _run = const PrjRunView.idle();
  int _phoneTab = 1;
  bool _dock = false;
  double _runWidth = PrjWorkspaceLayout.run;
  StreamSubscription<LiveEvent>? _live;

  int get _cid => widget.courseId;
  int get _pid => widget.projectId;
  int? get _teamId => _me?.team?.id;
  List<String> get _kinds => _me?.workspaceKinds.isNotEmpty == true ? _me!.workspaceKinds : (_me?.project.workspaceKinds ?? const []);
  bool get _hasCode => _kinds.contains('python') || _kinds.contains('cpp');

  bool get _readOnly {
    final me = _me;
    if (me == null) return true;
    return me.project.status != PrjStatus.published || me.submitBlock == 'course_closed';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(AppFonts.ensureCode());
    if (widget.listenLive) _live = LiveEvents.instance.listen({kPrjWorkspaceEvent}, _onLive);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _live?.cancel();
    for (final b in _bufs.values) {
      unawaited(b.saver?.flush()); // the PUT runs on after the page closes
    }
    // the savers are disposed after their last flush has left
    final bufs = [..._bufs.values];
    Future<void>.delayed(const Duration(seconds: 1), () {
      for (final b in bufs) {
        b.dispose();
      }
    });
    _stdin.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive || state == AppLifecycleState.hidden) {
      unawaited(_flushAll());
    }
  }

  Future<void> _flushAll() async {
    await Future.wait([for (final b in _bufs.values) if (b.saver != null) b.saver!.flush()]);
  }

  // ── loading
  Future<void> _load() async {
    setState(() => _error = null);
    try {
      var me = widget.me ?? _me;
      if (me == null) {
        final m = await _api.me(_cid, _pid);
        if (m is PrjMeLocked) {
          if (mounted) setState(() => _locked = m.card);
          return;
        }
        me = m as PrjMeUnlocked;
      }
      if (me.team == null) {
        if (mounted) setState(() => _me = me);
        return;
      }
      final files = await _api.files(_cid, _pid);
      final drafts = await _drafts.all(me.team!.id);
      if (!mounted) return;
      setState(() {
        _me = me;
        _files = files;
        _draftPaths
          ..clear()
          ..addAll(drafts.map((d) => d.path));
      });
      final first = _open ?? _firstFile(files.files);
      if (first != null) await _openFile(first);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = prjErrorMessage(e));
    }
  }

  String? _firstFile(List<PrjWorkspaceFile> files) {
    if (files.isEmpty) return null;
    for (final name in const ['main.py', 'main.cpp', 'report.md']) {
      if (files.any((f) => f.path == name)) return name;
    }
    return (files.where((f) => !f.isUpload).firstOrNull ?? files.first).path;
  }

  PrjWorkspaceFile? _meta(String path) => _files?.files.where((f) => f.path == path).firstOrNull;

  Future<void> _openFile(String path) async {
    final prev = _open;
    if (prev != null && prev != path) unawaited(_bufs[prev]?.saver?.flush());
    final meta = _meta(path);
    if (meta == null) return;
    setState(() {
      _open = path;
      if (MediaQuery.sizeOf(context).width < PrjWorkspaceLayout.phoneBelow) _phoneTab = 1;
    });
    if (_bufs.containsKey(path)) return;
    final b = _Buf(meta);
    _bufs[path] = b;
    try {
      if (meta.isUpload) {
        b.loading = false;
        if (mounted) setState(() {});
        return;
      }
      final r = await _api.file(_cid, _pid, path);
      final draft = await _drafts.read(_teamId!, path);
      if (!mounted) return;
      final server = r.content ?? '';
      b.file = r.file;
      _attach(b, server);
      b.loading = false;
      if (draft != null && draft.content != server) {
        if (draft.baseRev == r.file.rev) {
          // typed here before (offline, a crash): put it back and send it
          b.text = draft.content;
          b.saver!.changed(draft.content);
        } else {
          // the server moved on since: the person chooses
          unawaited(_conflict(b, PrjFileConflict(rev: r.file.rev, content: server), draft.content));
        }
      } else if (draft != null) {
        unawaited(_drafts.remove(_teamId!, path));
        _draftPaths.remove(path);
      }
      setState(() {});
    } on ApiException catch (e) {
      b.loading = false;
      b.error = prjErrorMessage(e);
      if (mounted) setState(() {});
    }
  }

  void _attach(_Buf b, String text) {
    final saver = PrjAutosaver(
      teamId: _teamId!,
      path: b.file.path,
      rev: b.file.rev,
      store: _drafts,
      save: (path, content, base) =>
          _api.saveFile(_cid, _pid, path: path, content: content, baseRev: base, language: prjLanguageOf(path)),
      onSaved: (s) {
        b.file = b.file.copyWith(rev: s.rev, size: s.size, updatedAt: s.updatedAt);
        _draftPaths.remove(b.file.path);
      },
      onConflict: (theirs, mine) => unawaited(_conflict(b, theirs, mine)),
    );
    saver.state.addListener(() {
      if (mounted) setState(() {});
    });
    b.saver = saver;
    if (b.file.isDoc) {
      b.doc = TextEditingController(text: text);
    } else {
      b.code = prjCodeController(text);
    }
  }

  void _changed(_Buf b, String text) {
    _draftPaths.add(b.file.path);
    b.saver?.changed(text);
  }

  Future<void> _conflict(_Buf b, PrjFileConflict theirs, String mine) async {
    if (!mounted) return;
    final keepMine = await showAppSheet<bool>(
      context,
      (ctx) => PrjConflictPanel(
        path: b.file.path,
        mine: mine,
        theirs: theirs,
        onKeepMine: () => Navigator.of(ctx).pop(true),
        onTakeTheirs: () => Navigator.of(ctx).pop(false),
      ),
    );
    final saver = b.saver;
    if (saver == null || !mounted) return;
    if (keepMine ?? true) {
      b.text = mine;
      saver.changed(mine);
      await saver.resolve(keepMine: true, theirsRev: theirs.rev);
    } else {
      await saver.resolve(keepMine: false, theirsRev: theirs.rev);
      if (theirs.deleted) {
        await _reloadFiles();
      } else {
        b.text = theirs.content ?? '';
        b.file = b.file.copyWith(rev: theirs.rev);
      }
      _draftPaths.remove(b.file.path);
    }
    if (mounted) setState(() {});
  }

  Future<void> _reloadFiles() async {
    try {
      final files = await _api.files(_cid, _pid);
      if (!mounted) return;
      setState(() {
        _files = files;
        for (final gone in _bufs.keys.where((p) => !files.files.any((f) => f.path == p)).toList()) {
          final b = _bufs.remove(gone);
          if (b?.saver?.hasUnsaved != true) b?.dispose();
          if (_open == gone) _open = null;
        }
        _open ??= _firstFile(files.files);
      });
      final o = _open;
      if (o != null && !_bufs.containsKey(o)) await _openFile(o);
    } on ApiException catch (e) {
      showAppNotice(prjErrorMessage(e), error: true);
    }
  }

  void _onLive(LiveEvent e) {
    if ('${e.data['project_id']}' != '$_pid') return;
    final path = '${e.data['path'] ?? ''}';
    final rev = int.tryParse('${e.data['rev'] ?? ''}') ?? -1;
    if (path.isEmpty || rev == 0) {
      unawaited(_reloadFiles());
      return;
    }
    final b = _bufs[path];
    if (b == null) {
      unawaited(_reloadFiles());
      return;
    }
    if (b.saver?.hasUnsaved == true || rev <= b.file.rev) return; // the next save meets the 409 and asks
    unawaited(() async {
      try {
        final r = await _api.file(_cid, _pid, path);
        if (!mounted || b.saver?.hasUnsaved == true) return;
        b.text = r.content ?? '';
        b.file = r.file;
        b.saver?.rebase(r.file.rev);
        setState(() {});
        showAppNotice(t('حدّث زميلك الملف $path', 'A teammate updated $path'));
      } on ApiException catch (_) {}
    }());
  }

  // ── actions
  String? get _runEntry {
    final o = _open;
    if (o != null && PrjRunLanguage.forPath(o, _kinds) != null) return o;
    final files = _files?.files ?? const [];
    for (final f in files) {
      if (PrjRunLanguage.forPath(f.path, _kinds) != null) return f.path;
    }
    return null;
  }

  Future<void> _doRun() async {
    final entry = _runEntry;
    if (entry == null || _run.phase == PrjRunPhase.running) return;
    final lang = PrjRunLanguage.forPath(entry, _kinds)!;
    final overrides = [
      for (final b in _bufs.values)
        if (b.saver?.hasUnsaved == true && !b.file.isUpload) PrjRunFile(b.file.path, b.text),
    ];
    final narrow = MediaQuery.sizeOf(context).width;
    setState(() {
      _run = const PrjRunView.running();
      if (narrow < PrjWorkspaceLayout.phoneBelow) _phoneTab = 2;
      if (narrow >= PrjWorkspaceLayout.phoneBelow && narrow < PrjWorkspaceLayout.wideFrom) _dock = true;
    });
    final out = await _runner.run(PrjRunRequest(
      language: lang,
      entry: lang == PrjRunLanguage.python ? (entry.endsWith('.py') ? entry : 'main.py') : null,
      stdin: _stdin.text,
      overrides: overrides,
    ));
    if (mounted) setState(() => _run = PrjRunView.of(out));
  }

  Future<void> _saveVersion() async {
    if (_readOnly) return;
    await _flushAll();
    try {
      await _api.saveVersion(_cid, _pid);
      showAppNotice(t('حُفظت نسخة', 'Version saved'));
    } on ApiException catch (e) {
      showAppNotice(prjErrorMessage(e), error: true);
    }
  }

  Future<void> _versions() async {
    final restored = await showPrjVersionsSheet(context,
        api: _api, courseId: _cid, projectId: _pid, readOnly: _readOnly, beforeSave: _flushAll);
    if (!restored || !mounted) return;
    for (final b in _bufs.values) {
      b.dispose();
    }
    _bufs.clear();
    await _reloadFiles();
  }

  Future<void> _submit() async {
    final me = _me;
    if (me == null) return;
    await _flushAll();
    if (!mounted) return;
    final custom = widget.onSubmit;
    if (custom != null) {
      final next = await custom(context, me);
      if (next is PrjMeUnlocked && mounted) setState(() => _me = next);
      return;
    }
    final ok = await appConfirm(context,
        message: t('اللي في مساحة العمل الحين بينسلّم، ويشوفه المعلم مثل ما هو. تقدر تسلّم من جديد قبل الموعد.',
            'What is in the workspace now is submitted, and the teacher sees it as it is. You can submit again before the deadline.'),
        confirmLabel: t('سلّم المشروع', 'Submit the project'));
    if (!ok) return;
    try {
      final r = await _api.submit(_cid, _pid);
      showAppNotice(t('سُلِّم المشروع', 'Project submitted'));
      if (r.me is PrjMeUnlocked && mounted) setState(() => _me = r.me as PrjMeUnlocked);
    } on ApiException catch (e) {
      showAppNotice(prjErrorMessage(e), error: true);
    }
  }

  Future<String?> _askName({required String title, String initial = '', Set<String> taken = const {}}) async {
    final ctrl = TextEditingController(text: initial);
    String? err;
    final r = await showAppSheet<String>(
      context,
      (ctx) => StatefulBuilder(
        builder: (ctx, set) => AppSheetContent(
          title: title,
          icon: Icons.drive_file_rename_outline_rounded,
          footer: AppButtonRow(
            primary: AppButton.primary(
              key: const ValueKey('prj.name.ok'),
              label: t('تم', 'Done'),
              onPressed: () {
                final e = prjPathError(ctrl.text, taken: taken);
                if (e != null) return set(() => err = e);
                Navigator.of(ctx).pop(ctrl.text.trim());
              },
            ),
            secondary: [AppButton.ghost(label: t('إلغاء', 'Cancel'), onPressed: () => Navigator.of(ctx).pop())],
          ),
          children: [
            AppField(
              controller: ctrl,
              label: t('اسم الملف', 'File name'),
              hint: 'main.py · src/utils.cpp · notes.md',
              ltr: true,
              autofocus: true,
              errorText: err,
              helper: t('حروف إنجليزية وأرقام و . _ - / بس', 'English letters, digits and . _ - / only'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    return r;
  }

  String get _suggestedName {
    final taken = {for (final f in _files?.files ?? const <PrjWorkspaceFile>[]) f.path};
    final base = _kinds.contains('python') ? 'main.py' : _kinds.contains('cpp') ? 'main.cpp' : 'notes.md';
    if (!taken.contains(base)) return base;
    final dot = base.lastIndexOf('.');
    for (var i = 2;; i++) {
      final n = '${base.substring(0, dot)}$i${base.substring(dot)}';
      if (!taken.contains(n)) return n;
    }
  }

  Future<void> _newFile() async {
    final taken = {for (final f in _files?.files ?? const <PrjWorkspaceFile>[]) f.path};
    final name = await _askName(title: t('ملف جديد', 'New file'), initial: _suggestedName, taken: taken);
    if (name == null) return;
    try {
      await _api.saveFile(_cid, _pid,
          path: name, content: name.toLowerCase().endsWith('.md') ? prjReportTemplate() : '', language: prjLanguageOf(name));
      await _reloadFiles();
      await _openFile(name);
    } on ApiException catch (e) {
      showAppNotice(prjErrorMessage(e), error: true);
    }
  }

  Future<void> _rename(PrjWorkspaceFile f) async {
    final taken = {for (final x in _files?.files ?? const <PrjWorkspaceFile>[]) if (x.path != f.path) x.path};
    final name = await _askName(title: t('أعد التسمية', 'Rename'), initial: f.path, taken: taken);
    if (name == null || name == f.path) return;
    final b = _bufs[f.path];
    await b?.saver?.flush();
    try {
      final meta = await _api.renameFile(_cid, _pid, path: f.path, newPath: name, baseRev: b?.file.rev ?? f.rev);
      await _drafts.rename(_teamId!, f.path, name);
      if (b != null) {
        _bufs.remove(f.path);
        b.file = meta;
        b.saver?.path = name;
        b.saver?.rebase(meta.rev);
        _bufs[name] = b;
      }
      if (_open == f.path) _open = name;
      await _reloadFiles();
    } on ApiException catch (e) {
      showAppNotice(prjErrorMessage(e), error: true);
    }
  }

  Future<void> _delete(PrjWorkspaceFile f) async {
    final ok = await appConfirm(context,
        message: t('«${f.path}» بينحذف من ملفات الفريق. يبقى في النسخ السابقة إذا كان محفوظ فيها.',
            '«${f.path}» is deleted from the team\'s files. It stays in earlier versions that hold it.'),
        danger: true,
        confirmLabel: t('احذف', 'Delete'));
    if (!ok) return;
    try {
      await _api.deleteFile(_cid, _pid, f.path);
      await _drafts.remove(_teamId!, f.path);
      _draftPaths.remove(f.path);
      _bufs.remove(f.path)?.dispose();
      if (_open == f.path) _open = null;
      await _reloadFiles();
    } on ApiException catch (e) {
      showAppNotice(prjErrorMessage(e), error: true);
    }
  }

  static String _contentType(String name) {
    final n = name.toLowerCase();
    if (n.endsWith('.pdf')) return 'application/pdf';
    if (n.endsWith('.png')) return 'image/png';
    if (n.endsWith('.jpg') || n.endsWith('.jpeg')) return 'image/jpeg';
    if (n.endsWith('.webp')) return 'image/webp';
    if (n.endsWith('.gif')) return 'image/gif';
    if (n.endsWith('.zip')) return 'application/zip';
    if (n.endsWith('.txt')) return 'text/plain';
    if (n.endsWith('.csv')) return 'text/csv';
    if (n.endsWith('.docx')) return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    if (n.endsWith('.xlsx')) return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
    if (n.endsWith('.pptx')) return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
    return 'application/octet-stream';
  }

  Future<void> _upload() async {
    final f = await FilePicker.pickFile();
    if (f == null) return;
    final bytes = await f.readAsBytes();
    showAppNotice(t('يُرفع ${f.name}…', 'Uploading ${f.name}…'));
    try {
      final meta = bytes.length <= PrjWorkspaceLayout.multipartMax
          ? await _api.upload(_cid, _pid, fileName: f.name, bytes: bytes)
          : await prjUploadLarge(_api, _cid, _pid, fileName: f.name, bytes: bytes, contentType: _contentType(f.name));
      showAppNotice(t('رُفع ${meta.name}', '${meta.name} uploaded'));
      await _reloadFiles();
    } on ApiException catch (e) {
      showAppNotice(prjErrorMessage(e), error: true);
    } catch (_) {
      showAppNotice(t('ما قدرنا نرفع الملف، جرّب مرة ثانية', 'The file could not be uploaded, try again'), error: true);
    }
  }

  Future<void> _openUpload(PrjWorkspaceFile f) async {
    try {
      final link = await _api.fileLink(_cid, _pid, f.path);
      await openExternalLink(link.url);
    } on ApiException catch (e) {
      showAppNotice(prjErrorMessage(e), error: true);
    }
  }

  // ── building
  Widget _tree({VoidCallback? afterOpen}) {
    final files = _files;
    return PrjFileTree(
      files: files?.files ?? const [],
      selectedPath: _open,
      unsaved: {..._draftPaths, for (final b in _bufs.values) if (b.saver?.hasUnsaved == true) b.file.path},
      readOnly: _readOnly,
      canCreate: _hasCode || _kinds.contains('document'),
      canUpload: _kinds.contains('files') || _kinds.contains('document'),
      usedBytes: files?.usedBytes ?? 0,
      maxBytes: files?.maxBytes ?? 0,
      maxFiles: files?.maxFiles ?? 20,
      onOpen: (f) {
        afterOpen?.call();
        unawaited(_openFile(f.path));
      },
      onNew: _newFile,
      onUpload: _upload,
      onRename: _rename,
      onDelete: _delete,
    );
  }

  Widget _editor() {
    final o = _open;
    final b = o == null ? null : _bufs[o];
    if (b == null) {
      return AppEmpty(
        icon: Icons.description_outlined,
        title: t('ما فيه ملف مفتوح', 'No file open'),
        message: (_files?.files.isEmpty ?? true)
            ? t('ابدأ بملف جديد أو ارفع ملفًا', 'Start with a new file or upload one')
            : t('اختر ملفًا من القائمة', 'Pick a file from the list'),
        actionLabel: _readOnly ? null : t('ملف جديد', 'New file'),
        onAction: _readOnly ? null : _newFile,
      );
    }
    if (b.loading) return const AppListSkeleton(items: 4, withAvatar: false);
    if (b.error != null) return AppErrorState(message: b.error, onRetry: () => _bufs.remove(b.file.path) == null ? null : _openFile(b.file.path));
    if (b.file.isUpload) return _UploadCard(file: b.file, onOpen: () => _openUpload(b.file));
    if (b.doc != null) {
      return Padding(
        padding: const EdgeInsets.all(AppSpace.sm),
        child: PrjDocEditor(
          key: ValueKey('prj.doc.${b.file.path}'),
          controller: b.doc!,
          readOnly: _readOnly,
          attachments: _me?.project.attachments ?? const [],
          onChanged: (s) => _changed(b, s),
        ),
      );
    }
    return PrjCodeEditor(
      key: ValueKey('prj.code.${b.file.path}'),
      controller: b.code!,
      language: b.file.language.isEmpty ? prjLanguageOf(b.file.path) : b.file.language,
      readOnly: _readOnly,
      onChanged: (s) => _changed(b, s),
      onRun: _runEntry == null ? null : _doRun,
      onSave: _saveVersion,
    );
  }

  Widget _runPanel({bool showButton = true}) => PrjRunPanel(
        view: _run,
        stdin: _stdin,
        onRun: _runEntry == null ? null : _doRun,
        showRunButton: showButton,
        runHint: _runEntry == null ? null : t('يبدأ من ${_runEntry!}', 'Starts from ${_runEntry!}'),
      );

  PrjSaveState get _saveState => prjWorstState([for (final b in _bufs.values) if (b.saver != null) b.saver!.state.value]);

  DateTime? get _savedAt {
    DateTime? best;
    for (final b in _bufs.values) {
      final s = b.saver?.savedAt;
      if (s != null && (best == null || s.isAfter(best))) best = s;
    }
    return best;
  }

  String? get _readOnlyNote {
    final me = _me;
    if (me == null || !_readOnly) return null;
    if (me.submitBlock == 'course_closed') return t('الدورة مقفلة — للقراءة بس', 'The course is closed — read-only');
    return t('المشروع مقفل — للقراءة بس', 'The project is closed — read-only');
  }

  Widget _header(BoxConstraints box) {
    final me = _me!;
    final due = me.dueEffective ?? me.project.dueAt;
    final soon = due != null && due.difference(DateTime.now().toUtc()).inHours < 24 && due.isAfter(DateTime.now().toUtc());
    final medium = box.maxWidth >= PrjWorkspaceLayout.phoneBelow && box.maxWidth < PrjWorkspaceLayout.wideFrom;
    return PrjWorkspaceHeader(
      title: me.project.title,
      dueAt: due,
      members: me.team?.members ?? const [],
      saveState: _saveState,
      savedAt: _savedAt,
      onBack: Navigator.of(context).canPop() ? () => Navigator.of(context).maybePop() : null,
      onRun: _hasCode && _runEntry != null ? _doRun : null,
      running: _run.phase == PrjRunPhase.running,
      onSubmit: _readOnly ? null : _submit,
      submitPrimary: soon,
      submitLabel: me.submissions.isEmpty ? t('سلّم', 'Submit') : t('أعِد التسليم', 'Submit again'),
      onVersions: _versions,
      onFiles: medium ? () => _filesDrawer() : null,
      help: widget.help,
      readOnlyNote: _readOnlyNote,
    );
  }

  void _filesDrawer() {
    showAppDrawer<void>(
      context,
      title: t('الملفات', 'Files'),
      icon: Icons.folder_open_rounded,
      width: PrjWorkspaceLayout.tree + AppSpace.xxl * 2,
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.7,
        child: _tree(afterOpen: () => Navigator.of(ctx).maybePop()),
      ),
    );
  }

  Widget _body(BoxConstraints box) {
    final w = box.maxWidth;
    final c = context.colors;
    final o = _open;
    final b = o == null ? null : _bufs[o];
    final keyBar = b?.code != null && !_readOnly && prjTouchPlatform(context)
        ? AnimatedBuilder(animation: b!.code!, builder: (_, _) => PrjKeyBar.forController(b.code!))
        : null;
    if (w >= PrjWorkspaceLayout.wideFrom) {
      return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(width: PrjWorkspaceLayout.tree, child: _tree()),
        VerticalDivider(width: AppBorder.hairline, thickness: AppBorder.hairline, color: c.divider),
        Expanded(child: _editor()),
        if (_hasCode) ...[
          _Resizer(onDrag: (dx) {
            final rtl = Directionality.of(context) == TextDirection.rtl;
            setState(() => _runWidth = (_runWidth + (rtl ? dx : -dx)).clamp(PrjWorkspaceLayout.runMin, PrjWorkspaceLayout.runMax));
          }),
          SizedBox(width: _runWidth, child: _runPanel(showButton: false)),
        ],
      ]);
    }
    if (w >= PrjWorkspaceLayout.phoneBelow) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: _editor()),
        ?keyBar,
        if (_hasCode) ...[
          _DockBar(open: _dock, onToggle: () => setState(() => _dock = !_dock), status: _run),
          if (_dock) SizedBox(height: PrjWorkspaceLayout.dockHeight, child: _runPanel(showButton: false)),
        ],
      ]);
    }
    final tabs = [
      AppTabItem(t('الملفات', 'Files'), icon: Icons.folder_outlined),
      AppTabItem(t('المحرر', 'Editor'), icon: Icons.edit_note_rounded),
      if (_hasCode) AppTabItem(t('المخرجات', 'Output'), icon: Icons.terminal_rounded),
    ];
    final tab = _phoneTab.clamp(0, tabs.length - 1);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.xs, AppSpace.sm, AppSpace.xxs),
        child: AppTabs(items: tabs, index: tab, expand: true, onChanged: (i) => setState(() => _phoneTab = i)),
      ),
      Expanded(
        child: switch (tab) {
          0 => _tree(afterOpen: () => setState(() => _phoneTab = 1)),
          2 => _runPanel(),
          _ => _editor(),
        },
      ),
      if (tab == 1) ?keyBar,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final Widget page;
    if (_error != null) {
      page = Center(child: AppErrorState(message: _error, onRetry: _load));
    } else if (_locked != null) {
      page = Center(
        child: AppEmpty(
          icon: Icons.lock_outline_rounded,
          title: t('المشروع مقفل', 'The project is locked'),
          message: t('أنجز المطلوب في صفحة المشروع ليُفتح لك', 'Finish what the project page asks to open it'),
        ),
      );
    } else if (_me == null) {
      page = const AppListSkeleton(items: 5, withAvatar: false);
    } else if (_me!.team == null) {
      page = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LayoutBuilder(builder: (context, box) => _header(box)),
        Expanded(
          child: Center(
            child: AppEmpty(
              icon: Icons.groups_outlined,
              title: t('انضم لفريق أول', 'Join a team first'),
              message: t('مساحة العمل للفريق: كوّن فريقًا أو انضم برمز من صفحة المشروع', 'The workspace belongs to the team: form one or join with a code on the project page'),
            ),
          ),
        ),
      ]);
    } else if (_files == null) {
      page = const AppListSkeleton(items: 5, withAvatar: false);
    } else {
      page = LayoutBuilder(
        builder: (context, box) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _header(box),
          Expanded(child: _body(box)),
        ]),
      );
    }
    final phone = MediaQuery.sizeOf(context).width < PrjWorkspaceLayout.phoneBelow;
    final fab = phone && _me?.team != null && _files != null && _phoneTab == 1 && _hasCode && _runEntry != null
        ? FloatingActionButton.extended(
            key: const ValueKey('prj.ws.fab'),
            onPressed: _run.phase == PrjRunPhase.running ? null : _doRun,
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(t('تشغيل', 'Run')),
          )
        : null;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): () => unawaited(_saveVersion()),
        const SingleActivator(LogicalKeyboardKey.keyS, meta: true): () => unawaited(_saveVersion()),
      },
      child: BasePage(
        floatingActionButton: fab,
        child: SafeArea(child: page),
      ),
    );
  }
}

class _Resizer extends StatelessWidget {
  const _Resizer({required this.onDrag});
  final ValueChanged<double> onDrag;

  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: SystemMouseCursors.resizeColumn,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (d) => onDrag(d.delta.dx),
          child: SizedBox(
            width: AppSpace.xs,
            child: Center(child: VerticalDivider(width: AppBorder.hairline, thickness: AppBorder.hairline, color: context.colors.divider)),
          ),
        ),
      );
}

class _DockBar extends StatelessWidget {
  const _DockBar({required this.open, required this.onToggle, required this.status});
  final bool open;
  final VoidCallback onToggle;
  final PrjRunView status;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = status.result;
    final chip = r != null && status.phase == PrjRunPhase.done ? prjRunStatusChip(r.status) : null;
    return Material(
      color: c.cardBg2,
      child: InkWell(
        key: const ValueKey('prj.ws.dock'),
        onTap: onToggle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
            child: Row(children: [
              Icon(Icons.terminal_rounded, size: AppIconSize.md, color: c.textMedium),
              AppSpace.gapXs,
              Flexible(child: Text(t('المخرجات', 'Output'), style: AppType.label(context), maxLines: 1, overflow: TextOverflow.ellipsis)),
              if (chip != null) ...[AppSpace.gapXs, Flexible(child: AppStatusBadge(label: chip.$1, tone: chip.$2, dense: true))],
              const Spacer(),
              Icon(open ? Icons.expand_more_rounded : Icons.expand_less_rounded, color: c.textMedium),
            ]),
          ),
        ),
      ),
    );
  }
}

class _UploadCard extends StatelessWidget {
  const _UploadCard({required this.file, required this.onOpen});
  final PrjWorkspaceFile file;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: AppWidthBox(
            width: AppWidth.form,
            child: AppCard(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Icon(prjFileIcon(file), size: AppIconSize.hero, color: context.colors.textMedium),
                AppSpace.gapSm,
                Text(file.name, textAlign: TextAlign.center, style: AppType.section(context), textDirection: TextDirection.ltr, maxLines: 2, overflow: TextOverflow.ellipsis),
                if (file.size > 0) Text(fileSizeLabel(file.size), textAlign: TextAlign.center, style: AppType.meta(context)),
                AppSpace.gapMd,
                AppButton.secondary(key: const ValueKey('prj.ws.upload.open'), label: t('افتح الملف', 'Open the file'), icon: Icons.open_in_new_rounded, onPressed: onOpen),
              ]),
            ),
          ),
        ),
      );
}
