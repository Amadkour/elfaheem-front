// Grade Cam: the real screens around the controller.
//   GcCameraView      the scanning screen's body: the chrome over a preview, and the sheet for each problem (plain
//                     values + a controller, so a test pumps it with a box for the preview)
//   GcCameraScreen    opens the camera, builds the controller, keeps the screen awake, hands both to the view
//   GcSetupPage       (review) pick the sheet, map its columns; then the session's setup
//   GcCoversPage / GcCoverPage / GcFinishPage   the list, one cover, the end of the session
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/help/help_info_button.dart' show HelpInfoButton;
import 'package:flutter_education_app/features/exams/paper/scan/omr_camera.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'grade_cam_controller.dart';
import 'grade_cam_deps.dart';
import 'grade_cam_export.dart';
import 'grade_cam_frames.dart';
import 'grade_cam_rules.dart';
import 'grade_cam_session.dart';
import 'grade_cam_sheet.dart';
import 'ui/gc_camera_chrome.dart';
import 'ui/gc_common.dart';
import 'ui/gc_covers_list.dart';
import 'ui/gc_finish.dart';
import 'ui/gc_mapping.dart';
import 'ui/gc_problem_dialogs.dart';
import 'ui/gc_setup.dart';
import 'vision/capture_gate.dart' show GcGateHint;

/// The feature's kill-switch key (the same as grade_cam_entry.dart's; repeated so this file does not import it).
const String _featureKey = 'exam.grade_cam';

class _NoFrames implements GcFrameSource {
  const _NoFrames();
  @override
  Future<GcRawFrame?> next() async => null;
}

/// A controller for [session]: the sheet of a review session is read back from the session's blob.
Future<GcController> gcBuildController(GradeCamDeps deps, BuildContext context, GcSession session, {GcFrameSource? frames}) async {
  final actor = deps.user(context);
  GcSheetContext? ctx;
  if (session.mode == GcMode.review) ctx = GcSheetContext.fromState(await session.getBlob(kGcSheetBlob), session.sheetState);
  return GcController(
    session: session,
    frames: frames ?? const _NoFrames(),
    reader: deps.reader(),
    vision: deps.vision,
    feedback: deps.feedback(),
    actor: actor,
    sheet: ctx,
    sync: session.linked ? null : deps.sync(),
    gate: deps.gate(),
  );
}

// ============================================================================================== the seat sheet

/// The seat number typed by a person (entry: not sure enough; review: not readable or not in the sheet).
class GcSeatSheet extends StatefulWidget {
  const GcSeatSheet({super.key, this.seatText, this.crop, required this.onSubmit});
  final String? seatText;
  final Uint8List? crop;
  final ValueChanged<String> onSubmit;

  @override
  State<GcSeatSheet> createState() => _GcSeatSheetState();
}

class _GcSeatSheetState extends State<GcSeatSheet> {
  late final TextEditingController _text = TextEditingController(text: (widget.seatText ?? '').contains('?') ? '' : (widget.seatText ?? ''));

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final read = widget.seatText;
    return AppSheetContent(
      title: 'gc_screens_seat_number'.tr,
      tone: AppTone.warning,
      icon: Icons.pin_outlined,
      children: [
        GcCrop(widget.crop, label: 'gc_screens_seat_number_image'.tr),
        if (read != null && read.isNotEmpty) ...[
          AppSpace.gapXs,
          Text('${'gc_screens_read'.tr}: ${appDigits(read)}', style: AppType.meta(context).copyWith(color: c.textMedium)),
        ],
        AppSpace.gapSm,
        AppField(
          key: const ValueKey('gc.seat.field'),
          controller: _text,
          label: 'gc_screens_type_the_seat_number'.tr,
          keyboard: TextInputType.number,
          ltr: true,
          autofocus: true,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _submit(),
        ),
        AppSpace.gapSm,
        AppButton.primary(key: const ValueKey('gc.seat.confirm'), label: 'gc_screens_confirm'.tr, size: AppButtonSize.lg, expand: true, onPressed: _text.text.trim().isEmpty ? null : _submit),
      ],
    );
  }

  void _submit() {
    final v = _text.text.trim();
    if (v.isNotEmpty) widget.onSubmit(v);
  }
}

