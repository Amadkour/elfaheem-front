// lib/features/notebook/notebook_workspace.dart
//
// The notebook as a workspace (D-1940): several pages open at once as tabs, two of them side by side on a wide
// screen ("صفحتين جنب بعض"), every page saved by itself while the student writes (no Save button), and, beside a
// lesson's video, a "⏱ وقت الفيديو" chip that writes the playing time into the note: tapping that time later jumps
// the video back to it.
//
//   NotebookWorkspace          the tabs, the page grid ("كل الصفحات") and the open page(s); hosted by
//   NotebookFullScreenPage     the notebook on its own page (from the subject page's panel), and by
//   VideoPlayerScreen          docked beside / under a lesson's video (with a [NotebookVideoLink])
//
// The time stamp is plain text at the start of a line ("⏱ 12:34 …"): the server's block kinds stay as they are, and
// a page written beside a video reads the same everywhere. NotebookBlockView draws it as a chip; a
// [NotebookSeekScope] above makes the chip seek.
//
// D-1961: handwriting first. A new page, and a page that holds ink or nothing but time stamps / frames, opens on the
// pen (the live room's whiteboard, notebook_editor.dart); the keyboard is the second mode. The pen page is not in a
// scrolling column: the board takes the pane's height (it scrolls and zooms by itself).
//
// Full screen (the owner's "how do I go full screen?"): every place the notebook opens has a labelled button for it in
// its own header — the course page's notebook (notebook_dock.dart), the bar here beside a lesson's video
// ([NotebookWorkspace.onFullScreen]), the quick notes over the full-screen video — and Ctrl+Shift+F
// ([NotebookFullScreenKeys]); the full-screen page leaves with the same keys, Esc or its own button.
//
// Beside a video a "📷" button pins the frame on screen onto the page (POST /me/notebook/frame, notebook_photos.dart).
//
// Kill switch `course.notebook` (as the panel): a 403 feature_disabled draws nothing.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/notebook/notebook_api.dart';
import 'package:flutter_education_app/features/notebook/notebook_board.dart';
import 'package:flutter_education_app/features/notebook/notebook_editor.dart';
import 'package:flutter_education_app/features/notebook/notebook_models.dart';
import 'package:flutter_education_app/features/notebook/notebook_panel.dart' show kNotebookFeatureKey, notebookCaption;
import 'package:flutter_education_app/features/notebook/notebook_paper.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';

/// The video beside the notebook: where it is now, and how to send it back to a time.
class NotebookVideoLink {
  const NotebookVideoLink({required this.position, required this.seek, this.lessonTitle, this.materialId});

  final Duration Function() position;
  final void Function(Duration at) seek;

  /// The title a new page written beside this lesson gets.
  final String? lessonTitle;

  /// The video's material: its frame can be pinned onto the page (null: no capture button).
  final int? materialId;
}

/// The keys that open / leave the notebook's full screen, as shown in the buttons' tooltips.
const String kNotebookFullScreenKeys = 'Ctrl+Shift+F';

/// Ctrl+Shift+F (⌘+Shift+F) calls [onToggle] while this is on the top route (a hardware keyboard: web, desktop, a
/// tablet's keyboard). Null [onToggle]: nothing.
class NotebookFullScreenKeys extends StatefulWidget {
  const NotebookFullScreenKeys({super.key, required this.onToggle, required this.child});

  final VoidCallback? onToggle;
  final Widget child;

  /// The key event is the full-screen shortcut.
  static bool matches(KeyEvent e) {
    if (e is! KeyDownEvent || e.logicalKey != LogicalKeyboardKey.keyF) return false;
    final k = HardwareKeyboard.instance;
    return (k.isControlPressed || k.isMetaPressed) && k.isShiftPressed && !k.isAltPressed;
  }

  @override
  State<NotebookFullScreenKeys> createState() => _NotebookFullScreenKeysState();
}

class _NotebookFullScreenKeysState extends State<NotebookFullScreenKeys> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent e) {
    final toggle = widget.onToggle;
    if (toggle == null || !mounted || !NotebookFullScreenKeys.matches(e)) return false;
    // a notebook under another page (the full-screen one pushed over it) leaves the keys to that page
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    toggle();
    return true;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The labelled "Full screen" button of a notebook header: the icon and the words when [compact] is false, the icon
/// alone (the words in its tooltip and for the screen reader) on a narrow header.
class NotebookFullScreenButton extends StatelessWidget {
  const NotebookFullScreenButton({super.key, required this.onPressed, this.compact = false, this.exit = false});

  final VoidCallback? onPressed;
  final bool compact;

  /// Leaves the full screen instead.
  final bool exit;

