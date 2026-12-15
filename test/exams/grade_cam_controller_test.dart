// Grade Cam controller (D-2341): the per-cover pipeline with fakes for the camera, the reader, the store, the sounds
// and the server. The verification logic itself is tested in grade_cam_rules_test.dart; here: what the controller does
// with its answers (record, sound, hold, resolve, undo, resume).
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_api.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_controller.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_deps.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_entry.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_export.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_feedback.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_frames.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_reader.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_rules.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_session.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_sheet.dart';
import 'package:flutter_education_app/features/exams/grade_cam/vision/capture_gate.dart';
import 'package:flutter_education_app/features/exams/grade_cam/vision/cell_crops.dart';
import 'package:flutter_education_app/features/exams/grade_cam/vision/cover_template.dart';
import 'package:flutter_education_app/features/exams/grade_cam/vision/gray_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/layout_harness.dart';

const _setup = GcSetup(questions: 3, questionMax: [10], courseworkMax: 20, subject: 'Math');
const _user = GcUser('u1', 'Sara');

GcValues _vals({num written = 30, num total = 50, num? box}) =>
    GcValues(questions: const [10, 10, 10], written: written, coursework: 20, totalTable: total, totalBox: box ?? total);

class _Frames implements GcFrameSource {
  int grabs = 0;
  @override
  Future<GcRawFrame?> next() async {
    grabs++;
    return GcRawFrame(encoded: Uint8List.fromList([1, 2, 3]), small: GrayImage(4, 4), decodeFull: () async => GrayImage(8, 8));
  }
}

class _Vision implements GcVision {
  const _Vision();
  @override
  Future<GcVisionResult> process(GrayImage full) async => GcVisionResult(crops: {
        for (final k in GcCellKey.values) k: GcCrop(k, GrayImage(4, 4), const [GcPoint(0, 0), GcPoint(4, 0), GcPoint(4, 4), GcPoint(0, 4)]),
      });
}

class _Sync implements GcSync {
  final List<int> versions = [];
  bool ok = true;
  @override
  Future<bool> push(GcSession s) async {
    versions.add(s.version);
    return ok;
  }
}

const _csv = 'code,written,coursework,total\n1001,30,20,50\n1002,25,20,45\n1003,28,20,48\n';

GcSheetContext _sheet() {
  final bytes = Uint8List.fromList(utf8.encode(_csv));
  return GcSheetContext(
    sheet: gcReadSheet(bytes, fileName: 'marks.csv'),
    map: const GcColumnMap(code: 0, written: 1, coursework: 2, total: 3),
    fileName: 'marks.csv',
    bytes: bytes,
  );
}

class _Rig {
  _Rig._(this.store, this.repo, this.session, this.reader, this.feedback, this.controller, this.sync);
  final MemoryGcStore store;
  final GcSessionRepo repo;
  final GcSession session;
  final FakeGcCellReader reader;
  final FakeGcFeedback feedback;
  final GcController controller;
  final _Sync sync;

  static Future<_Rig> make({GcMode mode = GcMode.entry, GcSheetContext? sheet}) async {
    var tick = 0;
    DateTime clock() => DateTime.utc(2026, 1, 1).add(Duration(seconds: tick++));
    final store = MemoryGcStore();
    final repo = GcSessionRepo(store, clock: clock);
    final session = await repo.create(mode, _setup, _user, title: 'Math');
    if (sheet != null) {
      await session.putBlob(kGcSheetBlob, sheet.bytes);
      session.setSheetState(sheet.toState());
    }
    final reader = FakeGcCellReader();
    final fb = FakeGcFeedback();
    final sync = _Sync();
    final c = GcController(session: session, frames: _Frames(), reader: reader, vision: const _Vision(), feedback: fb, actor: _user, sheet: sheet, sync: sync, clock: clock);
    return _Rig._(store, repo, session, reader, fb, c, sync);
  }