Future<String?> showGcSeatLook(BuildContext context, {String? seatText, Uint8List? crop, GcDiscardRequest? discard}) =>
    showAppSheet<String>(context, (ctx) => gcDiscardable(ctx, GcSeatSheet(seatText: seatText, crop: crop, onSubmit: (v) => Navigator.pop(ctx, v)), discard));

// ============================================================================================== the camera view

GcHint _hintOf(GcController c) {
  if (c.reading) return GcHint.reading;
  return switch (c.hint) {
    GcGateHint.moving => GcHint.moving,
    GcGateHint.blurry => GcHint.blurry,
    GcGateHint.glare => GcHint.glare,
    GcGateHint.noCover => GcHint.noCover,
    GcGateHint.sameCover => GcHint.sameCover,
    _ => GcHint.none,
  };
}

GcLastResult? _lastOf(GcSession s, GcCover? c) =>
    c == null ? null : GcLastResult(seq: c.seq, seat: c.seat, written: c.values?.written, coursework: c.values?.coursework, total: c.values?.total, status: c.status);

class GcCameraView extends StatefulWidget {
  const GcCameraView({
    super.key,
    required this.controller,
    required this.preview,
    this.torchAvailable = false,
    this.onTorch,
    this.onCovers,
    this.onOpenCover,
    this.onExit,
    this.banner,
  });

  final GcController controller;
  final Widget preview;

  /// Drawn under the counter (the phone link's state).
  final Widget? banner;
  final bool torchAvailable;
  final VoidCallback? onTorch, onCovers, onExit;

  /// Opens one cover (the last-result card; "open the earlier one" of a duplicate).
  final ValueChanged<String>? onOpenCover;

  @override
  State<GcCameraView> createState() => _GcCameraViewState();
}

class _GcCameraViewState extends State<GcCameraView> {
  bool _asking = false;

  /// The sheet was put away (back / tap outside / swipe): the cover stays pending and a bar offers to reopen it.
  bool _dismissed = false;

