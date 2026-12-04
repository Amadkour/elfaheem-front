// lib/features/notebook/notebook_quick.dart
//
// The notebook over a full-screen lesson video (D-1961). The player's notebook button offers two things:
//
//   Capture this frame   the server grabs the frame at the playing second (POST /me/notebook/frame: nothing is read
//                        off the screen, so the player's screen protection stays as it is) and it lands ON the
//                        lesson's page, pinned like a photo on the board's current page (notebook_photos.dart), with
//                        a "⏱ 12:34" line on the rail
//   Quick notes          [NotebookQuickNotes]: the lesson's page over the video, on the pen (the live room's
//                        whiteboard, notebook_editor.dart) with the keyboard as the second mode, saved by itself;
//                        the video keeps playing (or is paused from the notes' own button)
//
// Both write the same page through one [NotebookLessonSession] the player keeps: the lesson's latest page, else a new
// one titled with the lesson — the side notebook's rule (notebook_workspace.dart) — so a frame captured while the
// notes are open lands in what the notes show, and nothing is overwritten by a stale copy.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/notebook/notebook_api.dart';
import 'package:flutter_education_app/features/notebook/notebook_board.dart';
import 'package:flutter_education_app/features/notebook/notebook_editor.dart';
import 'package:flutter_education_app/features/notebook/notebook_models.dart';
import 'package:flutter_education_app/features/notebook/notebook_workspace.dart';

/// The lesson's notebook page while a video plays: loaded once, edited from the quick notes and the frame capture,
/// saved by itself [kNotebookAutosave] after the last change (and when it is disposed).
class NotebookLessonSession extends ChangeNotifier {
  NotebookLessonSession({
    required this.api,
    required this.courseId,
    this.subjectId,
    required this.lessonId,
    this.lessonTitle,
  });

  final NotebookApi api;
  final int courseId;
  final int? subjectId;
  final int lessonId;
  final String? lessonTitle;

  NotePage? _page;
  Future<NotePage>? _loading;
  Timer? _timer;
  bool _saving = false, _again = false, _disposed = false;

  /// The page as this device holds it (null until [load]).
  NotePage? get page => _page;
  NotebookSaveState state = NotebookSaveState.saved;
  Object? error;

  /// The super admin switched the notebook off (403 feature_disabled).
  bool off = false;

  /// The keyboard's line still being typed: saved with the page, not yet one of its blocks.
  NoteBlock? line;

  /// The lesson's latest page, else a new one (nothing is created until something is written).
  Future<NotePage> load() => _loading ??= _load();

  Future<NotePage> _load() async {
    try {
      final r = await api.pages(courseId: courseId, lessonId: lessonId, limit: 1);
      final mine = r.items.where((p) => !p.deleted && p.lessonId == lessonId).firstOrNull;
      _page = mine ?? _newPage();
      error = null;
    } catch (e) {
      _loading = null;
      off = notebookDisabled(e);
      error = e;
      _notify();
      rethrow;
    }
    _notify();
    return _page!;
  }

  NotePage _newPage() {
    final title = lessonTitle?.trim() ?? '';
    return NotePage(
      id: 0,
      clientId: newNoteClientId(),
      courseId: courseId,
      subjectId: subjectId,
      lessonId: lessonId,
      title: title.length > 120 ? title.substring(0, 120) : title,
    );
  }

  NotePage? get _toSave {
    final p = _page;
    final l = line;
    if (p == null || l == null || l.isBlank) return p;
    return p.copyWith(blocks: [...p.blocks, l]);
  }

  /// What was written changed: kept now, saved a moment later.
  void edit({List<NoteBlock>? blocks, NoteInk? ink}) {
    final p = _page;
    if (p == null) return;
    _page = p.copyWith(blocks: blocks, ink: ink);
    changed();
  }

  /// [line] (or something outside [edit]) changed: save a moment later.
  void changed() {
    _timer?.cancel();
    state = NotebookSaveState.pending;
    _timer = Timer(kNotebookAutosave, () => unawaited(flush()));
    _notify();
  }