  @override
  Widget build(BuildContext context) {
    final label = (exit ? 'nb_fs_exit' : 'nb_fs_enter').tr;
    final tip = '$label ($kNotebookFullScreenKeys)';
    final icon = exit ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded;
    if (compact) {
      return AppIconButton(key: const ValueKey('nb.fullscreen'), icon: icon, tooltip: tip, onPressed: onPressed);
    }
    return Tooltip(
      message: tip,
      child: AppChip(key: const ValueKey('nb.fullscreen'), label: label, icon: icon, onTap: onPressed),
    );
  }
}

/// Pages wider than this show two open pages side by side.
const double kNotebookSpreadMinWidth = 1000;

/// How long the student must stop writing before the page is saved.
const Duration kNotebookAutosave = Duration(milliseconds: 1200);

/// The most pages open as tabs; opening one more closes the oldest one that is saved.
const int kNotebookMaxTabs = 8;

/// Opens the notebook of a course on its own page. Beside a lesson's video: [lessonId] and [video] (the time stamps
/// and the frame button keep working while the video plays under it).
Future<void> openNotebookFullScreen(
  BuildContext context, {
  required int courseId,
  int? subjectId,
  required String subjectTitle,
  int? lessonId,
  NotebookVideoLink? video,
  NotebookApi? api,
}) async {
  // what an open notebook is still saving lands before the full-screen page reads the pages
  await NotebookApi.settled();
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => NotebookFullScreenPage(
        courseId: courseId,
        subjectId: subjectId,
        subjectTitle: subjectTitle,
        lessonId: lessonId,
        video: video,
        api: api,
      ),
    ),
  );
  // and what it saved as it closed lands before the notebook under it reads them again
  await NotebookApi.settled();
}

class NotebookFullScreenPage extends StatelessWidget {
  const NotebookFullScreenPage({
    super.key,
    required this.courseId,
    this.subjectId,
    required this.subjectTitle,
    this.lessonId,
    this.video,
    this.api,
  });

  final int courseId;
  final int? subjectId;
  final String subjectTitle;
  final int? lessonId;
  final NotebookVideoLink? video;
  final NotebookApi? api;

  @override
  Widget build(BuildContext context) {
    void leave() => Navigator.of(context).maybePop();
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.mobile;
    return NotebookFullScreenKeys(
      onToggle: leave,
      child: Scaffold(
        backgroundColor: context.colors.background,
        appBar: ScreenAppBar(
          title: 'sb_nb_title'.tr.replaceAll('{subject}', subjectTitle),
          compact: true,
          actions: [
            NotebookFullScreenButton(onPressed: leave, exit: true, compact: phone),
            const SizedBox(width: AppSpace.xs),
          ],
        ),
        body: SafeArea(
          top: false,
          child: AppWidthBox(
            width: AppWidth.wide,
            child: NotebookWorkspace(
              courseId: courseId,
              subjectId: subjectId,
              lessonId: lessonId,
              video: video,
              api: api,
              allowSpread: true,
            ),
          ),
        ),
      ),
    );
  }
}

/// D-1961: a page opens on the pen — unless it holds typed lines and no ink (time stamps and frames do not count).
bool notebookPenFirst(NotePage p) {
  if (p.ink != null && !p.ink!.isEmpty) return true;
  return !p.blocks.any((b) => !b.isBlank && !b.isImage && notebookStampOf(b.text) == null);
}

// ═════════════════════════════════════════════════════════════════════════════
// The time stamp
// ═════════════════════════════════════════════════════════════════════════════

/// The mark a time stamp starts with.
const String kNotebookStampMark = '⏱';

final RegExp _stampRe = RegExp(r'^⏱\s*((?:\d+:)?\d{1,2}:\d{2})\s*(.*)$', dotAll: true);