  GcController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _c.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) => _changed());
  }

  @override
  void didUpdateWidget(covariant GcCameraView old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    _c.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    final focus = _c.focusCoverId;
    if (focus != null) {
      _c.focusCoverId = null;
      widget.onOpenCover?.call(focus);
    }
    if (_c.pendingProblem == null) _dismissed = false;
    if (!_asking && !_dismissed && _c.pendingProblem != null) {
      _asking = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _drain());
    }
  }

  /// Shows one sheet after another until no problem is waiting.
  Future<void> _drain() async {
    try {
      while (mounted && !_dismissed && _c.pendingProblem != null) {
        if (!await _ask(_c.pendingProblem!)) break;
      }
    } finally {
      _asking = false;
      if (mounted) setState(() {});
    }
  }

  void _reopen() {
    setState(() => _dismissed = false);
    _changed();
  }

  /// Shows the sheet for [p]. False = stop asking (the sheet was put away: the cover stays pending).
  Future<bool> _ask(GcProblem p) async {
    final c = _c;
    final dis = GcDiscardRequest();
    GcResolution? r;
    switch (p.kind) {
      case GcProblemKind.seatLook:
        final v = await showGcSeatLook(context, seatText: p.seatText, crop: p.seatCrop, discard: dis);
        if (v != null) r = GcResolution.seat(v);
      case GcProblemKind.needsLook:
        final m = await showGcNeedsLook(
          context,
          halfMarks: c.setup.halfMarks,
          discard: dis,
          items: [for (final l in p.looks) GcLookItem(cell: l.cell, crop: l.crop, cands: l.cands, initial: l.initial, maxValue: l.maxValue)],
        );
        if (m != null) r = GcResolution.cells(m);
      case GcProblemKind.arithError:
        final ch = await showGcArithError(context, issues: p.issues, crops: p.issueCrops, discard: dis);
        if (ch != null) r = GcResolution(ch == GcArithChoice.misread ? GcChoice.misread : GcChoice.realError);
      case GcProblemKind.mismatch:
        final ch = await showGcMismatch(context, diff: p.diff!, crop: p.diffCrop, discard: dis);
        if (ch != null) {
          r = GcResolution(switch (ch) {
            GcMismatchChoice.useSheet => GcChoice.keepSheet,
            GcMismatchChoice.useCover => GcChoice.applyCover,
            GcMismatchChoice.misread => GcChoice.misread,
          });
        }
      case GcProblemKind.notInSheet:
        final ch = await showGcCodeNotFound(context, code: p.seatText ?? '', crop: p.seatCrop, suggestions: p.suggestions, discard: dis);
        if (ch != null) {
          r = switch (ch.action) {
            GcCodeAction.use => GcResolution.useCode(ch.code ?? ''),
            GcCodeAction.add => const GcResolution(GcChoice.addToSheet),
            GcCodeAction.ignore => const GcResolution(GcChoice.ignoreCover),
          };
        }
      case GcProblemKind.duplicate:
        final ch = await showGcDuplicate(context, seat: p.seatText ?? '', earlierSeq: p.earlierSeq ?? 0, discard: dis);
        if (ch != null) {
          r = GcResolution(switch (ch) {
            GcDuplicateChoice.openEarlier => GcChoice.openEarlier,
            GcDuplicateChoice.ignore => GcChoice.ignoreScan,
            GcDuplicateChoice.replace => GcChoice.replaceEarlier,
          });
        }
    }
    if (!mounted) return false;
    if (r != null) {
      await c.resolve(r);
      return true;
    }
    if (dis.requested) {
      // the person said the photo was wrong: only after a confirm is the scan dropped
      final ok = await appConfirm(context, message: 'gc_screens_discard_this_scan_you_will'.tr, danger: true, confirmLabel: 'gc_screens_discard'.tr);
      if (!mounted) return false;
      if (ok) {
        c.discard();
        return true;
      }
      return true; // kept: the sheet opens again
    }
    // back / tap outside / swipe: never a choice. The problem stays pending and the gate stays held.
    _dismissed = true;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final c = _c, s = c.session;
    final last = c.lastCover;
    final waiting = c.pendingProblem != null && _dismissed && !_asking;
    final chrome = GcCameraChrome(
      preview: widget.preview,
      subject: s.title.isEmpty ? gcModeLabel(s.mode) : s.title,
      covers: s.total,
      clean: s.clean + s.corrected,
      review: s.needingAttention,
      hint: _hintOf(c),
      last: _lastOf(s, last),
      acceptedTick: c.acceptedTick,
      paused: c.paused,
      torchAvailable: widget.torchAvailable,
      torchOn: c.torchOn,
      canUndo: c.canUndo,
      onPause: c.pause,
      onResume: c.resume,
      onTorch: widget.onTorch,
      onCovers: widget.onCovers,
      onCapture: () => unawaited(c.captureNow()),
      onUndo: c.undoLast,
      onOpenLast: last == null || widget.onOpenCover == null ? null : () => widget.onOpenCover!(last.id),
      onExit: widget.onExit,
      banner: widget.banner,
    );
    if (!waiting && !c.readerUnavailable) return chrome;
    return Stack(fit: StackFit.expand, children: [
      chrome,
      if (c.readerUnavailable)
        SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(padding: const EdgeInsetsDirectional.only(start: AppSpace.md, top: AppTouch.min + AppTouch.min + AppSpace.md, end: AppSpace.md), child: const GcReaderNotice()),
          ),
        ),
      if (waiting)
        SafeArea(child: Align(alignment: Alignment.topCenter, child: Padding(padding: const EdgeInsets.only(top: AppTouch.min + AppTouch.min + AppTouch.min + AppSpace.lg), child: GcWaitingBar(onTap: _reopen)))),
    ]);
  }
}

// ============================================================================================== the camera screen

String gcCameraIssueText(OmrCameraIssue i) => switch (i) {
      OmrCameraIssue.denied => 'gc_screens_camera_permission_was_refused_allow'.tr,
      OmrCameraIssue.blocked => 'gc_screens_the_camera_is_blocked_turn'.tr,
      OmrCameraIssue.noCamera => 'gc_screens_this_device_has_no_camera'.tr,
      OmrCameraIssue.unsupported => 'gc_screens_this_browser_cannot_use_the'.tr,
      OmrCameraIssue.failed => 'gc_screens_the_camera_could_not_start'.tr,
    };

class GcCameraScreen extends StatefulWidget {
  const GcCameraScreen({super.key, required this.session, required this.deps, this.banner, this.onRunning});
  final GcSession session;
  final GradeCamDeps deps;

  /// Drawn under the counter while scanning (the phone link's state, D-2866).
  final Widget? banner;

