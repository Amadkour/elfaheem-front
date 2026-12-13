// Grade Cam: the controller of one scanning session. No widgets: the camera frames, the reader, the store, the
// sounds, the clock and the server are all handed in, so every path below is unit-tested with fakes
// (test/exams/grade_cam_controller_test.dart).
//
// One cover, end to end (docs/grade-cam/PLAN.md §4–§5):
//   frame → gate (hint) → fires → register on the FULL frame → crop the cells → reader → seat → decide → duplicate →
//   (review) compare with the sheet → CLEAN: record + "نيو" + a light tick, and the gate waits for another cover
//                                    PROBLEM: the problem sound + a strong buzz, the gate is HELD, [pendingProblem]
//                                             says which sheet to show, [resolve] applies the person's choice.
// A cover is recorded ONCE, with its final state (so ONE undo takes it back); a cover waiting on a person lives only in
// memory (a killed app loses just that one, which is scanned again).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import 'grade_cam_api.dart';
import 'grade_cam_feedback.dart';
import 'grade_cam_frames.dart';
import 'grade_cam_reader.dart';
import 'grade_cam_rules.dart';
import 'grade_cam_session.dart';
import 'grade_cam_sheet.dart';
import 'vision/capture_gate.dart';
import 'vision/cell_crops.dart';
import 'vision/cover_template.dart';

// ------------------------------------------------------------------------------------------------ the sheet

/// The uploaded sheet of a review session, with its column map and an index code → row.
class GcSheetContext {
  GcSheetContext({required this.sheet, required this.map, required this.fileName, required this.bytes})
      : index = map.code == null ? <String, int>{} : gcCodeIndex(sheet, map.code!);

  final GcSheet sheet;
  final GcColumnMap map;
  final String fileName;
  final Uint8List bytes;

  /// Normalised code → data row index.
  final Map<String, int> index;

  int? colOf(GcMark m) => switch (m) {
        GcMark.written => map.written,
        GcMark.coursework => map.coursework,
        GcMark.total => map.total,
      };

  /// The raw sheet values of row [row] for the mapped mark columns (an unmapped mark is left out).
  Map<GcMark, Object?> marksOf(int row) {
    final r = sheet.rows[row];
    return {
      for (final m in GcMark.values)
        if (colOf(m) != null) m: colOf(m)! < r.length ? r[colOf(m)!] : null,
    };
  }

  /// The state kept in the session ([GcSession.sheetState]) next to the sheet's bytes (blob [kGcSheetBlob]).
  Map<String, dynamic> toState() => {'file': fileName, 'map': gcColumnMapToJson(map), 'edits': <dynamic>[]};

  static GcSheetContext? fromState(Uint8List? bytes, Map<String, dynamic>? state) {
    if (bytes == null || state == null || state['map'] == null) return null;
    try {
      final name = '${state['file'] ?? ''}';
      return GcSheetContext(
        sheet: gcReadSheet(bytes, fileName: name),
        map: gcColumnMapFromJson((state['map'] as Map).cast<String, dynamic>()),
        fileName: name,
        bytes: bytes,
      );
    } catch (_) {
      return null;
    }
  }
}

Map<String, dynamic> gcColumnMapToJson(GcColumnMap m) => {'code': m.code, 'written': m.written, 'coursework': m.coursework, 'total': m.total, 'name': m.name};

GcColumnMap gcColumnMapFromJson(Map<String, dynamic> j) => GcColumnMap(
      code: (j['code'] as num?)?.toInt(),
      written: (j['written'] as num?)?.toInt(),
      coursework: (j['coursework'] as num?)?.toInt(),
      total: (j['total'] as num?)?.toInt(),
      name: (j['name'] as num?)?.toInt(),
    );

/// The blob key of the uploaded sheet inside the session.
const String kGcSheetBlob = 'sheet.bin';

// ------------------------------------------------------------------------------------------------ problems

enum GcProblemKind {
  /// The seat number must be read by a person (entry: not sure enough; review: unreadable / not typed yet).
  seatLook,

  /// One or more cells must be read by a person.
  needsLook,

  /// The cover's own arithmetic does not add up.
  arithError,

  /// Review: a mark differs from the sheet.
  mismatch,

  /// Review: the seat number is not in the sheet.
  notInSheet,

  /// This seat number was already scanned.
  duplicate,
}