/// "12:34" / "1:02:03" for [d].
String notebookStampTime(Duration d) {
  final h = d.inHours, m = d.inMinutes.remainder(60), s = d.inSeconds.remainder(60);
  String two(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '$m:${two(s)}';
}

/// The line that starts [text] with the time [d] ("⏱ 12:34 text").
String notebookStamped(Duration d, String text) {
  final rest = text.trimLeft();
  return '$kNotebookStampMark ${notebookStampTime(d)} $rest'.trimRight();
}

/// The time and the rest of a line that starts with a stamp, else null.
({Duration at, String label, String rest})? notebookStampOf(String text) {
  final m = _stampRe.firstMatch(text);
  if (m == null) return null;
  final parts = m.group(1)!.split(':').map(int.parse).toList();
  var secs = 0;
  for (final p in parts) {
    secs = secs * 60 + p;
  }
  return (at: Duration(seconds: secs), label: m.group(1)!, rest: m.group(2)!.trim());
}

/// Makes the time stamps below it seek the video.
class NotebookSeekScope extends InheritedWidget {
  const NotebookSeekScope({super.key, required this.seek, required super.child});

  final void Function(Duration at) seek;

  static NotebookSeekScope? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<NotebookSeekScope>();

  @override
  bool updateShouldNotify(NotebookSeekScope old) => false;
}

/// The "⏱ 12:34" chip at the start of a line; taps seek when a [NotebookSeekScope] is above.
class NotebookStampChip extends StatelessWidget {
  const NotebookStampChip({super.key, required this.at, required this.label});

  final Duration at;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = c.kit.live;
    final seek = NotebookSeekScope.maybeOf(context)?.seek;
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs / 2),
      decoration: BoxDecoration(
        color: tone.tint,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: tone.color.withValues(alpha: 0.5), width: AppBorder.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(seek == null ? Icons.schedule_rounded : Icons.play_arrow_rounded, size: AppIconSize.sm, color: tone.ink),
          const SizedBox(width: AppSpace.xxs),
          Text(
            label,
            textDirection: TextDirection.ltr,
            style: AppType.label(context).copyWith(
              color: tone.ink,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
    if (seek == null) return chip;
    return Semantics(
      button: true,
      label: 'nb_ws_jump'.tr.replaceAll('{time}', label),
      child: Tooltip(
        message: 'nb_ws_jump'.tr.replaceAll('{time}', label),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          onTap: () => seek(at),
          child: ExcludeSemantics(child: chip),
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// The workspace
// ═════════════════════════════════════════════════════════════════════════════

enum NotebookSaveState { saved, pending, saving, failed }

/// One open page: what is on it now and where its save stands.
class _Sheet {
  _Sheet(this.page, {this.pen = true}) : blocks = [...page.blocks], ink = page.ink;

  NotePage page;
  List<NoteBlock> blocks;
  NoteInk? ink;
  bool pen;
  NoteBlockKind kind = NoteBlockKind.paragraph;
  final line = TextEditingController();
  NotebookSaveState state = NotebookSaveState.saved;
  Timer? timer;
  bool saving = false, again = false;

  /// Tells a page apart across saves (a new page has no id until its first save).
  String get key => page.clientId.isNotEmpty ? page.clientId : 'id${page.id}';

  List<NoteBlock> get blocksWithLine {
    final text = line.text.trim();
    return text.isEmpty ? blocks : [...blocks, NoteBlock(kind, text)];
  }

  NotePage get current => page.copyWith(blocks: blocksWithLine, ink: ink, clearInk: ink == null);

  void dispose() {
    timer?.cancel();
    line.dispose();
  }
}

class NotebookWorkspace extends StatelessWidget {
  const NotebookWorkspace({
    super.key,
    required this.courseId,
    this.subjectId,
    this.lessonId,
    this.video,
    this.allowSpread = false,
    this.api,
    this.onFullScreen,
  });

  final int courseId;
  final int? subjectId;

  /// The lesson being watched: a new page is filed under it, and its latest page opens first.
  final int? lessonId;
  final NotebookVideoLink? video;

  /// Two pages side by side when the workspace is wide enough.
  final bool allowSpread;
  final NotebookApi? api;

  /// A "Full screen" button on the bar (and Ctrl+Shift+F): what is not saved yet is saved first.
  final VoidCallback? onFullScreen;

  @override
  Widget build(BuildContext context) => ParentComponent(
    featureKey: kNotebookFeatureKey,
    child: NotebookWorkspaceBody(
      courseId: courseId,
      subjectId: subjectId,
      lessonId: lessonId,
      video: video,
      allowSpread: allowSpread,
      api: api ?? NotebookApi(),
      onFullScreen: onFullScreen,
    ),
  );
}

class NotebookWorkspaceBody extends StatefulWidget {
  const NotebookWorkspaceBody({
    super.key,
    required this.courseId,
    this.subjectId,
    this.lessonId,
    this.video,
    this.allowSpread = false,
    required this.api,
    this.onFullScreen,
  });

  final int courseId;
  final int? subjectId, lessonId;
  final NotebookVideoLink? video;
  final bool allowSpread;
  final NotebookApi api;
  final VoidCallback? onFullScreen;

  @override
  State<NotebookWorkspaceBody> createState() => _NotebookWorkspaceBodyState();
}

class _NotebookWorkspaceBodyState extends State<NotebookWorkspaceBody> {
  List<NotePage> _pages = [];
  bool _loading = true, _off = false, _more = false, _loadingMore = false;
  Object? _error;

  final List<_Sheet> _open = [];
  int _active = 0;

  /// The other page of the spread (an index into [_open]).
  int? _partner;

  /// The page grid instead of the open pages.
  bool _grid = false;
  bool _spread = true;

  /// Which way the last tab change went (the page slides in from that side).
  int _turn = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    // what is not saved yet goes now: the student never presses Save
    for (final s in _open) {
      if (s.state != NotebookSaveState.saved) unawaited(_flush(s, quiet: true));
      s.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await NotebookApi.settled(); // a notebook that just closed may still be saving
      final r = await widget.api.pages(courseId: widget.courseId);
      if (!mounted) return;
      setState(() {
        _pages = r.items.where((p) => !p.deleted).toList();
        _more = r.hasMore;
        _loading = false;
        if (_open.isEmpty) _openFirst();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _off = notebookDisabled(e);
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _pages.isEmpty) return;
    setState(() => _loadingMore = true);
    try {
      final r = await widget.api.pages(courseId: widget.courseId, after: _pages.last);
      if (!mounted) return;
      setState(() {
        _pages = [..._pages, ...r.items.where((p) => !p.deleted)];
        _more = r.hasMore;
      });
    } catch (e) {
      showAppNotice(appErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  /// Beside a video: the lesson's latest page, else a new one titled with the lesson. On its own: the grid when
  /// there are pages, else a new page.
  void _openFirst() {
    final lesson = widget.lessonId;
    if (widget.video != null) {
      final mine = lesson == null ? null : _pages.where((p) => p.lessonId == lesson).firstOrNull;
      _open.add(mine != null ? _Sheet(mine, pen: _penFirst(mine)) : _Sheet(_newPage()));
      _active = 0;
      return;
    }
    if (_pages.isEmpty) {
      _open.add(_Sheet(_newPage()));
      _active = 0;
    } else {
      _grid = true;
    }
  }

  static bool _penFirst(NotePage p) => notebookPenFirst(p);

  NotePage _newPage() {
    final title = widget.video?.lessonTitle?.trim() ?? '';
    return NotePage(
      id: 0,
      clientId: newNoteClientId(),
      courseId: widget.courseId,
      subjectId: widget.subjectId,
      lessonId: widget.lessonId,
      title: title.length > 120 ? title.substring(0, 120) : title,
    );
  }

  // ── tabs ──────────────────────────────────────────────────────────────────

  void _select(int i) {
    if (i == _active && !_grid) return;
    setState(() {
      _turn = i >= _active ? 1 : -1;
      if (i != _active) _partner = _active;
      _active = i;
      _grid = false;
    });
  }

  void _openPage(NotePage p) {
    final at = _open.indexWhere((s) => s.page.id != 0 && s.page.id == p.id);
    if (at >= 0) return _select(at);
    setState(() {
      if (_open.length >= kNotebookMaxTabs) {
        final drop = _open.indexWhere((s) => s.state == NotebookSaveState.saved);
        if (drop >= 0) _close(drop, rebuild: false);
      }
      _open.add(_Sheet(p, pen: _penFirst(p)));
      _partner = _open.length > 1 ? _active.clamp(0, _open.length - 2) : null;
      _active = _open.length - 1;
      _turn = 1;
      _grid = false;
    });
  }

  void _newTab() => _openPage(_newPage());

  void _close(int i, {bool rebuild = true}) {
    final s = _open[i];
    if (s.state != NotebookSaveState.saved) unawaited(_flush(s, quiet: true));
    void apply() {
      _open.removeAt(i);
      s.timer?.cancel();
      // the controller may still be attached for this frame
      WidgetsBinding.instance.addPostFrameCallback((_) => s.line.dispose());
      if (_open.isEmpty) {
        _grid = true;
        _active = 0;
        _partner = null;
        return;
      }
      if (_active >= i && _active > 0) _active--;
      _active = _active.clamp(0, _open.length - 1);
      final p = _partner;
      _partner = p == null || p == i || _open.length < 2 ? null : (p > i ? p - 1 : p).clamp(0, _open.length - 1);
      if (_partner == _active) _partner = null;
    }

    rebuild ? setState(apply) : apply();
  }

  // ── saving ────────────────────────────────────────────────────────────────

  void _changed(_Sheet s) {
    s.timer?.cancel();
    if (s.current.isEmpty && s.page.id == 0) {
      s.state = NotebookSaveState.saved;
      return;
    }
    s.state = NotebookSaveState.pending;
    s.timer = Timer(kNotebookAutosave, () => _flush(s));
  }

  Future<void> _flush(_Sheet s, {bool quiet = false}) async {
    s.timer?.cancel();
    if (s.saving) {
      s.again = true;
      return;
    }
    final page = s.current;
    if (page.isEmpty && page.id == 0) {
      s.state = NotebookSaveState.saved;
      return;
    }
    s.saving = true;
    if (!quiet && mounted) setState(() => s.state = NotebookSaveState.saving);
    try {
      final saved = await widget.api.save(page);
      s.page = saved;
      final idle = !s.again;
      if (idle) s.state = NotebookSaveState.saved;
      if (mounted && !quiet) {
        setState(() => _pages = [saved, ..._pages.where((p) => p.id != saved.id)]);
      }
    } catch (e) {
      s.state = NotebookSaveState.failed;
      if (mounted && !quiet) setState(() {});
    } finally {
      s.saving = false;
      if (s.again) {
        s.again = false;
        if (mounted && !quiet) unawaited(_flush(s));
      }
    }
  }

  // ── page actions ──────────────────────────────────────────────────────────

  Future<void> _pageActions(NotePage p) async {
    await showAppSheet<void>(
      context,
      (ctx) => AppSheetContent(
        title: notebookCaption(p),
        children: [
          AppTile(
            icon: p.shared ? Icons.visibility_off_rounded : Icons.ios_share_rounded,
            title: (p.shared ? 'sb_nb_unshare' : 'sb_nb_share_teacher').tr,
            subtitle: p.shared ? 'sb_nb_shared'.tr : null,
            onTap: () {
              Navigator.of(ctx).pop();
              _share(p);
            },
          ),
          const SizedBox(height: AppSpace.xs),
          AppTile(
            icon: Icons.delete_outline_rounded,
            title: 'sb_nb_delete'.tr,
            onTap: () {
              Navigator.of(ctx).pop();
              _delete(p);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _share(NotePage p) async {
    try {
      final r = await widget.api.share(p.id, shared: !p.shared);
      if (!mounted) return;
      setState(() {
        _pages = [for (final x in _pages) x.id == r.id ? r : x];
        for (final s in _open) {
          if (s.page.id == r.id) s.page = s.page.copyWith(shared: r.shared, version: r.version);
        }
      });
      showAppNotice((r.shared ? 'sb_nb_shared' : 'sb_nb_unshared').tr);
    } catch (e) {
      showAppNotice(appErrorMessage(e), error: true);
    }
  }

  Future<void> _delete(NotePage p) async {
    if (!await appConfirm(context, message: 'sb_nb_delete_q'.tr, danger: true, confirmLabel: 'sb_nb_delete'.tr)) return;
    try {
      if (p.id != 0) await widget.api.delete(p.id);
      if (!mounted) return;
      setState(() {
        _pages = _pages.where((x) => x.id != p.id).toList();
        final at = _open.indexWhere((s) => s.page.clientId == p.clientId || (p.id != 0 && s.page.id == p.id));
        if (at >= 0) {
          _open[at].state = NotebookSaveState.saved; // nothing left to save
          _close(at, rebuild: false);
        }
      });
    } catch (e) {
      showAppNotice(appErrorMessage(e), error: true);
    }
  }

  // ── the video's time ──────────────────────────────────────────────────────

  void _stamp(_Sheet s) {
    final v = widget.video;
    if (v == null) return;
    final at = v.position();
    setState(() {
      if (s.pen) {
        s.blocks = [...s.blocks, NoteBlock(NoteBlockKind.paragraph, notebookStamped(at, ''))];
      } else {
        final text = notebookStampOf(s.line.text)?.rest ?? s.line.text;
        final next = '${notebookStamped(at, '')} ';
        s.line.value = TextEditingValue(
          text: next + text,
          selection: TextSelection.collapsed(offset: (next + text).length),
        );
      }
      _changed(s);
    });
  }

  /// The frame on screen pinned onto [s] (switched to the pen, where it is drawn).
  bool _capturing = false;

  Future<void> _capture(_Sheet s) async {
    final v = widget.video;
    final material = v?.materialId;
    if (v == null || material == null || _capturing) return;
    setState(() => _capturing = true);
    try {
      final f = await widget.api.captureFrame(materialId: material, at: v.position());
      if (!mounted) return;
      setState(() {
        if (s.line.text.trim().isNotEmpty) {
          s.blocks = s.blocksWithLine;
          s.line.clear();
        }
        s.blocks = [...s.blocks, f.block, NoteBlock(NoteBlockKind.paragraph, notebookStamped(Duration(seconds: f.at), ''))];
        s.ink = NoteBoard.pinFrame(s.ink, key: f.key);
        s.pen = true;
        _changed(s);
      });
      showAppNotice('nb_photo_pinned'.tr, icon: Icons.push_pin_outlined);
    } catch (e) {
      final x = ApiException.from(e);
      showAppNotice(x.statusCode == 429 ? 'nb_frame_busy'.tr : 'nb_frame_failed'.tr, error: true);
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  /// Saves every open page, then hands over to the full screen.
  Future<void> _fullScreen() async {
    final go = widget.onFullScreen;
    if (go == null) return;
    await Future.wait([
      for (final s in _open)
        if (s.state != NotebookSaveState.saved) _flush(s),
    ]);
    if (mounted) go();
  }

  // ── build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_off) return const SizedBox.shrink();
    final v = widget.video;
    final body = LayoutBuilder(
      builder: (context, box) {
        final spread = widget.allowSpread && _spread && box.maxWidth >= kNotebookSpreadMinWidth;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _bar(
              context,
              spreadAvailable: widget.allowSpread && box.maxWidth >= kNotebookSpreadMinWidth,
              spread: spread,
              width: box.maxWidth,
            ),
            Expanded(child: _content(context, spread: spread)),
          ],
        );
      },
    );
    final keyed = NotebookFullScreenKeys(onToggle: widget.onFullScreen == null ? null : _fullScreen, child: body);
    return v == null ? keyed : NotebookSeekScope(seek: v.seek, child: keyed);
  }

  Widget _content(BuildContext context, {required bool spread}) {
    if (_loading) {
      return const SingleChildScrollView(
        padding: EdgeInsets.all(AppSpace.md),
        child: NotebookPaper(child: AppListSkeleton(items: 4)),
      );
    }
    if (_error != null) return Center(child: AppErrorState(message: appErrorMessage(_error), onRetry: _load));
    if (_grid || _open.isEmpty) return _pageGrid(context);
    final a = _active.clamp(0, _open.length - 1);
    final p = _partner;
    final two = spread && p != null && p != a && p < _open.length;
    final current = _pane(context, _open[a], index: a, focus: true);
    final turn = AnimatedSwitcher(
      duration: AppMotion.of(context).slow,
      switchInCurve: AppMotion.curve,
      switchOutCurve: AppMotion.curve,
      // the page fills the pane (a typed page scrolls from the top, it does not float in the middle)
      layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [...previous, ?current]),
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: Offset(0.06 * _turn * (Directionality.of(context) == TextDirection.rtl ? -1 : 1), 0),
            end: Offset.zero,
          ).animate(anim),
          child: child,
        ),
      ),
      child: KeyedSubtree(key: ValueKey(_open[a].key), child: current),
    );
    if (!two) return turn;
    // the reading order of a book: the earlier tab on the reading-start side
    final first = p < a;
    final other = _pane(context, _open[p], index: p, focus: false);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: first ? other : turn),
        VerticalDivider(width: AppSpace.md, thickness: AppBorder.hairline, color: context.colors.kit.line),
        Expanded(child: first ? turn : other),
      ],
    );
  }

  /// One open page: the mode switch (and the video's time), then the editor. The pen page fills the pane (the board
  /// scrolls and zooms by itself); the typed page scrolls.
  Widget _pane(BuildContext context, _Sheet s, {required int index, required bool focus}) {
    final caption = notebookCaption(s.page);
    final v = widget.video;
    final modes = Row(
      children: [
        Expanded(
          child: AppTabs(
            expand: true,
            index: s.pen ? 0 : 1,
            items: [AppTabItem('sb_nb_mode_pen'.tr), AppTabItem('sb_nb_mode_type'.tr)],
            onChanged: (i) => setState(() {
              // the typed line in progress joins the page before the board takes over
              if (i == 0 && s.line.text.trim().isNotEmpty) {
                s.blocks = s.blocksWithLine;
                s.line.clear();
              }
              s.pen = i == 0;
            }),
          ),
        ),
        if (v?.materialId != null) ...[
          const SizedBox(width: AppSpace.xs),
          AppIconButton(
            key: const ValueKey('nb.capture'),
            icon: Icons.add_a_photo_outlined,
            tooltip: 'nb_photo_capture'.tr,
            busy: _capturing,
            onPressed: _capturing ? null : () => _capture(s),
          ),
        ],
        if (v != null) ...[
          const SizedBox(width: AppSpace.sm),
          // a phone has no room for the label beside the two modes: the icon alone, the label in its tooltip
          if (MediaQuery.sizeOf(context).width < 480)
            AppIconButton(
              key: const ValueKey('nb.stamp'),
              icon: Icons.timer_outlined,
              tooltip: 'nb_ws_stamp_tip'.tr,
              onPressed: () => _stamp(s),
            )
          else
            Tooltip(
              message: 'nb_ws_stamp_tip'.tr,
              child: AppChip(
                key: const ValueKey('nb.stamp'),
                label: 'nb_ws_stamp'.tr,
                icon: Icons.timer_outlined,
                onTap: () => _stamp(s),
              ),
            ),
        ],
      ],
    );
    final Widget pane;
    if (s.pen) {
      pane = Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            modes,
            const SizedBox(height: AppSpace.sm),
            Expanded(
              child: NotebookPenEditor(
                key: ValueKey('pen.${s.key}'),
                caption: caption,
                blocks: s.blocks,
                ink: s.ink,
                keyboard: focus ? null : false,
                onInk: (ink) => setState(() {
                  s.ink = ink;
                  _changed(s);
                }),
              ),
            ),
          ],
        ),
      );
    } else {
      pane = SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            modes,
            const SizedBox(height: AppSpace.md),
            NotebookTypedEditor(
              key: ValueKey('type.${s.key}'),
              caption: caption,
              blocks: s.blocks,
              controller: s.line,
              kind: s.kind,
              autofocus: focus && v == null,
              onKind: (k) => setState(() => s.kind = k),
              onLine: () => setState(() => _changed(s)),
              onBlocks: (b) => setState(() {
                s.blocks = b;
                _changed(s);
              }),
            ),
          ],
        ),
      );
    }
    if (focus) return pane;
    // the other page of the spread: a tap makes it the one being written
    return Listener(behavior: HitTestBehavior.translucent, onPointerDown: (_) => _select(index), child: pane);
  }

  // ── the bar: tabs, new page, all pages, spread, save state ───────────────

  Widget _bar(BuildContext context, {required bool spreadAvailable, required bool spread, required double width}) {
    final c = context.colors;
    final s = _open.isEmpty || _grid ? null : _open[_active.clamp(0, _open.length - 1)];
    return DecoratedBox(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.kit.line, width: AppBorder.hairline))),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.sm, AppSpace.xs, AppSpace.xs, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final (i, x) in _open.indexed)
                      _NotebookTab(
                        key: ValueKey('nb.tab.${x.key}'),
                        label: x.page.id == 0 && x.page.title.isEmpty ? 'nb_ws_new_page'.tr : notebookCaption(x.page),
                        selected: !_grid && i == _active,
                        paired: spread && !_grid && i == _partner,
                        unsaved: x.state != NotebookSaveState.saved,
                        onTap: () => _select(i),
                        onClose: () => _close(i),
                      ),
                  ],
                ),
              ),
            ),
            if (s != null) _SaveState(state: s.state, compact: MediaQuery.sizeOf(context).width < 480, onRetry: () => _flush(s)),
            AppIconButton(key: const ValueKey('nb.new'), icon: Icons.note_add_outlined, tooltip: 'nb_ws_new_page'.tr, onPressed: _newTab),
            AppIconButton(
              key: const ValueKey('nb.grid'),
              icon: _grid ? Icons.auto_stories_rounded : Icons.grid_view_rounded,
              tooltip: (_grid ? 'nb_ws_back_to_page' : 'nb_ws_all_pages').tr,
              onPressed: _grid && _open.isEmpty ? null : () => setState(() => _grid = !_grid),
            ),
            if (spreadAvailable && _open.length > 1 && !_grid)
              AppIconButton(
                key: const ValueKey('nb.spread'),
                icon: _spread ? Icons.article_outlined : Icons.menu_book_rounded,
                tooltip: (_spread ? 'nb_ws_single' : 'nb_ws_spread').tr,
                onPressed: () => setState(() {
                  _spread = !_spread;
                  _partner ??= _active == 0 ? 1 : _active - 1;
                }),
              ),
            if (widget.onFullScreen != null) ...[
              const SizedBox(width: AppSpace.xxs),
              NotebookFullScreenButton(onPressed: _fullScreen, compact: width < 480),
            ],
          ],
        ),
      ),
    );
  }

  // ── all pages ─────────────────────────────────────────────────────────────

  Widget _pageGrid(BuildContext context) {
    if (_pages.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.md),
          child: AppEmpty(
            icon: Icons.edit_note_rounded,
            title: 'sb_nb_empty_title'.tr,
            message: 'sb_nb_empty_msg'.tr,
            actionLabel: 'sb_nb_write_note'.tr,
            actionIcon: Icons.note_add_outlined,
            onAction: _newTab,
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        const gap = AppSpace.md;
        final cols = (box.maxWidth / 300).floor().clamp(1, 4);
        final w = (box.maxWidth - AppSpace.md * 2 - gap * (cols - 1)) / cols;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  SizedBox(width: w, child: _NewPageCard(onTap: _newTab)),
                  for (final (i, p) in _pages.indexed)
                    SizedBox(
                      width: w,
                      child: AppFlipIn(
                        index: i.clamp(0, 8),
                        group: 'notebook.grid',
                        child: _PageCard(
                          page: p,
                          open: _open.any((s) => s.page.id == p.id),
                          onTap: () => _openPage(p),
                          onMore: () => _pageActions(p),
                        ),
                      ),
                    ),
                ],
              ),
              if (_more) ...[
                const SizedBox(height: AppSpace.md),
                Align(
                  child: AppButton.ghost(
                    label: 'sb_nb_more'.tr,
                    icon: Icons.expand_more_rounded,
                    busy: _loadingMore,
                    onPressed: _loadMore,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// One tab: the page's caption on a paper-coloured tab, a dot while it is not saved, and a close cross.
class _NotebookTab extends StatelessWidget {
  const _NotebookTab({
    super.key,
    required this.label,
    required this.selected,
    required this.paired,
    required this.unsaved,
    required this.onTap,
    required this.onClose,
  });

  final String label;
  final bool selected, paired, unsaved;
  final VoidCallback onTap, onClose;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final paper = NotebookPaperColors.of(context);
    final area = AppAreaScope.of(context).tone;
    final on = selected || paired;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpace.xxs),
      child: Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: on ? paper.paper : c.kit.track,
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.control)),
            side: BorderSide(color: on ? paper.edge : c.kit.line, width: AppBorder.hairline),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.control)),
            child: AnimatedContainer(
              duration: AppMotion.of(context).fast,
              constraints: const BoxConstraints(minHeight: AppTouch.min, maxWidth: 220),
              padding: const EdgeInsetsDirectional.only(start: AppSpace.sm),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: selected ? area.color : Colors.transparent, width: AppBorder.focus)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.sticky_note_2_outlined, size: AppIconSize.sm, color: selected ? area.color : c.textLight),
                  const SizedBox(width: AppSpace.xs),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.label(context).copyWith(
                        color: on ? c.textDark : c.textLight,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (unsaved) ...[
                    const SizedBox(width: AppSpace.xs),
                    Container(
                      width: AppSpace.xs,
                      height: AppSpace.xs,
                      decoration: BoxDecoration(color: c.kit.accent(AppAccent.sun).color, shape: BoxShape.circle),
                    ),
                  ],
                  IconButton(
                    tooltip: 'nb_ws_close_tab'.tr,
                    onPressed: onClose,
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
                    icon: Icon(Icons.close_rounded, size: AppIconSize.sm, color: c.textLight),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "يحفظ…" / "محفوظ ✓" / "ما انحفظت، أعد المحاولة" for the page being written.
class _SaveState extends StatelessWidget {
  const _SaveState({required this.state, required this.onRetry, this.compact = false});

  final NotebookSaveState state;

  /// A phone: the icon alone (the words in its tooltip and for the screen reader), so the bar keeps its buttons.
  final bool compact;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (icon, key, color) = switch (state) {
      NotebookSaveState.saved => (Icons.cloud_done_outlined, 'nb_ws_saved', c.kit.ok.color),
      NotebookSaveState.pending || NotebookSaveState.saving => (Icons.cloud_upload_outlined, 'nb_ws_saving', c.textLight),
      NotebookSaveState.failed => (Icons.cloud_off_rounded, 'nb_ws_save_failed', c.kit.live.color),
    };
    final Widget row = compact
        ? Tooltip(message: key.tr, child: Icon(icon, size: AppIconSize.sm, color: color, semanticLabel: key.tr))
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: AppIconSize.sm, color: color),
              const SizedBox(width: AppSpace.xxs),
              Text(key.tr, style: AppType.meta(context).copyWith(color: color)),
            ],
          );
    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
      child: AnimatedSwitcher(duration: AppMotion.of(context).fast, child: KeyedSubtree(key: ValueKey(key), child: row)),
    );
    if (state != NotebookSaveState.failed) return Semantics(liveRegion: true, child: body);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppTouch.min),
      child: InkWell(borderRadius: BorderRadius.circular(AppRadius.pill), onTap: onRetry, child: Center(child: body)),
    );
  }
}