  /// True once the camera runs, false when the screen pauses or closes (the phone link reports «scanning»).
  final ValueChanged<bool>? onRunning;

  @override
  State<GcCameraScreen> createState() => _GcCameraScreenState();
}

class _GcCameraScreenState extends State<GcCameraScreen> with WidgetsBindingObserver {
  GcController? _ctrl;
  OmrCamera? _cam;
  OmrCameraIssue? _issue;
  bool _sheetLost = false;
  bool _awake = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    final deps = widget.deps;
    final cam = deps.camera();
    final ctrl = await gcBuildController(deps, context, widget.session, frames: deps.frames(cam));
    if (!mounted) {
      ctrl.dispose();
      unawaited(cam.dispose());
      return;
    }
    if (ctrl.mode == GcMode.review && ctrl.sheet == null) {
      setState(() {
        _ctrl = ctrl;
        _sheetLost = true;
      });
      return;
    }
    _ctrl = ctrl;
    try {
      await cam.open();
      _cam = cam;
      if (deps.keepAwake) {
        _awake = true;
        try {
          await WakelockPlus.enable();
        } catch (_) {}
      }
      if (!mounted) return;
      ctrl.start();
      widget.onRunning?.call(true);
    } on OmrCameraException catch (e) {
      _issue = e.issue;
      unawaited(cam.dispose());
    } catch (_) {
      _issue = OmrCameraIssue.failed;
      unawaited(cam.dispose());
    }
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _ctrl?.pause();
    if (_cam != null) widget.onRunning?.call(state == AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final c = _ctrl;
    c?.stop();
    unawaited(c?.syncNow());
    c?.dispose();
    unawaited(_cam?.dispose());
    if (_awake) {
      try {
        unawaited(WakelockPlus.disable());
      } catch (_) {}
    }
    super.dispose();
  }

  Future<void> _torch() async {
    final cam = _cam, c = _ctrl;
    if (cam == null || c == null) return;
    await cam.setTorch(!cam.torchOn);
    c.setTorchState(cam.torchOn);
  }

  void _covers() {
    final c = _ctrl;
    if (c == null) return;
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => GcCoversPage(controller: c, deps: widget.deps)));
  }

  void _openCover(String id) {
    final c = _ctrl;
    if (c == null) return;
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => GcCoverPage(controller: c, coverId: id)));
  }

  @override
  Widget build(BuildContext context) {
    final c = _ctrl;
    Widget body;
    if (_sheetLost) {
      body = AppEmpty(icon: Icons.table_chart_outlined, title: 'gc_screens_the_sheet_file_is_missing'.tr, message: 'gc_screens_start_a_new_session_and'.tr);
    } else if (_issue != null) {
      body = AppEmpty(
        icon: Icons.no_photography_outlined,
        title: 'gc_screens_the_camera_is_off'.tr,
        message: gcCameraIssueText(_issue!),
        actionLabel: 'gc_screens_try_again'.tr,
        onAction: () {
          setState(() => _issue = null);
          _init();
        },
      );
    } else if (c == null || _cam == null) {
      body = const AppListSkeleton();
    } else {
      body = GcCameraView(
        controller: c,
        preview: _cam!.preview(),
        torchAvailable: _cam!.canTorch,
        onTorch: _torch,
        onCovers: _covers,
        onOpenCover: _openCover,
        onExit: () => Navigator.of(context).maybePop(),
        banner: widget.banner,
      );
    }
    final showBar = _sheetLost || _issue != null || c == null || _cam == null;
    return BasePage(
      key: const ValueKey(_featureKey),
      enableFooterWidget: false,
      appBar: showBar ? AppHeader(title: gradeCamTitleOf(widget.session.mode)) : null,
      child: body,
    );
  }
}

String gradeCamTitleOf(GcMode m) => gcModeLabel(m);

// ============================================================================================== setup

class GcSetupPage extends StatefulWidget {
  const GcSetupPage({super.key, required this.mode, required this.deps});
  final GcMode mode;
  final GradeCamDeps deps;

  @override
  State<GcSetupPage> createState() => _GcSetupPageState();
}

class _GcSetupPageState extends State<GcSetupPage> {
  GcPickedFile? _file;
  GcSheet? _sheet;
  GcColumnMap? _map;
  bool _mapping = false, _busy = false;

