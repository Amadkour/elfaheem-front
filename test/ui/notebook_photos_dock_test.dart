// The notebook round of the owner's four asks: video frames pinned ON the pen page (stored in the board's `ph`,
// moved / resized / turned by hand, a pin of a page from before kept on the rail), the course page's notebook as a
// dock (resizable side panel, shrunk into a floating card that snaps to a side), the labelled Full screen button and
// Ctrl+Shift+F everywhere the notebook opens, and an icon on every notebook button.

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/live/room/whiteboard/board_protocol.dart';
import 'package:flutter_education_app/features/notebook/notebook_api.dart';
import 'package:flutter_education_app/features/notebook/notebook_board.dart';
import 'package:flutter_education_app/features/notebook/notebook_dock.dart';
import 'package:flutter_education_app/features/notebook/notebook_editor.dart';
import 'package:flutter_education_app/features/notebook/notebook_models.dart';
import 'package:flutter_education_app/features/notebook/notebook_panel.dart';
import 'package:flutter_education_app/features/notebook/notebook_paper.dart';
import 'package:flutter_education_app/features/notebook/notebook_photos.dart';
import 'package:flutter_education_app/features/notebook/notebook_quick.dart';
import 'package:flutter_education_app/features/notebook/notebook_workspace.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../support/redesign/sb_notebook_fakes.dart';
import 'layout_harness.dart';

const _key = 'notebook/5/0123456789abcdef0123456789abcdef.jpg';
const _frame = NoteBlock.image(key: _key, at: 75);