/// A page in the grid: the top of the page on its paper, faded at the bottom, and a "⋯" for share / delete.
class _PageCard extends StatelessWidget {
  const _PageCard({required this.page, required this.open, required this.onTap, required this.onMore});

  final NotePage page;
  final bool open;
  final VoidCallback onTap, onMore;

  static const double _height = 220;

  @override
  Widget build(BuildContext context) {
    final paper = NotebookPaperColors.of(context);
    final area = AppAreaScope.of(context).tone;
    return Semantics(
      button: true,
      label: notebookCaption(page),
      child: Stack(
        children: [
          SizedBox(
            height: _height,
            child: NotebookPaper(
              child: ClipRect(
                child: OverflowBox(
                  alignment: AlignmentDirectional.topStart,
                  maxHeight: double.infinity,
                  child: IgnorePointer(
                    child: NotebookPageView(page: page, caption: notebookCaption(page)),
                  ),
                ),
              ),
            ),
          ),
          // the bottom of a long page fades into the paper
          PositionedDirectional(
            start: 0,
            end: 0,
            bottom: 0,
            height: AppSpace.xxxl,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(AppRadius.card)),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [paper.paper.withValues(alpha: 0), paper.paper],
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.card),
                onTap: onTap,
                onLongPress: onMore,
                child: open
                    ? DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppRadius.card),
                          border: Border.all(color: area.color, width: AppBorder.strong),
                        ),
                      )
                    : null,
              ),
            ),
          ),
          PositionedDirectional(
            top: AppSpace.xxs,
            end: AppSpace.xxs,
            child: AppIconButton(icon: Icons.more_horiz_rounded, tooltip: 'nb_ws_page_actions'.tr, onPressed: onMore),
          ),
        ],
      ),
    );
  }
}

/// The first card of the grid: a dashed blank page with a plus.
class _NewPageCard extends StatelessWidget {
  const _NewPageCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final area = AppAreaScope.of(context).tone;
    return Semantics(
      button: true,
      child: Material(
        color: area.tint.withValues(alpha: 0.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: area.color.withValues(alpha: 0.5), width: AppBorder.strong),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.card),
          onTap: onTap,
          child: SizedBox(
            height: _PageCard._height,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppJelly(child: Icon(Icons.note_add_outlined, size: AppIconSize.xl, color: area.color)),
                  const SizedBox(height: AppSpace.sm),
                  Text('nb_ws_new_page'.tr, style: AppType.tileTitle(context).copyWith(color: c.textDark)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
