// Grade Cam: the scanning screen's body (GcCameraView) over a plain box standing in for the camera preview, with a
// controller on fakes. No overflow at 320x640 / 1400x900, Arabic / English, text scale 1.3 — for the idle screen, a
// screen with a last result, the paused cover, and a problem sheet opened over it.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_controller.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_feedback.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_frames.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_reader.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_rules.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_screens.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_session.dart';
import 'package:flutter_education_app/features/exams/grade_cam/vision/cell_crops.dart';
import 'package:flutter_education_app/features/exams/grade_cam/vision/cover_template.dart';
import 'package:flutter_education_app/features/exams/grade_cam/vision/gray_image.dart';
import 'package:flutter_test/flutter_test.dart';

import '../exams/gc_strings.dart';
import 'layout_harness.dart';

const _setup = GcSetup(questions: 3, questionMax: [10], courseworkMax: 20, subject: 'Math');
const _user = GcUser('u1', 'Sara');

class _Frames implements GcFrameSource {
  @override
  Future<GcRawFrame?> next() async => GcRawFrame(encoded: Uint8List(3), small: GrayImage(4, 4), decodeFull: () async => GrayImage(8, 8));
}

class _Vision implements GcVision {
  @override
  Future<GcVisionResult> process(GrayImage full) async => GcVisionResult(crops: {
        for (final k in GcCellKey.values) k: GcCrop(k, GrayImage(4, 4), const [GcPoint(0, 0), GcPoint(4, 0), GcPoint(4, 4), GcPoint(0, 4)]),
      });
}

GcController _controller({bool withCover = false}) {
  final s = GcSession(id: 's1', mode: GcMode.entry, setup: _setup, title: 'Mathematics, second term final', createdBy: _user, createdAt: DateTime.utc(2026, 1, 1), store: MemoryGcStore());
  if (withCover) {
    s.addCover(
      seat: '1234567',
      status: GcCoverStatus.clean,
      values: const GcValues(questions: [10, 10, 10], written: 30, coursework: 20, totalTable: 50, totalBox: 50),
    );
  }
  return GcController(session: s, frames: _Frames(), reader: FakeGcCellReader(), vision: _Vision(), feedback: FakeGcFeedback(), actor: _user);
}

Widget _view(GcController c) => GcCameraView(controller: c, preview: const ColoredBox(color: Colors.black, child: SizedBox.expand()), torchAvailable: true, onTorch: () {}, onCovers: () {}, onOpenCover: (_) {}, onExit: () {});

void main() {
  gcLoadStrings();
  testWidgets('idle camera screen', (tester) async {
    final c = _controller();
    addTearDown(c.dispose);
    await expectNoLayoutErrors(tester, () => _view(c), scaffold: false);
  });

  testWidgets('with a last result and the undo button', (tester) async {
    final c = _controller(withCover: true);
    c.lastCover = c.session.covers.last;
    // an action was taken: the undo button shows (the controller's own undo stack)
    addTearDown(c.dispose);
    await expectNoLayoutErrors(tester, () => _view(c), scaffold: false);
  });

  testWidgets('the number reader is unavailable: a persistent notice, no overflow', (tester) async {
    final c = _controller();
    (c.reader as FakeGcCellReader).available = false;
    addTearDown(c.dispose);
    await expectNoLayoutErrors(tester, () => _view(c), scaffold: false, act: (t) async {
      await c.load();
      await t.pump();
      expect(find.byKey(const ValueKey('gc.readerUnavailable')), findsOneWidget);
    });
    expect(c.readerUnavailable, isTrue);
  });

  testWidgets('paused cover with the Leave button', (tester) async {
    final c = _controller()..pause();
    addTearDown(c.dispose);
    await expectNoLayoutErrors(tester, () => _view(c), scaffold: false);
  });

  testWidgets('a problem sheet over the camera (an unreadable cell, then the seat sheet)', (tester) async {
    final c = _controller();
    addTearDown(c.dispose);
    final reading = gcSureReading(_setup, const GcValues(questions: [10, 10, 10], written: 30, coursework: 20, totalTable: 50, totalBox: 50), seat: '1001');
    reading.cells[const GcCell(GcField.written)] = const GcCellRead([]);
    (c.reader as FakeGcCellReader).push(reading);
    await expectNoLayoutErrors(tester, () => _view(c), scaffold: false, act: (t) async {
      await c.captureNow();
    });
    expect(c.pendingProblem?.kind, GcProblemKind.needsLook);
  });

  testWidgets('putting a problem sheet away never drops the scan: a bar waits, reopens it, and only "Discard this scan" drops it', (tester) async {
    AppConfig.lang = 'en';
    final c = _controller();
    addTearDown(c.dispose);
    final reading = gcSureReading(_setup, const GcValues(questions: [10, 10, 10], written: 30, coursework: 20, totalTable: 50, totalBox: 50), seat: '1001');
    reading.cells[const GcCell(GcField.written)] = const GcCellRead([]);
    (c.reader as FakeGcCellReader).push(reading);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(layoutHost(_view(c), scaffold: false));
    await c.captureNow();
    await tester.pumpAndSettle();
    expect(c.pendingProblem?.kind, GcProblemKind.needsLook);
    expect(find.byKey(const ValueKey('gc.discard')), findsOneWidget);

    // tap outside the sheet: it closes, the cover stays pending, the gate stays held, the bar shows
    await tester.tapAt(const Offset(2, 2));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('gc.discard')), findsNothing);
    expect(c.pendingProblem?.kind, GcProblemKind.needsLook);
    expect(c.gate.waitingForChange, isTrue);
    expect(find.byKey(const ValueKey('gc.waiting')), findsOneWidget);
    expect(c.session.covers, isEmpty);

    // the bar reopens the same sheet
    await tester.tap(find.byKey(const ValueKey('gc.waiting')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('gc.discard')), findsOneWidget);
    expect(find.byKey(const ValueKey('gc.waiting')), findsNothing);

    // "Discard this scan" asks first: Cancel keeps it
    await tester.tap(find.byKey(const ValueKey('gc.discard')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(2, 2)); // Cancel / tapping outside the confirm both keep the scan
    await tester.pumpAndSettle();
    expect(c.pendingProblem, isNotNull);
    expect(find.byKey(const ValueKey('gc.discard')), findsOneWidget, reason: 'the sheet opened again');

    // Confirm drops it and re-arms the gate
    await tester.tap(find.byKey(const ValueKey('gc.discard')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(c.pendingProblem, isNull);
    expect(c.gate.waitingForChange, isFalse);
    expect(find.byKey(const ValueKey('gc.waiting')), findsNothing);
    expect(c.session.covers, isEmpty);
  });
}
