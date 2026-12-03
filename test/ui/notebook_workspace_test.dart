// The notebook workspace (D-1940): pages as tabs, two side by side, saved while the student writes, and the video's
// time written into a note and tapped back. Layout at every harness size; the behaviour over the fake store.

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/live/room/whiteboard/board_stage.dart' show WhiteboardStage;
import 'package:flutter_education_app/features/notebook/notebook_models.dart';
import 'package:flutter_education_app/features/notebook/notebook_paper.dart';
import 'package:flutter_education_app/features/notebook/notebook_workspace.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../support/redesign/sb_notebook_fakes.dart';
import 'layout_harness.dart';

Duration _at = const Duration(minutes: 12, seconds: 34);
final List<Duration> _seeks = [];

final _video = NotebookVideoLink(position: () => _at, seek: _seeks.add, lessonTitle: 'الدوال اللوغاريتمية');

Widget _workspace({bool video = false, bool spread = true}) => SizedBox.expand(
  child: NotebookWorkspace(courseId: 41, subjectId: 3, lessonId: video ? 7 : null, video: video ? _video : null, allowSpread: spread),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  group('time stamps', () {
    test('a time is written and read back', () {
      expect(notebookStampTime(const Duration(minutes: 3, seconds: 5)), '3:05');
      expect(notebookStampTime(const Duration(hours: 1, minutes: 2, seconds: 3)), '1:02:03');
      final line = notebookStamped(const Duration(minutes: 12, seconds: 34), 'قاعدة الضرب');
      expect(line, '⏱ 12:34 قاعدة الضرب');
      final s = notebookStampOf(line)!;
      expect(s.at, const Duration(minutes: 12, seconds: 34));
      expect(s.label, '12:34');
      expect(s.rest, 'قاعدة الضرب');
      expect(notebookStampOf('⏱ 1:02:03')!.at, const Duration(hours: 1, minutes: 2, seconds: 3));
      expect(notebookStampOf('ملاحظة عادية'), isNull);
      expect(notebookStampOf('12:34 بدون العلامة'), isNull);
    });

    testWidgets('the chip on the paper seeks the video', (tester) async {
      _seeks.clear();
      await tester.pumpWidget(layoutHost(NotebookSeekScope(
        seek: _seeks.add,
        child: const NotebookBlockView(block: NoteBlock(NoteBlockKind.paragraph, '⏱ 4:10 المثال الثاني')),
      )));
      expect(find.text('4:10'), findsOneWidget);
      expect(find.text('المثال الثاني'), findsOneWidget);
      await tester.tap(find.byType(NotebookStampChip));
      expect(_seeks, [const Duration(minutes: 4, seconds: 10)]);
    });
  });

  group('workspace', () {
    late FakeApi fake;
    late NotebookFakeStore store;
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      mockRequestPlugins();
      store = NotebookFakeStore();
      fake = FakeApi(store.routes, latency: const Duration(milliseconds: 10))..install();
    });
    tearDown(() => fake.uninstall());

    testWidgets('layout: the page grid, an open page, and beside a video', (tester) async {
      await expectNoLayoutErrors(tester, _workspace);
      await expectNoLayoutErrors(tester, () => _workspace(video: true));
      await expectNoLayoutErrors(tester, () {
        store.pages.clear();
        return _workspace();
      });
    });

    testWidgets('pages open as tabs, two side by side on a wide screen', (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(layoutHost(_workspace()));
      await _settle(tester);
      // there are pages: the grid first
      expect(find.byKey(const ValueKey('nb.grid')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('nb.new')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('nb.new')));
      await _settle(tester);
      expect(find.text('nb_ws_new_page'), findsNWidgets(2));
      // two open pages, wide: both boards are on screen (a new page opens on the pen, D-1961)
      expect(find.byType(WhiteboardStage), findsNWidgets(2));
      await tester.tap(find.byKey(const ValueKey('nb.spread')));
      await _settle(tester);
      expect(find.byType(WhiteboardStage), findsOneWidget);
    });

    testWidgets('what is typed is saved by itself, under the lesson, with the video time', (tester) async {
      _at = const Duration(minutes: 1, seconds: 5);
      store.pages.clear();
      await tester.pumpWidget(layoutHost(_workspace(video: true)));
      await _settle(tester);
      // beside a video with no page for the lesson: a new page, titled with the lesson, on the pen: the keyboard
      await tester.tap(find.text('sb_nb_mode_type'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('nb.stamp')));
      await tester.pump();
      final stamped = tester.widget<TextField>(find.byType(TextField)).controller!.text;
      expect(stamped, '⏱ 1:05 ');
      await tester.enterText(find.byType(TextField), '$stampedأهم قاعدة');
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '⏱ 1:05 أهم قاعدة');
      expect(find.text('nb_ws_saving'), findsOneWidget);
      await tester.pump(kNotebookAutosave);
      await _settle(tester);
      expect(find.text('nb_ws_saved'), findsOneWidget);
      final saved = store.pages.values.single;
      expect(saved['lesson_id'], 7);
      expect(saved['title'], 'الدوال اللوغاريتمية');
      expect((saved['blocks'] as List).single, {'t': 'p', 'x': '⏱ 1:05 أهم قاعدة'});
      // more typing updates the same page
      await tester.enterText(find.byType(TextField), '⏱ 1:05 أهم قاعدة في الدرس');
      await tester.pump(kNotebookAutosave);
      await _settle(tester);
      expect(store.pages, hasLength(1));
      expect(((store.pages.values.single['blocks'] as List).single as Map)['x'], '⏱ 1:05 أهم قاعدة في الدرس');
    });

    testWidgets('closing the page while it waits to save still saves it', (tester) async {
      store.pages.clear();
      await tester.pumpWidget(layoutHost(_workspace(video: true)));
      await _settle(tester);
      await tester.tap(find.text('sb_nb_mode_type'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'سطر أخير');
      await tester.pumpWidget(layoutHost(const SizedBox()));
      await _settle(tester);
      expect(store.pages, hasLength(1));
    });
  });
}