Future<void> _pump(WidgetTester tester, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void _size(WidgetTester tester, Size s) {
  tester.view.physicalSize = s;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

NotePhoto _photoOf(NoteInk ink) => NoteBoard.of(NoteInk.fromJson(ink.toJson())).photos.single;

/// A drag in small steps (a gesture recogniser needs to see it move).
Future<void> _drag(WidgetTester tester, Offset from, Offset by) async {
  final g = await tester.startGesture(from, kind: PointerDeviceKind.touch);
  for (var i = 1; i <= 8; i++) {
    await g.moveTo(from + by * (i / 8));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await g.up();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  setUp(() {
    AppConfig.lang = 'ar';
    AppConfig.disableList = [];
    SharedPreferences.setMockInitialValues({});
  });

  group('pinned frames: the stored board', () {
    test('a pinned frame comes back with its place, size and turn; a pin of a gone page is dropped', () {
      final board = NoteBoard(
        items: const [],
        pages: const ['p0', 'p1'],
        page: 'p1',
        photos: const [
          NotePhoto(id: 'ph1', key: _key, page: 'p1', x: 0.4, y: 0.3, width: 0.5, turn: -0.05),
          NotePhoto(id: 'ph2', key: _key, page: 'gone', x: 0.4, y: 0.3),
        ],
      );
      final ink = board.toInk();
      expect(ink.isEmpty, isFalse); // a page holding only a photo is saved
      final wire = (ink.toJson()['b'] as Map)['ph'] as List;
      expect(wire, [
        {'id': 'ph1', 'k': _key, 'pg': 'p1', 'x': 0.4, 'y': 0.3, 'w': 0.5, 'r': -0.05},
      ]);
      expect(_photoOf(ink), const NotePhoto(id: 'ph1', key: _key, page: 'p1', x: 0.4, y: 0.3, width: 0.5, turn: -0.05));
      // a page with only a pinned frame and its block goes out with its ink
      final page = NotePage(id: 3, clientId: 'c', blocks: const [_frame], ink: ink);
      expect(page.toUpdateJson(1)['ink'], isNotNull);
    });

    test('a board from before the photos has none; a broken pin is skipped', () {
      final b = NoteBoard.fromJson({
        'v': 1,
        'pages': ['p0'],
        'els': [],
        'ph': [
          {'id': 'x', 'k': '', 'pg': 'p0', 'x': 0.5, 'y': 0.5},
          'junk',
        ],
      })!;
      expect(b.photos, isEmpty);
      expect(NoteBoard.fromJson({'v': 1, 'pages': ['p0'], 'els': []})!.photos, isEmpty);
    });

    test('a frame lands on the board\'s current page, each one a little lower and turned the other way', () {
      final one = NoteBoard.pinFrame(null, key: _key, id: 'a');
      final b1 = NoteBoard.of(one);
      expect(b1.photos.single.page, kNotebookFirstPage);
      expect(b1.photos.single.x, closeTo(0.46, 1e-9));
      final two = NoteBoard.of(NoteBoard.pinFrame(one, key: _key, id: 'b')).photos;
      expect(two[1].y, greaterThan(two[0].y));
      expect(two[0].turn.sign, isNot(two[1].turn.sign));
      // never off a fixed page
      for (final f in BoardFormat.values) {
        final p = notebookPlacePhoto(id: 'z', key: _key, page: 'p', format: f, already: 4);
        if (f != BoardFormat.continuous) expect(p.y, inInclusiveRange(0.2, 0.7));
      }
    });

    test('sizes stay between the smallest and the largest print', () {
      const p = NotePhoto(id: 'a', key: _key, page: 'p', x: 0, y: 0);
      expect(p.copyWith(width: 9).width, kNotebookPhotoMaxWidth);
      expect(p.copyWith(width: 0).width, kNotebookPhotoMinWidth);
    });
  });

  group('pinned frames: on the pen page', () {
    late NoteInk ink;
    late List<NoteInk> sent;

    Widget editor() => SizedBox.expand(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: StatefulBuilder(
          builder: (context, setState) => NotebookPenEditor(
            caption: 'الدرس ٣',
            blocks: const [_frame, NoteBlock(NoteBlockKind.paragraph, '⏱ 1:15')],
            ink: ink,
            keyboard: false,
            onInk: (i) => setState(() {
              sent.add(i);
              ink = i;
            }),
          ),
        ),
      ),
    );

    setUp(() {
      ink = NoteBoard.pinFrame(null, key: _key, id: 'ph1');
      sent = [];
    });

    testWidgets('the frame is a print on the page, not on the rail; a tap shows its handles', (tester) async {
      _size(tester, const Size(1000, 900));
      await tester.pumpWidget(layoutHost(editor()));
      await _pump(tester, 3);
      expect(find.byKey(const ValueKey('nb.photo.ph1')), findsOneWidget);
      expect(find.byType(NotebookFrameImage), findsNothing); // pinned: not on the rail too
      expect(find.byKey(const ValueKey('nb.photo.size.ph1')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('nb.photo.body.ph1')));
      await _pump(tester, 2);
      for (final h in ['size', 'turn', 'remove', 'view']) {
        expect(find.byKey(ValueKey('nb.photo.$h.ph1')), findsOneWidget, reason: h);
      }
    });

    testWidgets('a drag moves it (no stroke is drawn), the corner resizes it, the other corner turns it', (tester) async {
      _size(tester, const Size(1000, 900));
      await tester.pumpWidget(layoutHost(editor()));
      await _pump(tester, 3);
      final before = _photoOf(ink);
      final body = tester.getCenter(find.byKey(const ValueKey('nb.photo.body.ph1')));
      await _drag(tester, body, const Offset(60, 40));
      await _pump(tester, 2);
      final moved = _photoOf(sent.last);
      expect(moved.x, greaterThan(before.x));
      expect(moved.y, greaterThan(before.y));
      expect(NoteBoard.of(sent.last).items, isEmpty); // the board drew nothing under the finger
      // selected by the drag: its handles are there
      final size = tester.getCenter(find.byKey(const ValueKey('nb.photo.size.ph1')));
      final centre = tester.getCenter(find.byKey(const ValueKey('nb.photo.body.ph1')));
      await _drag(tester, size, (size - centre) * 0.5);
      await _pump(tester, 2);
      expect(_photoOf(sent.last).width, greaterThan(moved.width * 1.2));
      final turn = tester.getCenter(find.byKey(const ValueKey('nb.photo.turn.ph1')));
      await _drag(tester, turn, const Offset(0, 80));
      await _pump(tester, 2);
      expect((_photoOf(sent.last).turn - moved.turn).abs(), greaterThan(0.1));
    });

    testWidgets('take it off the page: it goes back to the rail, where "Pin it on the page" puts it back', (tester) async {
      _size(tester, const Size(1000, 900));
      await tester.pumpWidget(layoutHost(editor()));
      await _pump(tester, 3);
      await tester.tap(find.byKey(const ValueKey('nb.photo.body.ph1')));
      await _pump(tester, 2);
      await tester.tap(find.byKey(const ValueKey('nb.photo.remove.ph1')));
      await _pump(tester, 2);
      expect(NoteBoard.of(sent.last).photos, isEmpty);
      expect(find.byType(NotebookFrameImage), findsOneWidget);
      await tester.tap(find.byType(NotebookFrameImage));
      await _pump(tester, 3);
      await tester.tap(find.byKey(const ValueKey('nb.frame.pin')));
      await _pump(tester, 3);
      expect(NoteBoard.of(sent.last).photos.single.key, _key);
      expect(find.byType(NotebookFrameImage), findsNothing);
    });

    testWidgets('layout: the pen page with a selected print', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () {
          ink = NoteBoard.pinFrame(null, key: _key, id: 'ph1');
          return editor();
        },
        act: (tester) async => tester.tap(find.byKey(const ValueKey('nb.photo.body.ph1'))),
      );
    });

    testWidgets('layout: the print itself, small and large', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => const Center(
          child: Wrap(
            spacing: 24,
            children: [
              NotebookPhotoPrint(width: 90, label: '1:15'),
              NotebookPhotoPrint(width: 260, label: '12:34', lifted: true),
            ],
          ),
        ),
      );
    });
  });

  group('the captured frame', () {
    late FakeApi fake;
    late NotebookFakeStore store;
    setUp(() {
      mockRequestPlugins();
      store = NotebookFakeStore();
      fake = FakeApi(store.routes, latency: const Duration(milliseconds: 5))..install();
    });
    tearDown(() => fake.uninstall());

    test('from the full-screen button it is pinned on the lesson page\'s current board page', () async {
      final s = NotebookLessonSession(api: NotebookApi(), courseId: 41, subjectId: 3, lessonId: 7, lessonTitle: 'الدرس ٣');
      addTearDown(s.dispose);
      final f = await s.captureFrame(materialId: 90, at: const Duration(seconds: 75));
      final b = (store.pages[2]!['ink'] as Map)['b'] as Map;
      final ph = (b['ph'] as List).single as Map;
      expect(ph['k'], f.key);
      expect(ph['pg'], b['pg']);
      await s.captureFrame(materialId: 90, at: const Duration(seconds: 80));
      expect(((store.pages[2]!['ink'] as Map)['b'] as Map)['ph'], hasLength(2));
    });

    testWidgets('beside the video, the camera button pins the frame on the open page', (tester) async {
      _size(tester, const Size(1000, 900));
      store.pages.clear();
      final video = NotebookVideoLink(position: () => const Duration(seconds: 42), seek: (_) {}, materialId: 90);
      await tester.pumpWidget(layoutHost(SizedBox.expand(
        child: NotebookWorkspace(courseId: 41, subjectId: 3, lessonId: 7, video: video),
      )));
      await _pump(tester);
      await tester.tap(find.byKey(const ValueKey('nb.capture')));
      await _pump(tester, 4);
      expect(store.frames.single['material_id'], 90);
      expect(find.byType(NotebookPhotoPrint), findsOneWidget);
      await tester.pump(kNotebookAutosave);
      await _pump(tester);
      final saved = store.pages.values.single;
      expect(((saved['ink'] as Map)['b'] as Map)['ph'], hasLength(1));
      expect((saved['blocks'] as List).first['t'], 'img');
    });
  });

  group('full screen', () {
    late FakeApi fake;
    setUp(() {
      mockRequestPlugins();
      fake = FakeApi(NotebookFakeStore().routes, latency: const Duration(milliseconds: 5))..install();
    });
    tearDown(() => fake.uninstall());

    testWidgets('Ctrl+Shift+F calls it; plain F does not', (tester) async {
      var n = 0;
      await tester.pumpWidget(layoutHost(NotebookFullScreenKeys(onToggle: () => n++, child: const SizedBox())));
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      expect(n, 0);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(n, 1);
    });

    testWidgets('beside a video the bar has it, labelled; a phone-width bar the icon', (tester) async {
      var n = 0;
      _size(tester, const Size(1000, 900));
      await tester.pumpWidget(layoutHost(SizedBox.expand(
        child: NotebookWorkspace(
          courseId: 41,
          lessonId: 7,
          video: NotebookVideoLink(position: () => Duration.zero, seek: (_) {}),
          onFullScreen: () => n++,
        ),
      )));
      await _pump(tester);
      expect(find.descendant(of: find.byKey(const ValueKey('nb.fullscreen')), matching: find.text('nb_fs_enter')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('nb.fullscreen')));
      await _pump(tester, 2);
      expect(n, 1);
    });

    testWidgets('layout: the bar beside a video with the frame button and full screen', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => SizedBox.expand(
          child: NotebookWorkspace(
            courseId: 41,
            subjectId: 3,
            lessonId: 7,
            video: NotebookVideoLink(position: () => Duration.zero, seek: (_) {}, materialId: 90),
            onFullScreen: () {},
          ),
        ),
        frames: 6,
      );
    });

    testWidgets('the quick notes over the video offer it', (tester) async {
      var n = 0;
      final s = NotebookLessonSession(api: NotebookApi(), courseId: 41, lessonId: 7);
      addTearDown(s.dispose);
      _size(tester, const Size(900, 600));
      await tester.pumpWidget(layoutHost(NotebookQuickNotes(
        session: s,
        video: NotebookVideoLink(position: () => Duration.zero, seek: (_) {}),
        onClose: () {},
        onExpand: () => n++,
      )));
      await _pump(tester);
      await tester.tap(find.byKey(const ValueKey('nb.quick.expand')));
      expect(n, 1);
    });

    testWidgets('the full-screen page leaves with its own button', (tester) async {
      _size(tester, const Size(1000, 900));
      await tester.pumpWidget(layoutHost(Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => openNotebookFullScreen(context, courseId: 41, subjectTitle: 'الرياضيات'),
            child: const Text('open'),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await _pump(tester, 8);
      expect(find.byType(NotebookFullScreenPage), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('nb.fullscreen')));
      await _pump(tester, 8);
      expect(find.byType(NotebookFullScreenPage), findsNothing);
    });
  });

  group('the course page\'s dock', () {
    const spec = NotebookDockSpec(courseId: 41, subjectId: 3, subjectTitle: 'الرياضيات');
    Widget dock({bool min = false, VoidCallback? onClose}) => SizedBox.expand(
      child: NotebookDock(
        spec: spec,
        initiallyMinimized: min,
        onClose: onClose ?? () {},
        panel: const Center(child: Text('body')),
      ),
    );

    testWidgets('a wide window: the grip widens the panel (remembered), double tap resets it', (tester) async {
      _size(tester, const Size(1400, 900));
      await tester.pumpWidget(layoutHost(dock()));
      await _pump(tester, 3);
      final w0 = tester.getSize(find.byType(NotebookDockPanel)).width;
      expect(w0, kNotebookDockDefaultWidth);
      // Arabic: the panel is on the left, its start edge on its right; dragging that edge right widens it
      final grip = tester.getCenter(find.byType(NotebookDockGrip));
      await _drag(tester, grip, const Offset(120, 0));
      await _pump(tester, 3);
      final w1 = tester.getSize(find.byType(NotebookDockPanel)).width;
      expect(w1, closeTo(w0 + 120, 2));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getDouble(kNotebookDockWidthPref), closeTo(w1, 0.01));
      // never narrower than the smallest panel
      await _drag(tester, tester.getCenter(find.byType(NotebookDockGrip)), const Offset(-900, 0));
      await _pump(tester, 3);
      expect(tester.getSize(find.byType(NotebookDockPanel)).width, kNotebookDockMinWidth);
      await tester.tap(find.byType(NotebookDockGrip));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(find.byType(NotebookDockGrip));
      await _pump(tester, 4);
      expect(tester.getSize(find.byType(NotebookDockPanel)).width, kNotebookDockDefaultWidth);
    });

    testWidgets('shrink: a floating card that is dragged, snaps to a side and opens the panel again', (tester) async {
      _size(tester, const Size(1400, 900));
      await tester.pumpWidget(layoutHost(dock()));
      await _pump(tester, 3);
      await tester.tap(find.byKey(const ValueKey('nb.dock.shrink')));
      await _pump(tester, 4);
      final card = find.byType(NotebookDockCard);
      expect(card, findsOneWidget);
      // Arabic: the bottom start corner is the bottom left
      final at = tester.getRect(card);
      expect(at.left, lessThan(100));
      expect(at.bottom, greaterThan(800));
      // dragged past the middle: it snaps to the right side
      await _drag(tester, at.center, const Offset(900, -300));
      await _pump(tester, 6);
      final now = tester.getRect(card);
      expect(now.right, greaterThan(1300));
      expect(now.top, lessThan(at.top - 200));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList(kNotebookDockCardPref)?.first, '1.0');
      await tester.tap(find.byKey(const ValueKey('nb.dock.expand')));
      await _pump(tester, 4);
      expect(find.byType(NotebookDockCard), findsNothing);
      expect(find.text('body'), findsOneWidget);
    });

    testWidgets('a phone: the sheet over a scrim (a tap on it shrinks); the card closes the notebook', (tester) async {
      var closed = 0;
      _size(tester, const Size(360, 740));
      await tester.pumpWidget(layoutHost(dock(onClose: () => closed++)));
      await _pump(tester, 3);
      expect(find.byType(NotebookDockGrip), findsNothing);
      await tester.tapAt(const Offset(180, 20));
      await _pump(tester, 4);
      expect(find.byType(NotebookDockCard), findsOneWidget);
      final r = tester.getRect(find.byType(NotebookDockCard));
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(360));
      await tester.tap(find.byKey(const ValueKey('nb.dock.card.close')));
      await _pump(tester, 2);
      expect(closed, 1);
    });

    testWidgets('the header: Full screen with its words on a wide panel, the icon on a phone', (tester) async {
      _size(tester, const Size(1400, 900));
      await tester.pumpWidget(layoutHost(dock()));
      await _pump(tester, 3);
      expect(find.descendant(of: find.byKey(const ValueKey('nb.fullscreen')), matching: find.text('nb_fs_enter')), findsOneWidget);
      _size(tester, const Size(320, 640));
      await tester.pumpWidget(layoutHost(dock()));
      await _pump(tester, 3);
      expect(find.byKey(const ValueKey('nb.fullscreen')), findsOneWidget);
      expect(find.text('nb_fs_enter'), findsNothing);
    });

    testWidgets('the host opens it over the page, and the same notebook again brings a card back open', (tester) async {
      _size(tester, const Size(1400, 900));
      late BuildContext inner;
      await tester.pumpWidget(layoutHost(NotebookDockHost(
        child: Builder(builder: (context) {
          inner = context;
          return const SizedBox.expand();
        }),
      )));
      expect(openNotebookDock(inner, spec), isTrue);
      await _pump(tester, 6);
      expect(find.byType(NotebookDockPanel), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('nb.dock.shrink')));
      await _pump(tester, 4);
      expect(find.byType(NotebookDockCard), findsOneWidget);
      openNotebookDock(inner, spec);
      await _pump(tester, 4);
      expect(find.byType(NotebookDockCard), findsNothing);
    });

    testWidgets('layout: open, then shrunk', (tester) async {
      await expectNoLayoutErrors(tester, dock, act: (tester) async => tester.tap(find.byKey(const ValueKey('nb.dock.shrink'))));
    });

    testWidgets('layout: the card alone, a long title', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => Center(
          child: SizedBox(
            width: 288,
            height: kNotebookCardHeight,
            child: NotebookDockCard(title: 'دفتر الفيزياء الحديثة والكهرومغناطيسية', onExpand: () {}, onClose: () {}),
          ),
        ),
      );
    });
  });

  group('icons', () {
    testWidgets('every write button carries an icon', (tester) async {
      await tester.pumpWidget(layoutHost(NotebookWriteButtons(onType: () {}, onPen: () {})));
      expect(
        find.descendant(of: find.byKey(const ValueKey('nb.write.type')), matching: find.byIcon(Icons.note_add_outlined)),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
    });
  });
}