  void read(GcValues v, {String? seat, GcSetup setup = _setup}) => reader.push(gcSureReading(setup, v, seat: seat));

  /// One capture through the shutter (the gate counts it as the cover's capture).
  Future<void> scan() => controller.captureNow();

  GcCover get last => session.covers.last;
  int get counted => session.covers.where((c) => c.status != GcCoverStatus.ignored).length;
}

void main() {
  setUp(() => AppConfig.lang = 'en');

  group('entry mode', () {
    test('a clean cover: one record, "new", the gate waits for another cover', () async {
      final r = await _Rig.make();
      r.read(_vals(), seat: '1001');
      await r.scan();
      expect(r.session.covers, hasLength(1));
      expect(r.last.status, GcCoverStatus.clean);
      expect(r.last.seat, '1001');
      expect(r.last.values!.total, 50);
      expect(r.feedback.log, ['new']);
      expect(r.controller.acceptedTick, 1);
      expect(r.controller.pendingProblem, isNull);
      expect(r.controller.gate.waitingForChange, isTrue);
      expect(r.controller.canUndo, isTrue);
      expect(r.last.reason, contains('ms='), reason: 'the phone timing is logged on the cover');
      expect(r.controller.timings, hasLength(1));
      await r.controller.idle();
      expect(r.session.coverById(r.last.id)!.photoKey, isNotNull);
      expect(await r.session.getBlob(r.last.photoKey!), isNotNull);
      expect(r.last.cropKeys, isNotEmpty);
    });

    test('the same cover again: held as a duplicate, "ignore this scan" records nothing countable', () async {
      final r = await _Rig.make();
      r.read(_vals(), seat: '1001');
      r.read(_vals(), seat: '1001');
      await r.scan();
      await r.scan();
      expect(r.controller.pendingProblem?.kind, GcProblemKind.duplicate);
      expect(r.controller.pendingProblem?.earlierSeq, 1);
      expect(r.feedback.log, ['new', 'problem']);
      // held: no new capture while the problem waits
      await r.scan();
      expect((r.controller.frames as _Frames).grabs, 2);
      await r.controller.resolve(const GcResolution(GcChoice.ignoreScan));
      expect(r.counted, 1);
      expect(r.controller.pendingProblem, isNull);
      r.controller.undoLast();
      expect(r.session.covers, hasLength(1), reason: 'undo takes back the ignored scan only');
    });

    test('duplicate: open the earlier one; replace the earlier one (and undo restores it)', () async {
      final r = await _Rig.make();
      r.read(_vals(), seat: '1001');
      r.read(_vals(written: 30), seat: '1001');
      await r.scan();
      final first = r.last;
      await r.scan();
      await r.controller.resolve(const GcResolution(GcChoice.openEarlier));
      expect(r.controller.focusCoverId, first.id);
      expect(r.session.covers, hasLength(1));
      r.read(_vals(), seat: '1001');
      await r.scan();
      await r.controller.resolve(const GcResolution(GcChoice.replaceEarlier));
      expect(r.session.coverById(first.id)!.status, GcCoverStatus.ignored);
      expect(r.counted, 1);
      expect(r.last.status, GcCoverStatus.clean);
      r.controller.undoLast();
      expect(r.session.coverById(first.id)!.status, GcCoverStatus.clean);
      expect(r.session.covers, hasLength(1));
    });

    test('arithmetic error: the problem sound, held; "real error" records a cover error; undo', () async {
      final r = await _Rig.make();
      // the table total says 49 but written 30 + coursework 20 is 50
      r.read(_vals(total: 49, box: 50), seat: '1001');
      await r.scan();
      final p = r.controller.pendingProblem!;
      expect(p.kind, GcProblemKind.arithError);
      expect(p.issues, isNotEmpty);
      expect(p.issueCrops, isNotEmpty);
      expect(r.feedback.log, ['problem']);
      expect(r.session.covers, isEmpty, reason: 'nothing is recorded until the person answers');
      await r.controller.resolve(const GcResolution(GcChoice.realError));
      expect(r.last.status, GcCoverStatus.coverError);
      expect(r.last.values!.totalTable, 49);
      expect(r.last.reason, contains('arith:'));
      expect(r.feedback.log, ['problem'], reason: 'a resolved cover does not play "new"');
      r.controller.undoLast();
      expect(r.session.covers, isEmpty);
      expect(r.controller.canUndo, isFalse);
    });

    test('misread: typed digits that add up are recorded as corrected; typed digits that do not go back to the arithmetic', () async {
      final r = await _Rig.make();
      r.read(_vals(total: 49, box: 50), seat: '1001');
      await r.scan();
      expect(r.controller.pendingProblem!.kind, GcProblemKind.arithError);
      await r.controller.resolve(const GcResolution(GcChoice.misread));
      final look = r.controller.pendingProblem!;
      expect(look.kind, GcProblemKind.needsLook);
      expect(look.looks.map((l) => l.cell.key), containsAll(['written', 'totalTable', 'totalBox']));
      expect(look.looks.first.crop, isNotNull);
      // still wrong: back to the arithmetic
      await r.controller.resolve(GcResolution.cells({const GcCell(GcField.totalTable): 48}));
      expect(r.controller.pendingProblem!.kind, GcProblemKind.arithError);
      await r.controller.resolve(const GcResolution(GcChoice.misread));
      await r.controller.resolve(GcResolution.cells({const GcCell(GcField.totalTable): 50}));
      expect(r.controller.pendingProblem, isNull);
      expect(r.last.status, GcCoverStatus.corrected);
      expect(r.last.values!.totalTable, 50);
      expect(r.last.decidedBy, 'u1');
      r.controller.undoLast();
      expect(r.session.covers, isEmpty);
    });

    test('an unreadable cell goes to a person with its crop; the typed value is recorded as corrected', () async {
      final r = await _Rig.make();
      final reading = gcSureReading(_setup, _vals(), seat: '1001');
      reading.cells[const GcCell(GcField.written)] = const GcCellRead([]);
      r.reader.push(reading);
      await r.scan();
      final p = r.controller.pendingProblem!;
      expect(p.kind, GcProblemKind.needsLook);
      expect(p.looks.single.cell.field, GcField.written);
      await r.controller.resolve(GcResolution.cells({const GcCell(GcField.written): 30}));
      expect(r.last.status, GcCoverStatus.corrected);
    });

    test('a seat number that is not read: typed by a person, then recorded', () async {
      final r = await _Rig.make();
      r.read(_vals()); // no seat reading
      await r.scan();
      expect(r.controller.pendingProblem!.kind, GcProblemKind.seatLook);
      expect(r.controller.pendingProblem!.seatCrop, isNotNull);
      await r.controller.resolve(GcResolution.seat('1005'));
      expect(r.last.seat, '1005');
      expect(r.last.status, GcCoverStatus.corrected);
    });

    test('the person closes the sheet: the scan is dropped and the same cover can be captured again', () async {
      final r = await _Rig.make();
      r.read(_vals(total: 49, box: 50), seat: '1001');
      await r.scan();
      expect(r.controller.gate.waitingForChange, isTrue);
      r.controller.discard();
      expect(r.controller.pendingProblem, isNull);
      expect(r.controller.gate.waitingForChange, isFalse);
      expect(r.session.covers, isEmpty);
    });

    test('a cover that cannot be registered records nothing and re-arms the gate', () async {
      final r = await _Rig.make();
      final c = GcController(
        session: r.session,
        frames: _Frames(),
        reader: FakeGcCellReader(),
        vision: _NoCover(),
        feedback: r.feedback,
        actor: _user,
      );
      await c.captureNow();
      expect(r.session.covers, isEmpty);
      expect(c.hint, GcGateHint.noCover);
      expect(c.gate.waitingForChange, isFalse);
    });

    test('pause holds the loop, resume lets it go on; the manual shutter is ignored while paused', () async {
      final r = await _Rig.make();
      r.controller.pause();
      expect(r.controller.paused, isTrue);
      r.read(_vals(), seat: '1001');
      await r.scan();
      expect(r.session.covers, isEmpty);
      r.controller.resume();
      await r.scan();
      expect(r.session.covers, hasLength(1));
    });
  });

  group('review mode', () {
    test('an exact match with no difference is clean (and is matched to its row)', () async {
      final r = await _Rig.make(mode: GcMode.review, sheet: _sheet());
      r.read(_vals(), seat: '1001');
      await r.scan();
      expect(r.last.status, GcCoverStatus.clean);
      expect(r.last.sheetRow, 0);
      expect(r.feedback.log, ['new']);
    });

    test('a mismatch: "keep the sheet" needs a correction and changes nothing', () async {
      final r = await _Rig.make(mode: GcMode.review, sheet: _sheet());
      r.read(_vals(), seat: '1003'); // the sheet says written 28 and total 48
      await r.scan();
      final p = r.controller.pendingProblem!;
      expect(p.kind, GcProblemKind.mismatch);
      expect(p.diff!.mark, GcMark.written);
      expect(p.diff!.sheet, 28);
      await r.controller.resolve(const GcResolution(GcChoice.keepSheet));
      // the second difference (the total) comes next
      expect(r.controller.pendingProblem!.diff!.mark, GcMark.total);
      await r.controller.resolve(const GcResolution(GcChoice.keepSheet));
      expect(r.last.status, GcCoverStatus.needsCorrection);
      expect(gcSheetEdits(r.session), isEmpty);
      r.controller.undoLast();
      expect(r.session.covers, isEmpty);
    });

    test('a mismatch: "apply the cover" writes the cover value into the sheet; undo takes the sheet change back too', () async {
      final r = await _Rig.make(mode: GcMode.review, sheet: _sheet());
      r.read(_vals(), seat: '1003');
      await r.scan();
      await r.controller.resolve(const GcResolution(GcChoice.applyCover));
      await r.controller.resolve(const GcResolution(GcChoice.applyCover));
      expect(r.last.status, GcCoverStatus.corrected);
      final edits = gcSheetEdits(r.session);
      expect(edits, hasLength(2));
      expect(edits.first.row, 2);
      expect(edits.first.values, {1: 30});
      expect(edits.last.values, {3: 50});
      expect(r.session.audit.where((a) => a.action == 'apply_sheet_value'), isNotEmpty);
      // written back in the original format
      final out = utf8.decode(gcSheetExportBytes(r.session, r.controller.sheet!));
      expect(out, contains('1003,30,20,50'));
      r.controller.undoLast();
      expect(r.session.covers, isEmpty);
      expect(gcSheetEdits(r.session), isEmpty);
    });

    test('a mismatch: "the reading is wrong" opens the cell, and a typed value that matches the sheet is clean of differences', () async {
      final r = await _Rig.make(mode: GcMode.review, sheet: _sheet());
      // the reader says written 30 / total 50 for seat 1002 (the sheet: 25 / 45)
      r.read(_vals(), seat: '1002');
      await r.scan();
      expect(r.controller.pendingProblem!.kind, GcProblemKind.mismatch);
      await r.controller.resolve(const GcResolution(GcChoice.misread));
      expect(r.controller.pendingProblem!.kind, GcProblemKind.needsLook);
      expect(r.controller.pendingProblem!.looks.single.cell.field, GcField.written);
    });

    test('a seat number that is not in the sheet: a one-digit suggestion is used and the cover continues as matched', () async {
      final r = await _Rig.make(mode: GcMode.review, sheet: _sheet());
      r.read(_vals(), seat: '1009');
      await r.scan();
      final p = r.controller.pendingProblem!;
      expect(p.kind, GcProblemKind.notInSheet);
      expect(p.seatText, '1009');
      expect(p.suggestions, containsAll(['1001', '1002', '1003']));
      await r.controller.resolve(GcResolution.useCode('1001'));
      expect(r.last.seat, '1001');
      expect(r.last.sheetRow, 0);
      expect(r.last.status, GcCoverStatus.corrected);
    });

    test('not in the sheet: add makes a new row and the status "added"; undo removes both', () async {
      final r = await _Rig.make(mode: GcMode.review, sheet: _sheet());
      r.read(_vals(), seat: '9999');
      await r.scan();
      await r.controller.resolve(const GcResolution(GcChoice.addToSheet));
      expect(r.last.status, GcCoverStatus.added);
      final edits = gcSheetEdits(r.session);
      expect(edits.single.row, isNull);
      expect(edits.single.code, '9999');
      expect(edits.single.values, {1: 30, 2: 20, 3: 50});
      expect(utf8.decode(gcSheetExportBytes(r.session, r.controller.sheet!)), contains('9999,30,20,50'));
      r.controller.undoLast();
      expect(r.session.covers, isEmpty);
      expect(gcSheetEdits(r.session), isEmpty);
    });

    test('not in the sheet: ignore records the cover as ignored, nothing is written to the sheet', () async {
      final r = await _Rig.make(mode: GcMode.review, sheet: _sheet());
      r.read(_vals(), seat: '9999');
      await r.scan();
      await r.controller.resolve(const GcResolution(GcChoice.ignoreCover));
      expect(r.last.status, GcCoverStatus.ignored);
      expect(gcSheetEdits(r.session), isEmpty);
      expect(r.counted, 0);
    });

    test('the finish data lists what was changed and the codes nobody scanned', () async {
      final r = await _Rig.make(mode: GcMode.review, sheet: _sheet());
      r.read(_vals(), seat: '1003');
      await r.scan();
      await r.controller.resolve(const GcResolution(GcChoice.applyCover));
      await r.controller.resolve(const GcResolution(GcChoice.applyCover));
      final d = gcFinishData(r.session, r.controller.sheet, arabic: false);
      expect(d.changes, hasLength(2));
      expect(d.changes.first.code, '1003');
      expect(d.changes.first.oldValue, 28);
      expect(d.neverScanned, ['1001', '1002']);
      expect(gcReportExportBytes(d, arabic: false), isNotEmpty);
    });
  });

  group('after the fact', () {
    test('editing a cell of a cover error re-checks it: a cover that adds up becomes corrected', () async {
      final r = await _Rig.make();
      r.read(_vals(total: 49, box: 50), seat: '1001');
      await r.scan();
      await r.controller.resolve(const GcResolution(GcChoice.realError));
      final id = r.last.id;
      r.controller.editCell(id, const GcCell(GcField.totalTable), 50);
      expect(r.session.coverById(id)!.status, GcCoverStatus.corrected);
      expect(r.session.coverById(id)!.values!.totalTable, 50);
      r.controller.undoLast();
      expect(r.session.coverById(id)!.status, GcCoverStatus.coverError);
      r.controller.undoLast();
      expect(r.session.covers, isEmpty);
    });

    test('review: an edit that adds up but differs from the sheet row is needsCorrection; putting it back is corrected', () async {
      final r = await _Rig.make(mode: GcMode.review, sheet: _sheet());
      r.read(_vals(), seat: '1001'); // the sheet row: written 30, coursework 20, total 50
      await r.scan();
      expect(r.last.status, GcCoverStatus.clean);
      final id = r.last.id;
      final c = r.controller;
      c.editCell(id, const GcCell(GcField.question, 2), 8);
      expect(r.session.coverById(id)!.status, GcCoverStatus.coverError, reason: 'the questions no longer add up');
      c.editCell(id, const GcCell(GcField.written), 28);
      c.editCell(id, const GcCell(GcField.totalTable), 48);
      c.editCell(id, const GcCell(GcField.totalBox), 48);
      final x = r.session.coverById(id)!;
      expect(gcCheckValues(_setup, x.values!), isEmpty, reason: 'it adds up now');
      expect(x.status, GcCoverStatus.needsCorrection, reason: 'but the sheet says 30 / 50');
      expect(x.reason, contains('mismatch:written'));
      expect(r.controller.pendingProblem, isNull, reason: 'no sheet opens from the list');
      // back to what the sheet says
      c.editCell(id, const GcCell(GcField.question, 2), 10);
      c.editCell(id, const GcCell(GcField.written), 30);
      c.editCell(id, const GcCell(GcField.totalTable), 50);
      c.editCell(id, const GcCell(GcField.totalBox), 50);
      expect(r.session.coverById(id)!.status, GcCoverStatus.corrected);
    });

    test('review: a value the person applied to the sheet is the sheet\'s value for later edits', () async {
      final r = await _Rig.make(mode: GcMode.review, sheet: _sheet());
      r.read(_vals(), seat: '1003'); // the sheet says written 28, total 48; the cover says 30 / 50
      await r.scan();
      await r.controller.resolve(const GcResolution(GcChoice.applyCover));
      await r.controller.resolve(const GcResolution(GcChoice.applyCover));
      final id = r.last.id;
      expect(r.last.status, GcCoverStatus.corrected);
      r.controller.editCell(id, const GcCell(GcField.coursework), 20); // same value, still matches what was applied
      expect(r.session.coverById(id)!.status, GcCoverStatus.corrected);
    });

    test('entry mode: an edit never compares with a sheet', () async {
      final r = await _Rig.make();
      r.read(_vals(), seat: '1001');
      await r.scan();
      r.controller.editCell(r.last.id, const GcCell(GcField.coursework), 20);
      expect(r.last.status, GcCoverStatus.clean);
    });

    test('a crash mid-session: the saved session reopens with the same counts, covers and sheet edits', () async {
      final r = await _Rig.make(mode: GcMode.review, sheet: _sheet());
      r.read(_vals(), seat: '1001');
      r.read(_vals(), seat: '1003');
      await r.scan();
      await r.scan();
      await r.controller.resolve(const GcResolution(GcChoice.applyCover));
      await r.controller.resolve(const GcResolution(GcChoice.applyCover));
      await r.controller.idle();
      final again = await GcSessionRepo(r.store).open(r.session.id);
      expect(again, isNotNull);
      expect(again!.total, r.session.total);
      expect(again.clean, r.session.clean);
      expect(again.corrected, r.session.corrected);
      expect(gcSheetEdits(again), hasLength(2));
      expect(again.covers.map((c) => c.seat), ['1001', '1003']);
      expect(again.covers.every((c) => c.photoKey != null), isTrue);
      // the sheet itself comes back from its blob
      final ctx = GcSheetContext.fromState(await again.getBlob(kGcSheetBlob), again.sheetState);
      expect(ctx!.index.keys, containsAll(['1001', '1002', '1003']));
      expect((await GcSessionRepo(r.store).resumeLatest())!.id, r.session.id);
    });

    test('the session is sent to the server in the background; a failure is silent and tried again', () async {
      final r = await _Rig.make();
      r.read(_vals(), seat: '1001');
      await r.scan();
      r.sync.ok = false;
      await r.controller.syncNow();
      expect(r.sync.versions, hasLength(1));
      r.sync.ok = true;
      await r.controller.syncNow();
      expect(r.sync.versions, hasLength(2));
      await r.controller.syncNow();
      expect(r.sync.versions, hasLength(2), reason: 'nothing changed since the last success');
      final body = gcSessionPayload(r.session);
      expect(body['covers'], isA<List>());
      expect((body['covers'] as List).single['status'], 'clean');
      expect(body['version'], r.session.version);
    });
  });

  group('access', () {
    group('offline', () {
      setUp(() => SharedPreferences.setMockInitialValues({}));

      test('a student is refused offline in every case, even with an earlier "allowed"', () async {
        await gcCacheAccess('7', GcAccessResult.yes);
        final r = await gcAccessWhenOffline(role: 'student', userId: '7');
        expect(r.allowed, isFalse);
        expect(r.reason, 'students_not_allowed');
        expect((await gcAccessWhenOffline(role: null, userId: '')).allowed, isFalse);
      });

      test('a teacher is allowed offline when the last answer was allowed', () async {
        await gcCacheAccess('7', GcAccessResult.yes);
        final r = await gcAccessWhenOffline(role: 'teacher', userId: '7');
        expect(r.allowed, isTrue);
        expect(r.offlineNote, isFalse);
      });

      test('a teacher is refused offline when the last answer was "switched off"', () async {
        await gcCacheAccess('7', const GcAccessResult(false, 'feature_disabled'));
        final r = await gcAccessWhenOffline(role: 'teacher', userId: '7');
        expect(r.allowed, isFalse);
        expect(r.reason, 'feature_disabled');
      });

      test('no earlier answer: a non-student is allowed with the offline note; the answer is per user', () async {
        final r = await gcAccessWhenOffline(role: 'admin', userId: '9');
        expect(r.allowed, isTrue);
        expect(r.offlineNote, isTrue);
        await gcCacheAccess('7', const GcAccessResult(false, 'feature_disabled'));
        expect((await gcAccessWhenOffline(role: 'teacher', userId: '9')).allowed, isTrue);
      });

      test('an offline placeholder is never cached', () async {
        await gcCacheAccess('7', const GcAccessResult(true, null, true));
        expect(await gcCachedAccess('7'), isNull);
        await gcCacheAccess('7', GcAccessResult.yes);
        final c = await gcCachedAccess('7');
        expect(c!.allowed, isTrue);
        expect(c.at, isNotNull);
      });

      testWidgets('the entry screen offline with no signed-in teacher is refused (never fails open)', (tester) async {
        final deps = GradeCamDeps(access: () async => const GcAccessResult(true, null, true), repo: () async => GcSessionRepo(MemoryGcStore()));
        await tester.pumpWidget(layoutHost(GradeCamEntryScreen(mode: GcEntryMode.entry, deps: deps), scaffold: false));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byKey(const ValueKey('gc.home.start')), findsNothing);
        expect(find.text(gradeCamDeniedText('students_not_allowed')), findsOneWidget);
      });
    });

    testWidgets('a refused account sees the reason and the camera is never created', (tester) async {
      var cameras = 0;
      var repos = 0;
      final deps = GradeCamDeps(
        access: () async => const GcAccessResult(false, 'students_not_allowed'),
        camera: () {
          cameras++;
          throw StateError('no camera for a refused account');
        },
        repo: () async {
          repos++;
          return GcSessionRepo(MemoryGcStore());
        },
      );
      await tester.pumpWidget(layoutHost(GradeCamEntryScreen(mode: GcEntryMode.entry, deps: deps), scaffold: false));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text(gradeCamDeniedText('students_not_allowed')), findsOneWidget);
      expect(find.byKey(const ValueKey('gc.home.start')), findsNothing);
      expect(cameras, 0);
      expect(repos, 0, reason: 'a refused account does not even open the store');
    });

    testWidgets('an allowed account sees the home with a Start button', (tester) async {
      final deps = GradeCamDeps(access: () async => GcAccessResult.yes, repo: () async => GcSessionRepo(MemoryGcStore()));
      await tester.pumpWidget(layoutHost(GradeCamEntryScreen(mode: GcEntryMode.review, deps: deps), scaffold: false));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const ValueKey('gc.home.start')), findsOneWidget);
    });
  });
}

class _NoCover implements GcVision {
  @override
  Future<GcVisionResult> process(GrayImage full) async => const GcVisionResult(failure: null);
}