  /// Saves now. Only the id and the version come back from the server: what the device holds stays (the board being
  /// drawn on is never reloaded under the pen).
  Future<void> flush() async {
    _timer?.cancel();
    final draft = _toSave;
    if (draft == null) return;
    if (draft.isEmpty && draft.id == 0) {
      state = NotebookSaveState.saved;
      return;
    }
    if (_saving) {
      _again = true;
      return;
    }
    _saving = true;
    state = NotebookSaveState.saving;
    _notify();
    try {
      final saved = await api.save(draft);
      _page = _page!.copyWith(id: saved.id, version: saved.version, shared: saved.shared);
      state = _timer?.isActive == true ? NotebookSaveState.pending : NotebookSaveState.saved;
      error = null;
    } catch (e) {
      state = NotebookSaveState.failed;
      error = e;
    } finally {
      _saving = false;
      _notify();
      if (_again) {
        _again = false;
        unawaited(flush());
      }
    }
  }

  /// The frame of [materialId] at [at] onto the page — pinned on the board's current page, its time stamp line on
  /// the rail — saved at once. Throws what the server answered (the caller says it).
  Future<NoteFrame> captureFrame({required int materialId, required Duration at}) async {
    await load();
    final f = await api.captureFrame(materialId: materialId, at: at);
    final p = _page!;
    edit(
      blocks: [...p.blocks, f.block, NoteBlock(NoteBlockKind.paragraph, notebookStamped(Duration(seconds: f.at), ''))],
      ink: NoteBoard.pinFrame(p.ink, key: f.key),
    );
    await flush();
    if (state == NotebookSaveState.failed && error != null) throw error!;
    return f;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    // what is not saved yet goes now: the student never presses Save
    final pending = state != NotebookSaveState.saved || (_timer?.isActive ?? false);
    _timer?.cancel();
    _disposed = true;
    if (pending) unawaited(flush());
    super.dispose();
  }
}

/// The quick notes over the full-screen video: the lesson's page on the pen (the keyboard as the second mode), a
/// time stamp button, the video's play / pause ([playButton], the player's own) and close.
class NotebookQuickNotes extends StatefulWidget {
  const NotebookQuickNotes({
    super.key,
    required this.session,
    required this.video,
    required this.onClose,
    this.playButton,
    this.expanded = false,
    this.onExpand,
  });

  final NotebookLessonSession session;
  final NotebookVideoLink video;
  final VoidCallback onClose;

  /// The notes cover the whole screen; [onExpand] switches (null: not offered).
  final bool expanded;
  final VoidCallback? onExpand;

  /// The video's play / pause (the player rebuilds it with the video; the notes never do).
  final Widget? playButton;

  @override
  State<NotebookQuickNotes> createState() => _NotebookQuickNotesState();
}

class _NotebookQuickNotesState extends State<NotebookQuickNotes> {
  bool _pen = true;
  final _line = TextEditingController();
  NoteBlockKind _kind = NoteBlockKind.paragraph;

  NotebookLessonSession get _s => widget.session;

  @override
  void initState() {
    super.initState();
    _s.addListener(_onSession);
    if (_s.page == null) unawaited(_s.load().catchError((Object _) => NotePage(id: 0, clientId: '')));
  }

  @override
  void didUpdateWidget(NotebookQuickNotes old) {
    super.didUpdateWidget(old);
    if (!identical(old.session, widget.session)) {
      old.session.removeListener(_onSession);
      widget.session.addListener(_onSession);
    }
  }

  @override
  void dispose() {
    _s.removeListener(_onSession);
    _commitLine();
    _line.dispose();
    super.dispose();
  }

  void _onSession() {
    if (mounted) setState(() {});
  }

  /// The typed line in progress becomes one of the page's blocks.
  void _commitLine() {
    final text = _line.text.trim();
    final p = _s.page;
    _s.line = null;
    if (text.isEmpty || p == null) return;
    _s.edit(blocks: [...p.blocks, NoteBlock(_kind, text)]);
    _line.clear();
  }

  void _stamp() {
    final p = _s.page;
    if (p == null) return;
    final at = widget.video.position();
    if (_pen) {
      _s.edit(blocks: [...p.blocks, NoteBlock(NoteBlockKind.paragraph, notebookStamped(at, ''))]);
    } else {
      final text = notebookStampOf(_line.text)?.rest ?? _line.text;
      final next = '${notebookStamped(at, '')} ';
      _line.value = TextEditingValue(text: next + text, selection: TextSelection.collapsed(offset: (next + text).length));
      _onLine();
    }
  }