/// One cell the person is asked about.
class GcLookCell {
  const GcLookCell({required this.cell, this.crop, this.cands = const [], this.initial, this.maxValue});
  final GcCell cell;
  final Uint8List? crop;
  final List<GcCand> cands;
  final num? initial;
  final num? maxValue;
}

/// What the screen shows. Only the fields of [kind] are set.
class GcProblem {
  const GcProblem(
    this.kind, {
    this.looks = const [],
    this.issues = const [],
    this.issueCrops = const [],
    this.cells = const [],
    this.diff,
    this.diffCrop,
    this.seatText,
    this.seatCrop,
    this.suggestions = const [],
    this.earlierSeq,
    this.earlierCoverId,
  });

  final GcProblemKind kind;
  final List<GcLookCell> looks;
  final List<GcArithIssue> issues;
  final List<Uint8List> issueCrops;

  /// The cells behind [issues] (what "misread" asks about).
  final List<GcCell> cells;
  final GcMarkDiff? diff;
  final Uint8List? diffCrop;

  /// The seat number as read ('?' for a digit it could not read), the crop of the seat band, "did you mean" codes.
  final String? seatText;
  final Uint8List? seatCrop;
  final List<String> suggestions;
  final int? earlierSeq;
  final String? earlierCoverId;
}

enum GcChoice {
  /// typed cells (needsLook): [GcResolution.cells]
  typedCells,

  /// typed seat number: [GcResolution.text]
  typedSeat,

  /// arithmetic: the digits were misread / it really is wrong on the cover. A mismatch's "the reading is wrong" is
  /// [misread] too.
  misread,
  realError,

  /// mismatch: keep the sheet's value / apply the cover's
  keepSheet,
  applyCover,

  /// not in sheet: a suggestion (or the typed code), add as a new row, ignore the cover
  useCode,
  addToSheet,
  ignoreCover,

  /// duplicate
  openEarlier,
  ignoreScan,
  replaceEarlier,
}

class GcResolution {
  const GcResolution(this.choice, {this.cells = const {}, this.text});
  final GcChoice choice;
  final Map<GcCell, num?> cells;
  final String? text;

  GcResolution.cells(Map<GcCell, num?> c) : this(GcChoice.typedCells, cells: c);
  GcResolution.seat(String s) : this(GcChoice.typedSeat, text: s);
  GcResolution.useCode(String code) : this(GcChoice.useCode, text: code);
}

// ------------------------------------------------------------------------------------------------ the work in flight

enum _SeatMode { normal, add, ignore }

class _Work {
  _Work(this.frame, this.crops, this.reading, this.watch);
  final GcRawFrame frame;
  final Map<GcCellKey, GcCrop> crops;
  final GcCoverReading reading;
  final Stopwatch watch;

  late GcDecision decision;

  /// The values a person starts from: the consistent reading, else every cell's top-1.
  late GcValues base;
  GcValues? values;
  Map<GcCell, GcCellRead> reads = {};

  String? seat;
  bool seatConfirmed = false, seatFromPerson = false;
  int? sheetRow;
  _SeatMode seatMode = _SeatMode.normal;

  bool dupHandled = false;
  String? replaces;
  bool typedFix = false, coverError = false, problemRaised = false;
  List<GcArithIssue> arithIssues = const [];
  final Map<GcMark, GcChoice> markChoice = {};
  final Map<GcMark, GcMarkDiff> markDiff = {};
  int? ms;
  final Map<GcCellKey, Uint8List> png = {};
}

// ------------------------------------------------------------------------------------------------ the controller

class GcController extends ChangeNotifier {
  GcController({
    required this.session,
    required this.frames,
    required this.reader,
    required this.vision,
    required this.feedback,
    required this.actor,
    this.sheet,
    this.sync,
    GcCaptureGate? gate,
    this.interval = const Duration(milliseconds: 120),
    this.syncDebounce = const Duration(seconds: 5),
    this.syncRetry = const Duration(seconds: 30),
    DateTime Function()? clock,
  })  : gate = gate ?? GcCaptureGate(),
        _clock = clock ?? DateTime.now {
    session.actor = actor;
  }

  final GcSession session;
  final GcFrameSource frames;
  final GcCellReader reader;
  final GcVision vision;
  final GcFeedback feedback;
  final GcUser actor;
  final GcSheetContext? sheet;
  final GcSync? sync;
  final GcCaptureGate gate;
  final Duration interval, syncDebounce, syncRetry;
  final DateTime Function() _clock;