  String _sheetError(GcSheetError e) => switch (e.code) {
        'empty' => 'gc_screens_the_file_is_empty'.tr,
        _ => 'gc_screens_the_file_could_not_be_2'.tr,
      };

  Future<void> _upload() async {
    final f = await widget.deps.pickSheet();
    if (f == null || !mounted) return;
    try {
      final sheet = gcReadSheet(f.bytes, fileName: f.name);
      setState(() {
        _file = f;
        _sheet = sheet;
        _mapping = true;
      });
    } on GcSheetError catch (e) {
      showAppNotice(_sheetError(e), error: true);
    } catch (_) {
      showAppNotice('gc_screens_the_file_could_not_be'.tr, error: true);
    }
  }

  Future<void> _create(GcSetup setup) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final user = widget.deps.user(context);
      final repo = await widget.deps.repo();
      final session = await repo.create(widget.mode, setup, user);
      session.actor = user;
      if (widget.mode == GcMode.review && _file != null && _sheet != null && _map != null) {
        await session.putBlob(kGcSheetBlob, _file!.bytes);
        session.setSheetState(GcSheetContext(sheet: _sheet!, map: _map!, fileName: _file!.name, bytes: _file!.bytes).toState());
      }
      await session.saved;
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => GcCameraScreen(session: session, deps: widget.deps)));
    } catch (_) {
      if (mounted) setState(() => _busy = false);
      showAppNotice('gc_screens_could_not_start_the_session'.tr, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final review = widget.mode == GcMode.review;
    Widget body;
    if (review && _mapping && _sheet != null) {
      final s = _sheet!;
      final guess = gcGuessColumns(s);
      final dups = guess.code == null ? <String>[] : gcDuplicateCodes(s, guess.code!).keys.toList();
      body = GcColumnMappingBody(
        headers: s.headers,
        previewRows: [for (final r in s.rows.take(3)) [for (final v in r) '${v ?? ''}']],
        guess: guess,
        duplicateCodes: dups,
        onConfirm: (m) => setState(() {
          _map = m;
          _mapping = false;
        }),
      );
    } else {
      body = GcSetupForm(
        mode: widget.mode,
        sheetName: review ? (_map == null ? null : _file?.name) : null,
        onUploadSheet: review ? _upload : null,
        onContinue: _create,
      );
    }
    return BasePage(
      key: const ValueKey(_featureKey),
      enableFooterWidget: false,
      appBar: AppHeader(title: 'gc_screens_set_up_the_session'.tr, actions: const [HelpInfoButton(pageId: 'exams.grade_cam')]),
      child: body,
    );
  }
}

// ============================================================================================== covers, one cover, finish

List<GcCoverItem> gcCoverItems(GcSession s) => [
      for (final c in s.covers.reversed)
        GcCoverItem(id: c.id, seq: c.seq, seat: c.seat, written: c.values?.written, coursework: c.values?.coursework, total: c.values?.total, status: c.status),
    ];

class GcCoversPage extends StatefulWidget {
  const GcCoversPage({super.key, this.controller, this.session, required this.deps});

  /// The live controller (from the camera screen) or, for a finished session opened from the home, just the [session].
  final GcController? controller;
  final GcSession? session;
  final GradeCamDeps deps;

  @override
  State<GcCoversPage> createState() => _GcCoversPageState();
}

class _GcCoversPageState extends State<GcCoversPage> {
  GcController? _c;
  bool _own = false;

  @override
  void initState() {
    super.initState();
    _c = widget.controller;
    if (_c == null) {
      _own = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final c = await gcBuildController(widget.deps, context, widget.session!);
        if (!mounted) {
          c.dispose();
          return;
        }
        setState(() => _c = c);
      });
    }
  }

  @override
  void dispose() {
    if (_own) _c?.dispose();
    super.dispose();
  }

  void _open(String id) {
    final c = _c;
    if (c == null) return;
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => GcCoverPage(controller: c, coverId: id)));
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return BasePage(
      key: const ValueKey(_featureKey),
      enableFooterWidget: false,
      appBar: AppHeader(
        title: 'gc_screens_covers'.tr,
        actions: [
          const HelpInfoButton(pageId: 'exams.grade_cam_review'),
          if (c != null)
            AppIconButton(
              key: const ValueKey('gc.covers.finish'),
              icon: Icons.flag_outlined,
              tooltip: 'gc_screens_finish_and_export'.tr,
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => GcFinishPage(controller: c, deps: widget.deps))),
            ),
        ],
      ),
      child: c == null
          ? const AppListSkeleton()
          : ListenableBuilder(
              listenable: c,
              builder: (context, _) => GcCoversListBody(covers: gcCoverItems(c.session), onOpen: (x) => _open(x.id)),
            ),
    );
  }
}

