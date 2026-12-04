// Review renders of the notebook round (pinned frames, the course page's dock, full screen): the dock open over a
// course page and shrunk into its card, and the pen page with two frames pinned on it (one selected), 390x844 and
// 1360x900, ar + en. Not a CI suite; look at them by eye.
//
//   flutter test test/visual/redesign/sb/notebook_dock_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/notebook/notebook_board.dart';
import 'package:flutter_education_app/features/notebook/notebook_dock.dart';
import 'package:flutter_education_app/features/notebook/notebook_editor.dart';
import 'package:flutter_education_app/features/notebook/notebook_models.dart';
import 'package:flutter_education_app/features/notebook/notebook_photos.dart';
import 'package:flutter_education_app/features/notebook/notebook_workspace.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_api.dart';
import '../../../support/redesign/sb_notebook_fakes.dart';
import '../kit_golden_harness.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

const _k1 = 'notebook/5/11111111111111111111111111111111.jpg';
const _k2 = 'notebook/5/22222222222222222222222222222222.jpg';

/// A made-up video frame: a teacher's slide (a dark board, a curve, a title bar).
Future<Uint8List> _frame(Color a, Color b) async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  const size = Size(640, 360);
  c.drawRect(Offset.zero & size, Paint()..shader = ui.Gradient.linear(Offset.zero, const Offset(640, 360), [a, b]));
  c.drawRect(const Rect.fromLTWH(0, 0, 640, 56), Paint()..color = const Color(0x55000000));
  final line = Paint()
    ..color = const Color(0xFFFFF3C4)
    ..strokeWidth = 6
    ..style = PaintingStyle.stroke;
  c.drawLine(const Offset(80, 300), const Offset(80, 90), line);
  c.drawLine(const Offset(80, 300), const Offset(580, 300), line);
  final curve = Path()..moveTo(90, 292);
  for (var i = 0; i <= 40; i++) {
    final x = 90 + i * 12.0;
    curve.lineTo(x, 292 - 200 * (i / 40) * (i / 40) * (i / 40));
  }
  c.drawPath(curve, line..color = const Color(0xFF7FE0C2));
  final img = await rec.endRecording().toImage(640, 360);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

Widget _page(Widget child) => AppAreaScope(
  area: AppArea.learn,
  child: Builder(
    builder: (context) => ColoredBox(
      color: context.colors.background,
      child: Stack(
        children: [
          // a stand-in for the course page under the dock
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 180,
                    decoration: BoxDecoration(color: context.colors.kit.deep, borderRadius: BorderRadius.circular(AppRadius.cardWide)),
                  ),
                  const SizedBox(height: AppSpace.lg),
                  for (var i = 0; i < 3; i++) ...[
                    Container(
                      height: 72,
                      decoration: BoxDecoration(color: context.colors.cardBg, borderRadius: BorderRadius.circular(AppRadius.card)),
                    ),
                    const SizedBox(height: AppSpace.sm),
                  ],
                ],
              ),
            ),
          ),
          Positioned.fill(child: child),
        ],
      ),
    ),
  ),
);

void main() {
  late StorageService storage;
  late FakeApi fake;
  Uint8List? one, two;
  setUpAll(() async => storage = await kitGoldenSetUp());
  setUp(() {
    mockRequestPlugins();
    fake = FakeApi(NotebookFakeStore().routes, latency: const Duration(milliseconds: 10))..install();
  });
  tearDown(() {
    fake.uninstall();
    NotebookPhotoPrint.debugImageOf = null;
  });

  Future<void> images(WidgetTester tester) async {
    await tester.runAsync(() async {
      one ??= await _frame(const Color(0xFF16302A), const Color(0xFF24564A));
      two ??= await _frame(const Color(0xFF1D2547), const Color(0xFF3B2F6B));
    });
    final p1 = MemoryImage(one!), p2 = MemoryImage(two!);
    NotebookPhotoPrint.debugImageOf = (url) => url.contains('2') ? p2 : p1;
  }

  testWidgets('notebook dock open', (tester) async {
    await kitRender(
      tester,
      'sb_notebook_dock',
      () => _page(NotebookDock(
        spec: NotebookDockSpec(courseId: 41, subjectId: 3, subjectTitle: _t('الرياضيات', 'Maths')),
        onClose: () {},
      )),
      storage: storage,
      modes: const [false],
      grow: false,
    );
  });

  testWidgets('notebook dock shrunk', (tester) async {
    await kitRender(
      tester,
      'sb_notebook_dock_card',
      () => _page(NotebookDock(
        spec: NotebookDockSpec(courseId: 41, subjectId: 3, subjectTitle: _t('الرياضيات', 'Maths')),
        onClose: () {},
        initiallyMinimized: true,
      )),
      storage: storage,
      modes: const [false, true],
      grow: false,
    );
  });

  testWidgets('notebook beside a video', (tester) async {
    await kitRender(
      tester,
      'sb_notebook_beside_video',
      () => AppAreaScope(
        area: AppArea.learn,
        child: NotebookWorkspace(
          courseId: 41,
          subjectId: 3,
          lessonId: 7,
          video: NotebookVideoLink(position: () => const Duration(minutes: 2), seek: (_) {}, materialId: 90),
          onFullScreen: () {},
        ),
      ),
      storage: storage,
      modes: const [false],
      grow: false,
    );
  });

  testWidgets('notebook pinned frames', (tester) async {
    await images(tester);
    var ink = NoteBoard.pinFrame(null, key: _k1, id: 'ph1');
    ink = NoteBoard.pinFrame(ink, key: _k2, id: 'ph2');
    await kitRender(
      tester,
      'sb_notebook_photos',
      () => AppAreaScope(
        area: AppArea.learn,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: NotebookPenEditor(
            caption: _t('الدرس ٣: الدوال الأسية', 'Lesson 3: exponential functions'),
            blocks: const [
              NoteBlock.image(key: _k1, url: 'https://x/1', at: 75),
              NoteBlock(NoteBlockKind.paragraph, '⏱ 1:15'),
              NoteBlock.image(key: _k2, url: 'https://x/2', at: 754),
              NoteBlock(NoteBlockKind.paragraph, '⏱ 12:34'),
            ],
            ink: ink,
            keyboard: false,
            onInk: (_) {},
          ),
        ),
      ),
      storage: storage,
      modes: const [false],
      grow: false,
      act: (tester) async {
        await tester.runAsync(() async {
          for (final e in find.byType(Image).evaluate()) {
            await precacheImage((e.widget as Image).image, e);
          }
        });
        await tester.tap(find.byKey(const ValueKey('nb.photo.body.ph2')));
      },
    );
  });
}