  GcSetup get setup => session.setup;
  GcMode get mode => session.mode;

  // ---- what the screen reads ----
  GcGateHint hint = GcGateHint.noCover;

  /// True while a captured cover is being read.
  bool reading = false;
  GcProblem? pendingProblem;
  GcCover? lastCover;

  /// Goes up by one for every cover accepted without a person.
  int acceptedTick = 0;
  bool get paused => _paused;
  bool get torchOn => _torch;

  /// A cover id the screen should open (the person chose "open the earlier one"); the screen clears it.
  String? focusCoverId;

  /// Milliseconds from the capture to the decision, per cover, and their rolling mean (the last 20).
  final List<int> timings = [];
  int? get lastMs => timings.isEmpty ? null : timings.last;
  int? get meanMs {
    if (timings.isEmpty) return null;
    final n = timings.length > 20 ? timings.sublist(timings.length - 20) : timings;
    return (n.reduce((a, b) => a + b) / n.length).round();
  }

  /// For a debug line on the screen.
  String get timingLine => timings.isEmpty ? '' : 'last $lastMs ms · mean $meanMs ms · ${timings.length} covers';

  bool get canUndo => _actions.isNotEmpty;

  // ---- internals ----
  bool _paused = false, _torch = false, _running = false, _busy = false, _disposed = false, _loaded = false;
  _Work? _work;
  final List<int> _actions = [];
  final List<Future<void>> _media = [];
  Timer? _syncTimer;
  bool _syncing = false;
  int _syncedVersion = -1;
  int _stampSeq = 0;

  /// True once the reader was loaded and cannot run on this device: the screen says so and every cover is typed by hand.
  bool get readerUnavailable => _readerUnavailable;
  bool _readerUnavailable = false;