  void _onLine() {
    _s.line = NoteBlock(_kind, _line.text.trim());
    _s.changed();
  }

  void _mode(bool pen) {
    if (pen == _pen) return;
    if (pen) _commitLine();
    setState(() => _pen = pen);
  }

  List<Widget> _actions() => [
    if (_s.state == NotebookSaveState.failed)
      AppIconButton(
        key: const ValueKey('nb.quick.retry'),
        icon: Icons.sync_problem_rounded,
        tooltip: 'nb_ws_save_failed'.tr,
        onPressed: () => unawaited(_s.flush()),
      ),
    ?widget.playButton,
  ];

  Widget _stampButton() =>
      AppIconButton(key: const ValueKey('nb.stamp'), icon: Icons.timer_outlined, tooltip: 'nb_ws_stamp_tip'.tr, onPressed: _stamp);

  /// The keyboard / pen switch and the time stamp: beside close, always in sight (a narrow bar scrolls its end).
  Widget _modeButton() => AppIconButton(
    key: const ValueKey('nb.quick.mode'),
    icon: _pen ? Icons.keyboard_alt_outlined : Icons.draw_outlined,
    tooltip: (_pen ? 'sb_nb_mode_type' : 'sb_nb_mode_pen').tr,
    onPressed: () => _mode(!_pen),
  );

  /// The notes over the whole screen / back beside the video (Ctrl+Shift+F too).
  Widget? _expandButton() => widget.onExpand == null
      ? null
      : AppIconButton(
          key: const ValueKey('nb.quick.expand'),
          icon: widget.expanded ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
          tooltip: '${(widget.expanded ? 'nb_fs_exit' : 'nb_fs_enter').tr} ($kNotebookFullScreenKeys)',
          onPressed: widget.onExpand,
        );

  Widget _close() => AppIconButton(
    key: const ValueKey('nb.quick.close'),
    icon: Icons.close_rounded,
    tooltip: 'nb_quick_close'.tr,
    onPressed: widget.onClose,
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final page = _s.page;
    final caption = widget.video.lessonTitle?.trim().isNotEmpty == true ? widget.video.lessonTitle!.trim() : 'nb_quick_title'.tr;
    Widget body;
    if (page == null) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [_close(), const Spacer()]),
          Expanded(
            child: _s.error == null
                ? const AppListSkeleton(items: 3)
                : Center(
                    child: AppErrorState(
                      message: _s.off ? 'nb_quick_off'.tr : appErrorMessage(_s.error),
                      onRetry: _s.off ? null : () => unawaited(_s.load().catchError((Object _) => NotePage(id: 0, clientId: ''))),
                    ),
                  ),
          ),
        ],
      );
    } else if (_pen) {
      body = NotebookPenEditor(
        key: ValueKey('nb.quick.pen.${page.clientId}'),
        caption: caption,
        showCaption: false,
        blocks: page.blocks,
        ink: page.ink,
        onInk: (ink) => _s.edit(ink: ink),
        barLeading: [_close(), ?_expandButton(), _modeButton(), _stampButton()],
        barTrailing: _actions(),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [_close(), ?_expandButton(), _modeButton(), _stampButton(), const Spacer(), ..._actions()]),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: NotebookTypedEditor(
                caption: caption,
                blocks: page.blocks,
                controller: _line,
                kind: _kind,
                onKind: (k) => setState(() => _kind = k),
                onLine: _onLine,
                onBlocks: (b) {
                  _s.line = null;
                  _s.edit(blocks: b);
                },
              ),
            ),
          ),
        ],
      );
    }
    return NotebookFullScreenKeys(
      onToggle: widget.onExpand,
      child: NotebookSeekScope(
      seek: widget.video.seek,
      child: Semantics(
        container: true,
        label: 'nb_quick_title'.tr,
        child: Material(
          color: c.background.withValues(alpha: 0.94),
          child: SafeArea(
            left: false,
            child: Padding(padding: const EdgeInsets.all(AppSpace.sm), child: body),
          ),
        ),
      ),
      ),
    );
  }
}