class GcCoverPage extends StatefulWidget {
  const GcCoverPage({super.key, required this.controller, required this.coverId});
  final GcController controller;
  final String coverId;

  @override
  State<GcCoverPage> createState() => _GcCoverPageState();
}

class _GcCoverPageState extends State<GcCoverPage> {
  Uint8List? _photo;
  final Map<String, Uint8List> _crops = {};

  GcSession get _s => widget.controller.session;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final c = _s.coverById(widget.coverId);
    if (c == null) return;
    await widget.controller.idle();
    final photo = c.photoKey == null ? null : await _s.getBlob(c.photoKey!);
    final crops = <String, Uint8List>{};
    for (final e in c.cropKeys.entries) {
      final b = await _s.getBlob(e.value);
      if (b != null) crops[e.key] = b;
    }
    if (!mounted) return;
    setState(() {
      _photo = photo;
      _crops
        ..clear()
        ..addAll(crops);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    return BasePage(
      key: const ValueKey(_featureKey),
      enableFooterWidget: false,
      appBar: AppHeader(title: 'gc_screens_cover'.tr, actions: const [HelpInfoButton(pageId: 'exams.grade_cam_review')]),
      child: ListenableBuilder(
        listenable: ctrl,
        builder: (context, _) {
          final c = _s.coverById(widget.coverId);
          if (c == null) return AppEmpty(icon: Icons.layers_clear_outlined, title: 'gc_screens_this_cover_is_gone'.tr);
          return GcCoverDetailBody(
            cover: GcCoverItem(id: c.id, seq: c.seq, seat: c.seat, written: c.values?.written, coursework: c.values?.coursework, total: c.values?.total, status: c.status),
            setup: _s.setup,
            values: c.values,
            photo: _photo,
            crops: _crops,
            audit: [for (final a in _s.audit) if (a.coverId == c.id) a],
            onEditCell: (cell, v) => ctrl.editCell(c.id, cell, v),
            onSetStatus: (st) => ctrl.setCoverStatus(c.id, st),
          );
        },
      ),
    );
  }
}

class GcFinishPage extends StatelessWidget {
  const GcFinishPage({super.key, required this.controller, required this.deps});
  final GcController controller;
  final GradeCamDeps deps;

  bool get _arabic => AppConfig.lang == 'ar';

  @override
  Widget build(BuildContext context) {
    final s = controller.session;
    return BasePage(
      key: const ValueKey(_featureKey),
      enableFooterWidget: false,
      appBar: AppHeader(title: 'gc_screens_finish'.tr, actions: const [HelpInfoButton(pageId: 'exams.grade_cam_review')]),
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final data = gcFinishData(s, controller.sheet, arabic: _arabic);
          return GcFinishBody(
            mode: s.mode,
            covers: s.total,
            clean: s.clean + s.corrected,
            review: s.needingAttention,
            changes: data.changes,
            coverErrors: data.coverErrors,
            neverScanned: data.neverScanned,
            onExportSheet: () async {
              if (s.mode == GcMode.entry) {
                await deps.save('${s.title.isEmpty ? 'grades' : s.title}.xlsx', gcEntryExportBytes(s, arabic: _arabic, statusLabel: gcStatusLabel));
              } else if (controller.sheet != null) {
                await deps.save(gcSheetExportName(s, controller.sheet!), gcSheetExportBytes(s, controller.sheet!));
              }
              s.recordExport('sheet');
            },
            onExportReport: () async {
              await deps.save('${s.title.isEmpty ? 'grades' : s.title}-report.xlsx', gcReportExportBytes(data, arabic: _arabic));
              s.recordExport('report');
            },
            onFinish: () async {
              await controller.finishSession();
              if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst || r.settings.name == '/gc_home');
            },
          );
        },
      ),
    );
  }
}