  /// Loads the reader and the sounds. Safe to call twice.
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    await Future.wait([reader.load(), feedback.load()]);
    _readerUnavailable = !reader.available;
    if (_readerUnavailable && !_disposed) notifyListeners();
  }

  // ---------------------------------------------------------------- the loop

  /// Runs the frame loop until [stop] / [dispose].
  void start() {
    if (_running || _disposed) return;
    _running = true;
    unawaited(_loop());
  }

  void stop() => _running = false;

  Future<void> _loop() async {
    await load();
    while (_running && !_disposed) {
      if (!_paused && pendingProblem == null && !_busy) {
        try {
          await pump();
        } catch (_) {
          // a bad frame never stops the loop
        }
      }
      await Future<void>.delayed(interval);
    }
  }

  /// One tick: grab a frame, ask the gate, process the cover when the gate fires. Public so tests drive it.
  Future<void> pump() async {
    if (_busy || _paused || pendingProblem != null || _disposed) return;
    _busy = true;
    try {
      final f = await frames.next();
      if (f == null) return;
      final d = gate.push(f.small);
      _setHint(d.hint);
      if (d.fire) await processFrame(f);
    } finally {
      _busy = false;
    }
  }

  void _setHint(GcGateHint h) {
    if (h == hint) return;
    hint = h;
    if (!_disposed) notifyListeners();
  }

  /// The shutter button: the cover in view is read now, whatever the gate thinks.
  Future<void> captureNow() async {
    if (_busy || _paused || pendingProblem != null || _disposed) return;
    _busy = true;
    try {
      final f = await frames.next();
      if (f == null) return;
      gate.fireNow();
      await processFrame(f);
    } finally {
      _busy = false;
    }
  }

  /// Reads and decides one captured frame. A clean cover is recorded; anything else becomes [pendingProblem].
  Future<void> processFrame(GcRawFrame f) async {
    await load();
    final watch = Stopwatch()..start();
    reading = true;
    notifyListeners();
    try {
      final GcVisionResult v;
      final vis = vision, rgbaDecode = f.decodeFullRgba;
      GcRgba? rgba;
      if (vis is GcRgbaVision && rgbaDecode != null) rgba = await rgbaDecode();
      if (rgba != null) {
        v = await (vis as GcRgbaVision).processRgba(rgba);
      } else {
        final full = await f.decodeFull();
        if (full == null) return _notRead();
        v = await vis.process(full);
      }
      final crops = v.crops;
      if (crops == null) return _notRead();
      final r = await reader.read(crops, setup);
      final w = _Work(f, crops, r, watch)..reads = r.cells;
      w.decision = gcDecide(setup, w.reads);
      w.base = w.decision.values ?? w.decision.topValues;
      w.seat = r.seat?.text;
      _work = w;
      await _advance(w);
    } finally {
      reading = false;
      if (!_disposed) notifyListeners();
    }
  }

  void _notRead() {
    // nothing was recorded: the same cover may be captured again
    gate.rearm();
    _setHint(GcGateHint.noCover);
  }

  void pause() {
    if (_paused) return;
    _paused = true;
    gate.pause();
    unawaited(syncNow());
    notifyListeners();
  }

  void resume() {
    if (!_paused) return;
    _paused = false;
    gate.resume();
    notifyListeners();
  }

  /// Remembers the torch state for the chrome (the camera itself is switched by the screen).
  void setTorchState(bool on) {
    _torch = on;
    notifyListeners();
  }

  // ---------------------------------------------------------------- the steps

  Future<void> _advance(_Work w) async {
    // 1. the seat number
    if (!w.seatConfirmed) {
      final p = _seatStep(w);
      if (p != null) return _raise(w, p);
    }
    if (w.seatMode == _SeatMode.ignore) return _finish(w, GcCoverStatus.ignored, reason: 'not_in_sheet');

    // 2. a cover already scanned
    if (!w.dupHandled && w.seat != null && session.isDuplicateSeat(w.seat!)) {
      final earlier = session.coverForSeat(w.seat!)!;
      return _raise(w, GcProblem(GcProblemKind.duplicate, seatText: w.seat, earlierSeq: earlier.seq, earlierCoverId: earlier.id));
    }

    // 3. the values
    if (w.values == null && !w.coverError) {
      final d = w.decision;
      switch (d.outcome) {
        case GcOutcome.clean:
          w.values = d.values;
        case GcOutcome.needsLook:
          return _raise(w, GcProblem(GcProblemKind.needsLook, looks: _looksFor(w, [for (final l in d.looks) l.cell])));
        case GcOutcome.arithError:
          w.arithIssues = d.issues;
          return _raise(w, _arithProblem(w));
      }
    }
    if (w.coverError) return _finish(w, GcCoverStatus.coverError, reason: _arithReason(w));

    // 4. review: the marks against the sheet row
    final ctx = sheet;
    if (mode == GcMode.review && w.seatMode == _SeatMode.normal && w.sheetRow != null && ctx != null) {
      final diffs = gcCompareWithSheet(w.values!, ctx.marksOf(w.sheetRow!)).where((d) => !w.markChoice.containsKey(d.mark)).toList();
      if (diffs.isNotEmpty) {
        w.markDiff[diffs.first.mark] = diffs.first;
        return _raise(w, GcProblem(GcProblemKind.mismatch, diff: diffs.first));
      }
    }

    // 5. done
    return _finish(w, _finalStatus(w));
  }

  GcCoverStatus _finalStatus(_Work w) {
    if (w.seatMode == _SeatMode.ignore) return GcCoverStatus.ignored;
    if (w.coverError) return GcCoverStatus.coverError;
    if (w.markChoice.values.contains(GcChoice.keepSheet)) return GcCoverStatus.needsCorrection;
    if (w.seatMode == _SeatMode.add) return GcCoverStatus.added;
    if (w.markChoice.values.contains(GcChoice.applyCover) || w.typedFix || w.seatFromPerson) return GcCoverStatus.corrected;
    return GcCoverStatus.clean;
  }

  /// The seat step: null when the seat is settled (and [_Work.seatConfirmed] is set), else the problem to ask.
  GcProblem? _seatStep(_Work w) {
    final read = w.reading.seat;
    if (mode == GcMode.entry) {
      if (w.seatFromPerson) {
        w.seatConfirmed = w.seat != null && w.seat!.isNotEmpty;
        return w.seatConfirmed ? null : GcProblem(GcProblemKind.seatLook, seatText: w.seat);
      }
      if (read != null && gcSeatAccepted(read)) {
        w.seat = read.text;
        w.seatConfirmed = true;
        return null;
      }
      return GcProblem(GcProblemKind.seatLook, seatText: read?.text);
    }
    // review
    final ctx = sheet;
    final codes = ctx == null ? <String>{} : ctx.index.keys.toSet();
    if (!w.seatFromPerson && read != null) {
      final m = gcSeatInSheet(read, codes);
      if (m != null) {
        w.seat = m;
        w.sheetRow = ctx!.index[m];
        w.seatConfirmed = true;
        return null;
      }
    }
    final text = w.seatFromPerson ? gcNormCode(w.seat ?? '') : (read?.text ?? '');
    final complete = text.isNotEmpty && !text.contains('?');
    if (complete) {
      final res = gcMatchCode(text, codes);
      if (res.match == GcCodeMatch.exact && w.seatFromPerson) {
        w.seat = text;
        w.sheetRow = ctx!.index[text];
        w.seatConfirmed = true;
        return null;
      }
      // read sure enough to say "this code is not in the sheet"; a doubtful reading goes to a person first
      if (res.match == GcCodeMatch.notFound && (w.seatFromPerson || (read != null && read.minP >= 0.90))) {
        w.seat = text;
        return GcProblem(GcProblemKind.notInSheet, seatText: text, suggestions: res.suggestions);
      }
    }
    return GcProblem(GcProblemKind.seatLook, seatText: read?.text);
  }

  GcProblem _arithProblem(_Work w) => GcProblem(GcProblemKind.arithError, issues: w.arithIssues, cells: _issueCells(w.arithIssues, w.base));

  String _arithReason(_Work w) => 'arith:${[for (final i in w.arithIssues) i.check.name].join(',')}';

  List<GcCell> _issueCells(List<GcArithIssue> issues, GcValues v) {
    final out = <GcCell>{};
    for (final i in issues) {
      switch (i.check) {
        case GcCheck.sumQuestions:
          out.addAll([for (var q = 0; q < setup.questions; q++) GcCell(GcField.question, q), const GcCell(GcField.written)]);
        case GcCheck.total:
          out.addAll([const GcCell(GcField.written), const GcCell(GcField.coursework), if (setup.practical) const GcCell(GcField.practical), const GcCell(GcField.totalTable)]);
        case GcCheck.boxTotal:
          out.addAll(const [GcCell(GcField.totalTable), GcCell(GcField.totalBox)]);
        case GcCheck.overMax:
          for (final c in gcCells(setup)) {
            final x = v.valueOf(c);
            if (x != null && !gcPossible(setup, c, x)) out.add(c);
          }
      }
    }
    return [for (final c in gcCells(setup)) if (out.contains(c)) c];
  }

  num _maxOfCell(GcCell c) => switch (c.field) {
        GcField.question => setup.maxOfQuestion(c.index),
        GcField.written => setup.writtenMax,
        GcField.coursework => setup.courseworkMax,
        GcField.practical => setup.practicalMax,
        GcField.totalTable || GcField.totalBox => setup.totalMax,
      };

  List<GcLookCell> _looksFor(_Work w, List<GcCell> cells) => [
        for (final c in cells)
          GcLookCell(cell: c, cands: gcMergeRead(w.reads[c] ?? const GcCellRead([])).cands, initial: w.base.valueOf(c), maxValue: _maxOfCell(c)),
      ];

  GcCellKey _markKey(GcMark m) => switch (m) {
        GcMark.written => GcCellKey.written,
        GcMark.coursework => GcCellKey.coursework,
        GcMark.total => GcCellKey.totalTable,
      };

  GcCell _markCell(GcMark m) => switch (m) {
        GcMark.written => const GcCell(GcField.written),
        GcMark.coursework => const GcCell(GcField.coursework),
        GcMark.total => const GcCell(GcField.totalTable),
      };

  GcCellKey _cellKey(GcCell c) => GcCellKey.fromKey(c.key) ?? GcCellKey.written;

  Future<Uint8List?> _png(_Work w, GcCellKey key) async {
    final cached = w.png[key];
    if (cached != null) return cached;
    final c = w.crops[key];
    if (c == null) return null;
    try {
      final b = Uint8List.fromList(img.encodePng(c.image.toImage()));
      w.png[key] = b;
      return b;
    } catch (_) {
      return null;
    }
  }

  Future<void> _raise(_Work w, GcProblem p) async {
    _decided(w);
    w.problemRaised = true;
    var q = p;
    switch (p.kind) {
      case GcProblemKind.needsLook:
        q = GcProblem(p.kind, looks: [
          for (final l in p.looks) GcLookCell(cell: l.cell, crop: await _png(w, _cellKey(l.cell)), cands: l.cands, initial: l.initial, maxValue: l.maxValue),
        ]);
      case GcProblemKind.arithError:
        q = GcProblem(p.kind, issues: p.issues, cells: p.cells, issueCrops: [
          for (final c in p.cells) ?await _png(w, _cellKey(c)),
        ]);
      case GcProblemKind.seatLook || GcProblemKind.notInSheet || GcProblemKind.duplicate:
        q = GcProblem(p.kind, seatText: p.seatText, seatCrop: await _png(w, GcCellKey.seat), suggestions: p.suggestions, earlierSeq: p.earlierSeq, earlierCoverId: p.earlierCoverId);
      case GcProblemKind.mismatch:
        q = GcProblem(p.kind, diff: p.diff, diffCrop: await _png(w, _markKey(p.diff!.mark)));
    }
    pendingProblem = q;
    feedback.problem();
    notifyListeners();
  }

  void _decided(_Work w) {
    if (w.ms != null) return;
    w.watch.stop();
    w.ms = w.watch.elapsedMilliseconds;
    timings.add(w.ms!);
  }

  // ---------------------------------------------------------------- the person's answer

  /// Applies [r] to the problem on screen and goes on with the cover.
  Future<void> resolve(GcResolution r) async {
    final w = _work, p = pendingProblem;
    if (w == null || p == null) return;
    pendingProblem = null;
    notifyListeners();
    switch (r.choice) {
      case GcChoice.typedCells:
        var v = w.base;
        for (final e in r.cells.entries) {
          v = v.withCell(e.key, e.value);
        }
        w.base = v;
        w.typedFix = true;
        final issues = gcCheckValues(setup, v);
        if (issues.isEmpty) {
          w.values = v;
        } else {
          w.values = null;
          w.arithIssues = issues;
          return _raise(w, _arithProblem(w));
        }
      case GcChoice.typedSeat:
        w.seat = gcNormCode(r.text ?? '');
        w.seatFromPerson = true;
      case GcChoice.useCode:
        w.seat = gcNormCode(r.text ?? '');
        w.seatFromPerson = true;
        w.seatConfirmed = true;
        w.sheetRow = sheet?.index[w.seat];
      case GcChoice.addToSheet:
        w.seatMode = _SeatMode.add;
        w.seatConfirmed = true;
      case GcChoice.ignoreCover:
        w.seatMode = _SeatMode.ignore;
        w.seatConfirmed = true;
      case GcChoice.misread:
        if (p.kind == GcProblemKind.arithError) {
          w.values = null;
          return _raise(w, GcProblem(GcProblemKind.needsLook, looks: _looksFor(w, p.cells)));
        }
        if (p.kind == GcProblemKind.mismatch) {
          return _raise(w, GcProblem(GcProblemKind.needsLook, looks: _looksFor(w, [_markCell(p.diff!.mark)])));
        }
      case GcChoice.realError:
        w.coverError = true;
        w.values = w.base;
      case GcChoice.keepSheet:
        w.markChoice[p.diff!.mark] = GcChoice.keepSheet;
      case GcChoice.applyCover:
        w.markChoice[p.diff!.mark] = GcChoice.applyCover;
      case GcChoice.openEarlier:
        focusCoverId = p.earlierCoverId;
        _release(w);
        return;
      case GcChoice.ignoreScan:
        w.seatConfirmed = true;
        w.dupHandled = true;
        return _finish(w, GcCoverStatus.ignored, reason: 'duplicate_scan');
      case GcChoice.replaceEarlier:
        w.dupHandled = true;
        w.replaces = p.earlierCoverId;
    }
    await _advance(w);
  }

  /// The person explicitly chose "Discard this scan" (after a confirm): the held cover is dropped and may be captured
  /// again. A sheet that is only put away (back / tap outside) must NOT call this: the problem stays pending.
  void discard() {
    final w = _work;
    pendingProblem = null;
    _work = null;
    if (w != null) gate.rearm();
    notifyListeners();
  }

  void _release(_Work w) {
    if (identical(_work, w)) _work = null;
    pendingProblem = null;
    notifyListeners();
  }

  // ---------------------------------------------------------------- recording

  String _stamp() => '${_clock().toUtc().microsecondsSinceEpoch.toRadixString(36)}${(++_stampSeq).toRadixString(36)}';

  num? _markValue(GcValues v, GcMark m) => switch (m) {
        GcMark.written => v.written,
        GcMark.coursework => v.coursework ?? 0,
        GcMark.total => v.total,
      };

  Future<void> _finish(_Work w, GcCoverStatus status, {String? reason}) async {
    _decided(w);
    final stamp = _stamp();
    final photoKey = 'photo-$stamp';
    final cropKeys = {for (final k in w.crops.keys) k.key: 'crop-$stamp-${k.key}'};
    var ops = 0;
    if (w.replaces != null && session.coverById(w.replaces!) != null) {
      session.setStatus(w.replaces!, GcCoverStatus.ignored, reason: 'replaced');
      ops++;
    }
    final values = w.values ?? w.base;
    final note = [?reason, if (w.ms != null) 'ms=${w.ms}'].join(' ');
    final c = session.addCover(
      seat: w.seat,
      values: values,
      status: status,
      reason: note.isEmpty ? null : note,
      photoKey: photoKey,
      cropKeys: cropKeys,
      sheetRow: w.sheetRow,
      decidedBy: w.problemRaised ? actor.id : null,
    );
    ops++;
    final ctx = sheet;
    if (ctx != null && mode == GcMode.review) {
      final at = _clock().toUtc().toIso8601String();
      if (w.seatMode == _SeatMode.add) {
        session.attachSheetEdit({
          'cover': c.id,
          'code': w.seat,
          'field': 'new_row',
          'row': null,
          'cols': {
            for (final m in GcMark.values)
              if (ctx.colOf(m) != null) '${ctx.colOf(m)}': _markValue(values, m),
          },
          'by': actor.name,
          'at': at,
          'reason': 'not_in_sheet',
        });
        session.setStatus(c.id, status, action: 'add_to_sheet');
        ops += 2;
      }
      var applied = false;
      for (final e in w.markChoice.entries) {
        final col = ctx.colOf(e.key);
        if (e.value != GcChoice.applyCover || w.sheetRow == null || col == null) continue;
        session.attachSheetEdit({
          'cover': c.id,
          'code': w.seat,
          'field': e.key.name,
          'row': w.sheetRow,
          'col': col,
          'value': _markValue(values, e.key),
          'old': w.markDiff[e.key]?.sheet,
          'by': actor.name,
          'at': at,
          'reason': 'apply_cover',
        });
        ops++;
        applied = true;
      }
      if (applied) {
        session.setStatus(c.id, status, action: 'apply_sheet_value');
        ops++;
      }
    }
    _actions.add(ops);
    lastCover = c;
    _storeMedia(w, photoKey, cropKeys);
    if (!w.problemRaised && status == GcCoverStatus.clean) {
      acceptedTick++;
      feedback.clean();
    }
    _release(w);
    _scheduleSync();
  }

  /// The photo and the crops go to the store behind the scenes: scanning never waits for them.
  void _storeMedia(_Work w, String photoKey, Map<String, String> cropKeys) {
    Future<void> run() async {
      try {
        await session.putBlob(photoKey, await w.frame.still());
        for (final e in w.crops.entries) {
          final b = await _png(w, e.key);
          if (b != null) await session.putBlob(cropKeys[e.key.key]!, b);
        }
      } catch (_) {
        // the record is already safe; a missing picture only shows a quiet placeholder
      }
    }

    _media.add(run());
  }

  /// Completes when every save and every picture write started so far is done.
  Future<void> idle() async {
    await session.saved;
    while (_media.isNotEmpty) {
      final m = List<Future<void>>.of(_media);
      _media.clear();
      await Future.wait(m);
    }
    await session.saved;
  }

  // ---------------------------------------------------------------- after the fact

  /// Takes back the last action as a whole (every operation it made), including any sheet change.
  void undoLast() {
    if (_actions.isEmpty) return;
    final n = _actions.removeLast();
    for (var i = 0; i < n; i++) {
      session.undo();
    }
    lastCover = session.covers.isEmpty ? null : session.covers.last;
    gate.rearm();
    _scheduleSync();
    notifyListeners();
  }

  /// The sheet row's marks for [c], with the values the person already chose to write into the sheet for this cover
  /// ("use the cover's value") laid over them: those count as the sheet's now.
  Map<GcMark, Object?> _sheetMarksFor(GcCover c) {
    final marks = Map<GcMark, Object?>.of(sheet!.marksOf(c.sheetRow!));
    final edits = session.sheetState?['edits'];
    if (edits is List) {
      for (final e in edits) {
        if (e is! Map || e['cover'] != c.id || e['reason'] != 'apply_cover') continue;
        for (final m in GcMark.values) {
          if (m.name == e['field']) marks[m] = e['value'];
        }
      }
    }
    return marks;
  }

  /// A cell edited on the cover's page (covers list / cover detail). The same two checks scanning makes run again:
  /// the cover's arithmetic, and (review, a matched sheet row) the marks against the sheet. There is no sheet to ask
  /// from here, so the outcome is a status, never a problem sheet:
  ///   arithmetic does not add up  -> `coverError` (same as "error on the cover")
  ///   adds up but differs from the sheet -> `needsCorrection` (same as "keep the sheet"; the reason lists the marks)
  ///   adds up and matches (or no sheet) -> a cover that was `coverError` / `pending` / a sheet mismatch becomes
  ///   `corrected`; a clean / corrected one stays.
  /// A cover the person ignored / added / marked duplicate keeps its status.
  void editCell(String coverId, GcCell cell, num? value) {
    final c = session.coverById(coverId);
    if (c == null) return;
    var ops = 1;
    session.updateCoverValues(coverId, cell.key, value);
    final now = session.coverById(coverId)!;
    final issues = gcCheckValues(setup, now.values!);
    final diffs = mode == GcMode.review && sheet != null && now.sheetRow != null
        ? gcCompareWithSheet(now.values!, _sheetMarksFor(now))
        : const <GcMarkDiff>[];
    final st = now.status;
    final wasMismatch = st == GcCoverStatus.needsCorrection && (now.reason ?? '').contains('mismatch:');
    GcCoverStatus? next;
    String? reason;
    const editable = {GcCoverStatus.clean, GcCoverStatus.corrected, GcCoverStatus.needsCorrection, GcCoverStatus.coverError, GcCoverStatus.pending};
    if (editable.contains(st)) {
      if (issues.isNotEmpty) {
        if (st != GcCoverStatus.coverError) next = GcCoverStatus.coverError;
        reason = 'arith:${[for (final i in issues) i.check.name].join(',')}';
      } else if (diffs.isNotEmpty) {
        reason = 'mismatch:${[for (final d in diffs) d.mark.name].join(',')}';
        if (st != GcCoverStatus.needsCorrection || now.reason != reason) next = GcCoverStatus.needsCorrection;
      } else if (st == GcCoverStatus.coverError || st == GcCoverStatus.pending || wasMismatch) {
        next = GcCoverStatus.corrected;
      }
    }
    if (next != null) {
      session.setStatus(coverId, next, reason: reason);
      ops++;
    }
    _actions.add(ops);
    _scheduleSync();
    notifyListeners();
  }

  void setCoverStatus(String coverId, GcCoverStatus status) {
    if (session.coverById(coverId) == null) return;
    session.setStatus(coverId, status);
    _actions.add(1);
    _scheduleSync();
    notifyListeners();
  }

  Future<void> finishSession() async {
    session.finish();
    await idle();
    await syncNow();
    notifyListeners();
  }

  // ---------------------------------------------------------------- background sync

  void _scheduleSync() {
    if (sync == null || _disposed) return;
    _syncTimer?.cancel();
    _syncTimer = Timer(syncDebounce, () => unawaited(syncNow()));
  }

  /// Sends the session now (also on pause and finish). A failure is silent and tried again later.
  Future<void> syncNow() async {
    final s = sync;
    if (s == null || _syncing || _disposed) return;
    if (session.version == _syncedVersion) return;
    _syncing = true;
    try {
      await session.saved;
      final v = session.version;
      if (await s.push(session)) {
        _syncedVersion = v;
      } else if (!_disposed) {
        _syncTimer?.cancel();
        _syncTimer = Timer(syncRetry, () => unawaited(syncNow()));
      }
    } catch (_) {
      // never reaches the person
    } finally {
      _syncing = false;
    }
    if (!_disposed && session.version != _syncedVersion && _syncTimer?.isActive != true) _scheduleSync();
  }

  @override
  void dispose() {
    _disposed = true;
    _running = false;
    _syncTimer?.cancel();
    reader.dispose();
    feedback.dispose();
    final v = vision;
    if (v is GcClosableVision) (v as GcClosableVision).close();
    super.dispose();
  }
}
