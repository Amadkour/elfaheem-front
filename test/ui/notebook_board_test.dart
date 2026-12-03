// The notebook's whiteboard and the full-screen video's notebook button (D-1961): the stored board (ink `b`, old
// pages without it, the `s` strokes older apps draw), handwriting first, the frame capture over the fake store, and
// the layout of the pen page, its page bar, the notebook button's menu and the quick notes over the video.

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/live/room/annotation/annotation_protocol.dart' show AnnotInk, AnnotPoint;
import 'package:flutter_education_app/features/live/room/whiteboard/board_controller.dart';
import 'package:flutter_education_app/features/live/room/whiteboard/board_protocol.dart';
import 'package:flutter_education_app/features/live/room/whiteboard/board_stage.dart' show WhiteboardStage;
import 'package:flutter_education_app/features/notebook/notebook_api.dart';
import 'package:flutter_education_app/features/notebook/notebook_board.dart';
import 'package:flutter_education_app/features/notebook/notebook_editor.dart';
import 'package:flutter_education_app/features/notebook/notebook_models.dart';
import 'package:flutter_education_app/features/notebook/notebook_quick.dart';
import 'package:flutter_education_app/features/notebook/notebook_workspace.dart';
import 'package:flutter_education_app/features/sessions/video/vod_notebook_fab.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../support/redesign/sb_notebook_fakes.dart';
import 'layout_harness.dart';

final _video = NotebookVideoLink(position: () => const Duration(minutes: 2, seconds: 7), seek: (_) {}, lessonTitle: 'الدرس ٣');

NoteBoard _sample() => NoteBoard(
  pages: const ['p0', 'p1'],
  page: 'p1',
  background: BoardBackground.grid,
  format: BoardFormat.portrait,
  items: [
    BoardInk(
      id: 'a1',
      author: kNotebookBoardAuthor,
      page: 'p0',
      ink: AnnotInk.pen,
      color: 0xFF1F2937,
      width: 0.004,
      points: const [AnnotPoint(0.1, 0.2, 0.4), AnnotPoint(0.15, 0.25, 0.6), AnnotPoint(0.3, 0.2, 0.7)],
      open: false,
      pressured: true,
    ),
    BoardInk(
      id: 'a2',
      author: kNotebookBoardAuthor,
      page: 'p1',
      ink: AnnotInk.highlighter,
      color: 0xFFFFD60A,
      width: 0.02,
      points: const [AnnotPoint(0.5, 0.5), AnnotPoint(0.6, 0.5)],
      open: false,
    ),
    const BoardShape(
      id: 'a3',
      author: kNotebookBoardAuthor,
      page: 'p0',
      rev: 2,
      kind: BoardShapeKind.arrow,
      x1: 0.1,
      y1: 0.1,
      x2: 0.4,
      y2: 0.3,
      color: 0xFFE5484D,
      width: 0.005,
    ),
    const BoardText(
      id: 'a4',
      author: kNotebookBoardAuthor,
      page: 'p1',
      rev: 1,
      x: 0.2,
      y: 0.6,
      boxWidth: 0.3,
      size: 0.03,
      color: 0xFF1F2937,
      text: 'قانون نيوتن',
    ),
  ],
);

Future<void> _pump(WidgetTester tester, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() {
    AppConfig.lang = 'ar';
    AppConfig.disableList = [];
  });

  group('the stored board', () {
    test('every item comes back: ink (deltas, pressure), shapes, text, pages, paper and format', () {
      final ink = _sample().toInk();
      // through JSON, as the server stores it
      final back = NoteBoard.of(NoteInk.fromJson(ink.toJson()));
      expect(back.pages, ['p0', 'p1']);
      expect(back.page, 'p1');
      expect(back.background, BoardBackground.grid);
      expect(back.format, BoardFormat.portrait);
      expect(back.items.map((i) => i.id).toList(), ['a1', 'a2', 'a3', 'a4']);
      final a1 = back.items[0] as BoardInk;
      expect(a1.points.map((p) => (p.x, p.y)).toList(), [(0.1, 0.2), (0.15, 0.25), (0.3, 0.2)]);
      expect(a1.points.map((p) => p.p).toList(), [0.4, 0.6, 0.7]);
      expect(a1.pressured, isTrue);
      expect((back.items[1] as BoardInk).ink, AnnotInk.highlighter);
      expect(back.items[2], isA<BoardShape>().having((s) => s.kind, 'kind', BoardShapeKind.arrow).having((s) => s.rev, 'rev', 2));
      expect((back.items[3] as BoardText).text, 'قانون نيوتن');
      final wire = ink.toJson()['b'] as Map<String, dynamic>;
      final q = (wire['els'] as List).first['q'] as List;
      expect(q.take(4).toList(), [100000, 200000, 50000, 50000]); // x0, y0, then deltas
      expect((wire['els'] as List).every((e) => !(e as Map).containsKey('a')), isTrue);
    });

    test('older apps get the first page\'s pen strokes in `s`', () {
      final ink = _sample().toInk();
      expect(ink.width, kNotebookLegacyWidth);
      expect(ink.height, closeTo(kNotebookLegacyWidth / kBoardPortraitAspect, 0.01));
      // page p0 holds one stroke (the shape and the second page are only in `b`)
      expect(ink.strokes, hasLength(1));
      final s = ink.strokes.single.toWire();
      expect(s[0], 'pen');
      expect(s[1], '#1F2937');
      expect((s[3] as List).take(2).toList(), [80, 213]);
    });

    test('a page from before the board opens with its strokes, and keeps them on the next save', () {
      final old = NoteInk.fromJson({
        'w': 440,
        'h': 400,
        's': [
          ['pen', '#0E2350', 3, [40, 220, 0, -190, 370, 0]],
          ['hl', '#F2545B', 12, [50, 212, 100, -4]],
        ],
      })!;
      expect(old.board, isNull);
      final b = NoteBoard.of(old);
      expect(b.pages, [kNotebookFirstPage]);
      expect(b.format, BoardFormat.portrait);
      expect(b.items, hasLength(2));
      final pen = b.items.first as BoardInk;
      expect(pen.color, 0xFF0E2350);
      expect(pen.points.first.x, closeTo(40 / 440, 1e-4));
      expect(pen.points.first.y, closeTo(220 / (440 / kBoardPortraitAspect), 1e-4));
      expect((b.items[1] as BoardInk).ink, AnnotInk.highlighter);
      // saved again: `b` now, and `s` drawn from it (the same strokes, in the legacy canvas)
      final again = b.toInk();
      expect(again.board, isNotNull);
      expect(again.strokes, hasLength(2));
      expect(again.strokes.first.points.first.dx, closeTo(40 / 440 * kNotebookLegacyWidth, 0.6));
    });

    test('a canvas taller than 3:4 becomes a continuous page', () {
      final old = NoteInk(width: 300, height: 900, strokes: [InkStroke(tool: InkTool.pen, color: '#000000', width: 2, points: const [Offset(10, 800)])]);
      final b = NoteBoard.of(old);
      expect(b.format, BoardFormat.continuous);
      expect((b.items.single as BoardInk).points.single.y, closeTo(800 / (300 * kBoardContinuousLength), 1e-4));
    });

    test('an image block keeps its key and time; an image without a key is a plain line', () {
      final b = NoteBlock.fromJson({'t': 'img', 'x': '', 'k': 'notebook/5/abc.jpg', 'at': 75, 'u': 'https://s/x'});
      expect(b.isImage, isTrue);
      expect(b.imageUrl, 'https://s/x');
      expect(b.toJson(), {'t': 'img', 'x': '', 'k': 'notebook/5/abc.jpg', 'at': 75}); // the signed URL never goes back
      expect(NoteBlock.fromJson({'t': 'img', 'x': 'a'}).kind, NoteBlockKind.paragraph);
      final p = NotePage(id: 0, clientId: 'x', blocks: [b]);
      expect(p.isEmpty, isFalse);
      expect(notebookPenFirst(p), isTrue); // a frame is not typed text: the page opens on the pen
      expect(notebookPenFirst(const NotePage(id: 0, clientId: 'x', blocks: [NoteBlock(NoteBlockKind.paragraph, 'سطر')])), isFalse);
    });

    test('the controller opens a stored board on this device and gives it back', () {
      final c = BoardController(localIdentity: kNotebookBoardAuthor, autoFlush: false);
      addTearDown(c.dispose);
      final s = _sample();
      c.openLocal(items: s.items, pages: s.pages, page: s.page, background: s.background, format: s.format);
      expect(c.isLocalPresenting, isTrue);
      expect(c.canDrawLocal, isTrue);
      expect(c.pageIndex, 1);
      expect(c.format, BoardFormat.portrait);
      c.beginInk(0.5, 0.1);
      c.moveInk(0.6, 0.2);
      c.endInk();
      final b = c.localBoard;
      expect(b.items, hasLength(5));
      expect(b.background, BoardBackground.grid);
      c.undo();
      expect(c.localBoard.items, hasLength(4));
    });
  });

  group('handwriting first', () {
    late FakeApi fake;
    late NotebookFakeStore store;
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      mockRequestPlugins();
      store = NotebookFakeStore();
      fake = FakeApi(store.routes, latency: const Duration(milliseconds: 10))..install();
    });
    tearDown(() => fake.uninstall());

    testWidgets('a new page opens on the board; what is drawn is saved as the board, under the lesson', (tester) async {
      store.pages.clear();
      tester.view.physicalSize = const Size(1000, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(layoutHost(SizedBox.expand(
        child: NotebookWorkspace(courseId: 41, subjectId: 3, lessonId: 7, video: _video),
      )));
      await _pump(tester);
      expect(find.byType(WhiteboardStage), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      final stage = tester.getRect(find.byType(WhiteboardStage));
      final g = await tester.startGesture(stage.center, kind: PointerDeviceKind.stylus);
      for (var i = 0; i < 8; i++) {
        await g.moveBy(const Offset(12, 6));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await _pump(tester, 3);
      await tester.pump(kNotebookAutosave);
      await _pump(tester);
      final saved = store.pages.values.single;
      expect(saved['lesson_id'], 7);
      expect(saved['kind'], 'ink');
      final b = (saved['ink'] as Map)['b'] as Map;
      expect((b['els'] as List).single['k'], 'in');
      expect(((saved['ink'] as Map)['s'] as List), hasLength(1)); // and the strokes older apps draw
      // the keyboard is the second mode
      await tester.tap(find.text('sb_nb_mode_type'));
      await _pump(tester, 2);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byType(WhiteboardStage), findsNothing);
    });

    testWidgets('a typed page opens on the keyboard, an ink page on the board', (tester) async {
      tester.view.physicalSize = const Size(1000, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      // the demo store: lesson 7's latest page is typed
      await tester.pumpWidget(layoutHost(SizedBox.expand(
        child: NotebookWorkspace(courseId: 41, subjectId: 3, lessonId: 7, video: _video),
      )));
      await _pump(tester);
      expect(find.byType(TextField), findsOneWidget);
    });
  });

  group('the frame', () {
    late FakeApi fake;
    late NotebookFakeStore store;
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      mockRequestPlugins();
      store = NotebookFakeStore();
      fake = FakeApi(store.routes, latency: const Duration(milliseconds: 5))..install();
    });
    tearDown(() => fake.uninstall());

    test('it lands on the lesson\'s latest page with its time line, and the next one joins it', () async {
      final s = NotebookLessonSession(api: NotebookApi(), courseId: 41, subjectId: 3, lessonId: 7, lessonTitle: 'الدرس ٣');
      addTearDown(s.dispose);
      final f = await s.captureFrame(materialId: 90, at: const Duration(minutes: 1, seconds: 15, milliseconds: 400));
      expect(store.frames.single, {'material_id': 90, 'at': 75.4});
      expect(f.at, 75);
      // the demo store holds lesson 7's page (id 2): the frame joins it
      final page = store.pages[2]!;
      final blocks = page['blocks'] as List;
      expect(blocks[blocks.length - 2], {'t': 'img', 'x': '', 'k': f.key, 'at': 75});
      expect(blocks.last, {'t': 'p', 'x': '⏱ 1:15'});
      await s.captureFrame(materialId: 90, at: const Duration(seconds: 3));
      expect(store.pages, hasLength(2));
      expect((store.pages[2]!['blocks'] as List).where((b) => (b as Map)['t'] == 'img'), hasLength(2));
    });

    test('no page for the lesson: a new one, titled with the lesson', () async {
      store.pages.clear();
      final s = NotebookLessonSession(api: NotebookApi(), courseId: 41, lessonId: 9, lessonTitle: 'الدرس ٩');
      addTearDown(s.dispose);
      await s.captureFrame(materialId: 4, at: const Duration(seconds: 30));
      final page = store.pages.values.single;
      expect(page['lesson_id'], 9);
      expect(page['title'], 'الدرس ٩');
    });

    test('the server\'s refusal reaches the caller', () async {
      store.frameAnswer = const FakeResponse(429, {'detail': {'code': 'frame_rate_limited', 'message': 'x'}});
      final s = NotebookLessonSession(api: NotebookApi(), courseId: 41, lessonId: 7);
      addTearDown(s.dispose);
      await expectLater(s.captureFrame(materialId: 4, at: Duration.zero), throwsA(anything));
      expect((store.pages[2]!['blocks'] as List).any((b) => (b as Map)['t'] == 'img'), isFalse);
    });
  });

  group('layout', () {
    late FakeApi fake;
    late NotebookFakeStore store;
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      mockRequestPlugins();
      store = NotebookFakeStore();
      fake = FakeApi(store.routes, latency: const Duration(milliseconds: 10))..install();
    });
    tearDown(() => fake.uninstall());

    testWidgets('the pen page: page bar, rail (time stamps, a frame, a line), board and dock', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => SizedBox.expand(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: NotebookPenEditor(
              caption: 'حصة اليوم، مع أ. ماجد',
              blocks: const [
                NoteBlock(NoteBlockKind.paragraph, '⏱ 1:05 أهم قاعدة في الدرس كله'),
                NoteBlock.image(key: 'notebook/5/abc.jpg', at: 65),
                NoteBlock(NoteBlockKind.heading, 'الدوال الأسية وتطبيقاتها في الحياة اليومية'),
              ],
              ink: _sample().toInk(),
              onInk: (_) {},
            ),
          ),
        ),
        act: (tester) async {
          await tester.tap(find.byKey(const ValueKey('nb.pg.add')));
        },
      );
    });

    testWidgets('the page bar on a narrow strip scrolls instead of overflowing', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => Center(
          child: SizedBox(
            width: 300,
            child: NotebookPageBar(
              pageIndex: 11,
              pageCount: 30,
              onPrevious: () {},
              onNext: () {},
              onAdd: () {},
              onOptions: () {},
              leading: [IconButton(onPressed: () {}, icon: const Icon(Icons.close))],
              trailing: [IconButton(onPressed: () {}, icon: const Icon(Icons.timer_outlined))],
            ),
          ),
        ),
      );
    });

    testWidgets('the notebook button over the video: closed, open, capturing', (tester) async {
      Widget fab(bool open, {bool busy = false}) => VodNotebookFab(
        open: open,
        capturing: busy,
        onToggle: () {},
        onCapture: () {},
        onNotes: () {},
      );
      await expectNoLayoutErrors(
        tester,
        () => ColoredBox(
          color: Colors.black,
          child: Stack(
            children: [
              Positioned(right: 16, bottom: 120, child: fab(false)),
              Positioned(right: 16, bottom: 16, child: fab(true)),
              Positioned(left: 16, bottom: 16, child: fab(true, busy: true)),
            ],
          ),
        ),
      );
    });

    testWidgets('the menu: the button opens it, each action is offered', (tester) async {
      var open = false, captured = 0, notes = 0;
      await tester.pumpWidget(layoutHost(StatefulBuilder(
        builder: (context, setState) => Align(
          alignment: Alignment.bottomRight,
          child: VodNotebookFab(
            open: open,
            onToggle: () => setState(() => open = !open),
            onCapture: () => captured++,
            onNotes: () => notes++,
          ),
        ),
      )));
      expect(find.byKey(const ValueKey('vod.nb.capture')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('vod.nb.fab')));
      await _pump(tester, 3);
      await tester.tap(find.byKey(const ValueKey('vod.nb.capture')));
      await tester.tap(find.byKey(const ValueKey('vod.nb.notes')));
      expect((captured, notes), (1, 1));
    });

    testWidgets('the quick notes over the video: pen, then the keyboard', (tester) async {
      NotebookLessonSession? s;
      await expectNoLayoutErrors(
        tester,
        () {
          s?.dispose();
          s = NotebookLessonSession(api: NotebookApi(), courseId: 41, subjectId: 3, lessonId: 7, lessonTitle: 'الدرس ٣');
          return NotebookQuickNotes(
            session: s!,
            video: _video,
            onClose: () {},
            playButton: IconButton(onPressed: () {}, icon: const Icon(Icons.pause)),
          );
        },
        act: (tester) async {
          await tester.tap(find.byKey(const ValueKey('nb.quick.mode')));
        },
      );
      s?.dispose();
    });

    testWidgets('the quick notes on a landscape phone (800×360): the board keeps room to write', (tester) async {
      tester.view.physicalSize = const Size(800, 360);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      store.pages.clear();
      final s = NotebookLessonSession(api: NotebookApi(), courseId: 41, lessonId: 7, lessonTitle: 'الدرس ٣');
      addTearDown(s.dispose);
      await tester.pumpWidget(layoutHost(Align(
        alignment: Alignment.centerRight,
        child: SizedBox(
          width: 464,
          child: NotebookQuickNotes(session: s, video: _video, onClose: () {}),
        ),
      )));
      await _pump(tester);
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(WhiteboardStage)).height, greaterThan(140));
      // a stamp from the notes lands on the page and is saved by itself
      await tester.tap(find.byKey(const ValueKey('nb.stamp')));
      await tester.pump(kNotebookAutosave);
      await _pump(tester);
      expect(((store.pages.values.single['blocks'] as List).single as Map)['x'], '⏱ 2:07');
    });
  });
}
