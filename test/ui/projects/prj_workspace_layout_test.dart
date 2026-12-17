// The course projects' workspace (F4, D-2763 – D-2766) on a phone (320), a tablet (800) and a wide window (1400),
// in Arabic and English, text × 1.3: the page in every state (code, document, upload, locked, no team, error,
// closed), the header, the run panel's states (idle, running, every finished status, «غير متاح الآن», wait,
// failed; tall and short), the key bar, the conflict sheet, the versions list, the document editor and the
// markdown view (raw HTML stays text, unsafe links do nothing). The code editor is left-to-right inside an Arabic
// page.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/courses/projects/prj_api.dart';
import 'package:flutter_education_app/features/courses/projects/prj_models.dart';
import 'package:flutter_education_app/features/courses/projects/workspace/prj_code_editor.dart';
import 'package:flutter_education_app/features/courses/projects/workspace/prj_doc_editor.dart';
import 'package:flutter_education_app/features/courses/projects/workspace/prj_draft_store.dart';
import 'package:flutter_education_app/features/courses/projects/workspace/prj_file_tree.dart';
import 'package:flutter_education_app/features/courses/projects/workspace/prj_key_bar.dart';
import 'package:flutter_education_app/features/courses/projects/workspace/prj_markdown_view.dart';
import 'package:flutter_education_app/features/courses/projects/workspace/prj_run_panel.dart';
import 'package:flutter_education_app/features/courses/projects/workspace/prj_runner.dart';
import 'package:flutter_education_app/features/courses/projects/workspace/prj_versions_sheet.dart';
import 'package:flutter_education_app/features/courses/projects/workspace/prj_workspace_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../layout_harness.dart';
import 'prj_ws_data.dart';

/// [expectNoLayoutErrors] plus the tablet width the workspace switches at (the harness has 320 and 1400).
Future<void> _allSizes(WidgetTester tester, Widget Function() build, {bool scaffold = true, Future<void> Function(WidgetTester)? act}) async {
  await expectNoLayoutErrors(tester, build, scaffold: scaffold, act: act);
  final prev = AppConfig.lang;
  addTearDown(() {
    AppConfig.lang = prev;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  for (final lang in layoutLangs) {
    AppConfig.lang = lang;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 900);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(layoutHost(build(), scaffold: scaffold));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (act != null) {
      await act(tester);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }
    expect(tester.takeException(), isNull, reason: 'layout error at 800x900 / $lang');
  }
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 2));
}

const _ok = PrjRunResult(stdout: 'المتوسط: 12.5\nline two\n', timeMs: 41, exitCode: 0);

void main() {
  setUp(() {
    AppConfig.lang = 'ar';
    SharedPreferences.setMockInitialValues({});
  });

  group('page', () {
    Widget page(PrjWorkspacePageArgs a) => PrjWorkspacePage(
          courseId: 3,
          projectId: 7,
          api: a.api,
          me: a.me,
          drafts: PrjDraftStore(),
          listenLive: false,
        );

    testWidgets('a Python + document project, main.py open', (tester) async {
      await _allSizes(tester, () => page(PrjWorkspacePageArgs(wsApi())), scaffold: false);
    });

    testWidgets('the document open (report.md)', (tester) async {
      await _allSizes(tester, () => page(PrjWorkspacePageArgs(wsApi(files: {'report.md': wsMarkdown}, me: wsMe(kinds: const ['document', 'files'])))),
          scaffold: false);
    });

    testWidgets('C++, many files in folders, an upload, and no file open yet', (tester) async {
      final api = wsApi(
        files: {for (var i = 0; i < 18; i++) 'src/module_with_a_long_name_$i.cpp': 'int f$i() { return $i; }\n'},
        me: wsMe(kinds: const ['cpp', 'files']),
      );
      await _allSizes(tester, () => page(PrjWorkspacePageArgs(api)), scaffold: false);
    });

    testWidgets('empty workspace, a closed project (read-only), the deadline in a few hours', (tester) async {
      await _allSizes(tester, () => page(PrjWorkspacePageArgs(wsApi(files: {}), me: wsMe(status: PrjStatus.closed))), scaffold: false);
      await _allSizes(
        tester,
        () => page(PrjWorkspacePageArgs(wsApi(), me: wsMe(due: DateTime.now().toUtc().add(const Duration(hours: 5))))),
        scaffold: false,
      );
    });

    testWidgets('locked, no team, a load error', (tester) async {
      await _allSizes(tester, () => page(PrjWorkspacePageArgs(wsApi(me: const PrjMeLocked(PrjLockedCard(id: 7, position: 1))))), scaffold: false);
      await _allSizes(tester, () => page(PrjWorkspacePageArgs(wsApi(), me: wsMe(team: false))), scaffold: false);
      await _allSizes(
        tester,
        () => page(PrjWorkspacePageArgs(wsApi()..error = const ApiException(statusCode: 409, message: 'x', code: 'not_in_team'))),
        scaffold: false,
      );
    });

    testWidgets('run on a phone switches to the output; «غير متاح الآن» on 503', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetPhysicalSize);
      final api = wsApi();
      final runner = _FixedRunner(const PrjRunUnavailable());
      await tester.pumpWidget(layoutHost(
        PrjWorkspacePage(courseId: 3, projectId: 7, api: api, drafts: PrjDraftStore(), runner: runner, listenLive: false),
        scaffold: false,
      ));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(PrjCodeEditor), findsOneWidget);
      expect(find.byKey(const ValueKey('prj.ws.fab')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('prj.ws.fab')));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(runner.requests.single.entry, 'main.py');
      expect(runner.requests.single.language, PrjRunLanguage.python);
      expect(find.text('غير متاح الآن'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });
  });

  testWidgets('typing in the document saves once, 2 s after the last key (wide, side by side)', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 900);
    addTearDown(tester.view.resetPhysicalSize);
    final api = wsApi(files: {'report.md': '# x'}, me: wsMe(kinds: const ['document']));
    await tester.pumpWidget(layoutHost(
      PrjWorkspacePage(courseId: 3, projectId: 7, api: api, drafts: PrjDraftStore(), listenLive: false),
      scaffold: false,
    ));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.enterText(find.byKey(const ValueKey('prj.doc.field')), '# y');
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byKey(const ValueKey('prj.doc.field')), '# yz');
    await tester.pump(const Duration(seconds: 1));
    expect(api.calls.where((c) => c.startsWith('saveFile')), isEmpty);
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pump();
    expect(api.calls.where((c) => c.startsWith('saveFile')), ['saveFile(3,7,report.md,3)']);
    expect(api.store['report.md'], '# yz');
    expect(find.text('حُفظ قبل لحظات'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  group('header', () {
    testWidgets('every save state, five members, a long title, read-only note', (tester) async {
      for (final s in PrjSaveState.values) {
        await expectNoLayoutErrors(
          tester,
          () => PrjWorkspaceHeader(
            title: wsMe().project.title,
            dueAt: DateTime.utc(2026, 12, 30, 18),
            members: wsMembers,
            saveState: s,
            savedAt: DateTime.now().subtract(const Duration(minutes: 5)),
            onBack: () {},
            onRun: () {},
            onSubmit: () {},
            submitPrimary: s == PrjSaveState.saving,
            submitLabel: 'أعِد التسليم',
            onVersions: () {},
            onFiles: () {},
            readOnlyNote: s == PrjSaveState.error ? 'المشروع مغلق — للقراءة فقط' : null,
          ),
        );
      }
    });
  });

  group('run panel', () {
    final views = <String, PrjRunView>{
      'idle': const PrjRunView.idle(),
      'running': const PrjRunView.running(),
      'ok': PrjRunView.of(const PrjRunDone(_ok)),
      'long': PrjRunView.of(PrjRunDone(PrjRunResult(stdout: List.generate(200, (i) => 'row $i ${'x' * 120}').join('\n'), timeMs: 900, exitCode: 0))),
      'compile': PrjRunView.of(const PrjRunDone(PrjRunResult(status: PrjRunStatus.compileError, compileOutput: "main.cpp:3:5: error: expected ';' before 'return'"))),
      'runtime': PrjRunView.of(const PrjRunDone(PrjRunResult(status: PrjRunStatus.runtimeError, stderr: 'Traceback (most recent call last):\n  ZeroDivisionError', exitCode: 1, timeMs: 12))),
      'timeout': PrjRunView.of(const PrjRunDone(PrjRunResult(status: PrjRunStatus.timeout, exitCode: 137, timeMs: 6000))),
      'memory': PrjRunView.of(const PrjRunDone(PrjRunResult(status: PrjRunStatus.memory, exitCode: 137))),
      'output': PrjRunView.of(const PrjRunDone(PrjRunResult(status: PrjRunStatus.outputLimit, stdout: 'y\ny\n', truncated: true, exitCode: 0))),
      'silent': PrjRunView.of(const PrjRunDone(PrjRunResult(exitCode: 0))),
      'unavailable': PrjRunView.of(const PrjRunUnavailable()),
      'off': PrjRunView.of(const PrjRunUnavailable(switchedOff: true)),
      'wait': PrjRunView.of(const PrjRunWait(busy: false, retryAfter: Duration(seconds: 40))),
      'busy': PrjRunView.of(const PrjRunWait(busy: true)),
      'failed': PrjRunView.of(const PrjRunFailed('إحدى القيم غير صحيحة — راجع الحقول وأعد المحاولة مرة أخرى')),
    };
    for (final e in views.entries) {
      testWidgets('${e.key}: tall and short', (tester) async {
        final stdin = TextEditingController(text: '1 2 3\n4');
        addTearDown(stdin.dispose);
        await expectNoLayoutErrors(tester, () => PrjRunPanel(view: e.value, stdin: stdin, onRun: () {}, runHint: 'يبدأ من main.py'));
        await expectNoLayoutErrors(
          tester,
          () => SizedBox(height: 220, child: PrjRunPanel(view: e.value, stdin: stdin, onRun: () {}, showRunButton: false)),
        );
      });
    }

    test('503 / 501 / feature_disabled are «not available», 429 waits, the rest is a sentence', () {
      AppConfig.lang = 'en';
      expect(prjRunOutcomeOf(const ApiException(statusCode: 503, message: 'x', code: 'runner_unavailable')), isA<PrjRunUnavailable>());
      expect(prjRunOutcomeOf(const ApiException(statusCode: 501, message: 'x', code: 'not_implemented')), isA<PrjRunUnavailable>());
      expect(prjRunOutcomeOf(const ApiException(statusCode: 503, message: 'x')), isA<PrjRunUnavailable>());
      final off = prjRunOutcomeOf(const ApiException(statusCode: 403, message: 'x', code: 'feature_disabled'));
      expect(off, isA<PrjRunUnavailable>());
      expect((off as PrjRunUnavailable).switchedOff, isTrue);
      final wait = prjRunOutcomeOf(const ApiException(statusCode: 429, message: 'x', code: 'run_rate_limited', body: {
        'detail': {'code': 'run_rate_limited', 'retry_after': 30, 'scope': 'minute'},
      }));
      expect((wait as PrjRunWait).retryAfter, const Duration(seconds: 30));
      expect(wait.busy, isFalse);
      final failed = prjRunOutcomeOf(const ApiException(statusCode: 422, message: 'bad', code: 'invalid', body: {
        'detail': {'code': 'invalid', 'field': 'entry', 'message': 'م', 'message_en': 'No main.py'},
      }));
      expect((failed as PrjRunFailed).message, 'No main.py');
    });
  });

  group('editors', () {
    testWidgets('the code editor is left-to-right inside an Arabic page', (tester) async {
      AppConfig.lang = 'ar';
      final c = prjCodeController(wsPython);
      addTearDown(c.dispose);
      await tester.pumpWidget(layoutHost(PrjCodeEditor(controller: c, language: 'python', onRun: () {})));
      await tester.pump(const Duration(milliseconds: 100));
      final page = tester.element(find.byType(PrjCodeEditor));
      expect(Directionality.of(page), TextDirection.rtl);
      expect(Directionality.of(tester.element(find.byType(CodeEditor))), TextDirection.ltr);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('code editor and read-only code view: no overflow', (tester) async {
      await _allSizes(tester, () => PrjCodeEditor(controller: prjCodeController(wsPython), language: 'python'));
      await _allSizes(tester, () => const PrjCodeView(code: 'int main() {\n  return 0;\n}\n', language: 'cpp'));
    });

    testWidgets('key bar', (tester) async {
      final typed = <String>[];
      await expectNoLayoutErrors(tester, () => Align(alignment: Alignment.bottomCenter, child: PrjKeyBar(onInsert: typed.add, onUndo: () {}, onRedo: () {}, canRedo: false)));
      AppConfig.lang = 'ar';
      await tester.pumpWidget(layoutHost(Align(alignment: Alignment.bottomCenter, child: PrjKeyBar(onInsert: typed.add))));
      await tester.tap(find.byKey(const ValueKey('prj.key.{')));
      await tester.tap(find.byKey(const ValueKey('prj.key.tab')));
      expect(typed, ['{', '    ']);
      expect(Directionality.of(tester.element(find.byKey(const ValueKey('prj.key.{')))), TextDirection.ltr);
    });

    testWidgets('document editor: edit, preview, side by side', (tester) async {
      final c = TextEditingController(text: wsMarkdown);
      addTearDown(c.dispose);
      await _allSizes(tester, () => PrjDocEditor(controller: c, attachments: wsMe().project.attachments));
      await _allSizes(
        tester,
        () => PrjDocEditor(controller: TextEditingController()),
        act: (t) async {
          final edit = find.text(AppConfig.lang == 'ar' ? 'تحرير' : 'Edit');
          if (edit.evaluate().isNotEmpty) await t.tap(edit.first);
        },
      );
      await _allSizes(tester, () => PrjDocEditor(controller: c, readOnly: true));
    });

    test('the toolbar writes markdown', () {
      AppConfig.lang = 'en';
      final c = TextEditingController(text: 'hello world');
      c.selection = const TextSelection(baseOffset: 6, extentOffset: 11);
      PrjMarkdownEdit.wrap(c, '**', '**', 'bold');
      expect(c.text, 'hello **world**');
      c.selection = const TextSelection.collapsed(offset: 3);
      PrjMarkdownEdit.prefixLines(c, '## ');
      expect(c.text, '## hello **world**');
      PrjMarkdownEdit.insertBlock(c, '```\nx\n```');
      expect(c.text, '## hello **world**\n\n```\nx\n```\n');
      final empty = TextEditingController();
      PrjMarkdownEdit.wrap(empty, '*', '*', 'italic');
      expect(empty.text, '*italic*');
      expect(empty.selection, const TextSelection(baseOffset: 1, extentOffset: 7));
      expect(prjAttachmentIdOf(prjAttachmentSrc(11)), 11);
      expect(prjAttachmentIdOf('https://x/y.png'), isNull);
    });
  });

  group('markdown view', () {
    testWidgets('every block, both directions, no overflow', (tester) async {
      await _allSizes(
        tester,
        () => SingleChildScrollView(
          child: PrjMarkdownView(data: wsMarkdown, imageUrl: (src) => src == prjAttachmentSrc(11) ? 'https://cdn.example/chart.png' : null),
        ),
      );
    });

    testWidgets('raw HTML is plain text; unsafe links and images do nothing', (tester) async {
      AppConfig.lang = 'en';
      final opened = <Uri>[];
      await tester.pumpWidget(layoutHost(SingleChildScrollView(child: PrjMarkdownView(data: wsMarkdown, onOpenLink: opened.add, selectable: false)), scale: 1));
      await tester.pump();
      final all = tester.widgetList<RichText>(find.byType(RichText)).map((r) => r.text.toPlainText()).join('\n');
      expect(all, contains('<script>alert("x")</script>'));
      expect(all, contains('<img src=x onerror=alert(1)>'));
      expect(all, contains('[remote]')); // an image not from the attachments shows its alt text
      // exactly the two safe links and the outside image (a link, never fetched) carry a recognizer
      var taps = 0;
      for (final r in tester.widgetList<RichText>(find.byType(RichText))) {
        r.text.visitChildren((s) {
          if (s is TextSpan && s.recognizer != null) taps++;
          return true;
        });
      }
      expect(taps, 3);
      expect(find.byType(Image), findsNothing);
      TapGestureRecognizer? remote;
      for (final r in tester.widgetList<RichText>(find.byType(RichText))) {
        r.text.visitChildren((s) {
          if (s is TextSpan && s.text == '[remote]') remote = s.recognizer as TapGestureRecognizer?;
          return true;
        });
      }
      remote!.onTap!(); // below the fold: the span's own recognizer
      expect(opened.map((u) => '$u'), ['https://evil.example/x.png']);
      opened.clear();
      await tester.tapOnText(find.textRange.ofSubstring('unsafe one'));
      expect(opened, isEmpty);
      await tester.tapOnText(find.textRange.ofSubstring('safe link'));
      expect(opened.map((u) => '$u'), ['https://alfheemacademy.com']);
      // a Latin paragraph reads left to right inside the English page, an Arabic one right to left
      final ar = tester.widgetList<RichText>(find.byType(RichText)).firstWhere((r) => r.text.toPlainText().startsWith('هذا'));
      expect(ar.textDirection, TextDirection.rtl);
      // a resolver is asked for attachments only: the outside image stays a link even if it would answer https
      final asked = <String>[];
      await tester.pumpWidget(layoutHost(
          SingleChildScrollView(
              child: PrjMarkdownView(data: wsMarkdown, selectable: false, imageUrl: (src) => (asked..add(src)).isEmpty ? null : 'https://cdn.example/$src')),
          scale: 1));
      await tester.pump();
      expect(asked, [prjAttachmentSrc(11)]);
      expect(find.byType(Image), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    test('safe links: https with a host and mailto only', () {
      expect(prjSafeLink('https://alfheemacademy.com/x'), isNotNull);
      expect(prjSafeLink('mailto:a@b.c'), isNotNull);
      for (final bad in ['javascript:alert(1)', 'JavaScript:alert(1)', 'http://x.y', 'data:text/html,hi', 'file:///etc/passwd', '/c/12', 'https://', 'mailto:', '', 'intent://x']) {
        expect(prjSafeLink(bad), isNull, reason: bad);
      }
      expect(prjTextDirection('  123 مرحبا'), TextDirection.rtl);
      expect(prjTextDirection('(1) Hello مرحبا'), TextDirection.ltr);
      expect(prjTextDirection('123 -- !'), isNull);
    });
  });

  group('sheets and lists', () {
    testWidgets('conflict sheet: a newer copy and a deleted file', (tester) async {
      for (final theirs in const [
        PrjFileConflict(rev: 5, by: PrjPerson(id: 2, name: 'Mariam Abdelrahman Khalil'), content: wsPython),
        PrjFileConflict(rev: 0, deleted: true),
      ]) {
        await expectNoLayoutErrors(
          tester,
          () => SingleChildScrollView(
            child: PrjConflictPanel(path: 'src/very/long/folder/name/main_program_file.py', mine: wsPython * 3, theirs: theirs, onKeepMine: () {}, onTakeTheirs: () {}),
          ),
        );
      }
    });

    testWidgets('versions list: empty, many, busy, read-only', (tester) async {
      final many = PrjVersionsBody(items: [
        for (var i = 0; i < 12; i++)
          PrjVersion(
            id: i,
            label: i.isEven ? 'قبل إضافة الرسوم البيانية والجداول الخاصة بالمحافظات $i' : '',
            auto: i.isOdd,
            createdAt: DateTime.utc(2026, 12, 17, 10, i),
            createdBy: const PrjPerson(id: 1, name: 'عبد الرحمن محمد السيد'),
            files: i,
            size: 1000 * i,
          ),
      ]);
      for (final (body, busy, ro) in [(const PrjVersionsBody(), false, false), (many, false, false), (many, true, false), (many, false, true)]) {
        await expectNoLayoutErrors(
          tester,
          () => SingleChildScrollView(child: PrjVersionsList(body: body, busy: busy, readOnly: ro, onSave: (_) async {}, onRestore: (_) {})),
        );
      }
    });

    testWidgets('file tree: folders, unsaved, uploads, full quota', (tester) async {
      final files = [
        const PrjWorkspaceFile(path: 'main.py', language: 'python', rev: 2, size: 1200),
        const PrjWorkspaceFile(path: 'report.md', kind: 'doc', rev: 1),
        const PrjWorkspaceFile(path: 'data/very_long_file_name_for_the_weather_dataset_2016_2026.csv', kind: 'upload', mime: 'text/csv', size: 4000000),
        const PrjWorkspaceFile(path: 'data/chart.png', kind: 'upload', mime: 'image/png'),
        for (var i = 0; i < 16; i++) PrjWorkspaceFile(path: 'src/m$i.py', rev: 1),
      ];
      await _allSizes(
        tester,
        () => PrjFileTree(
          files: files,
          selectedPath: 'main.py',
          unsaved: const {'main.py', 'src/m3.py'},
          canUpload: true,
          usedBytes: 5200000,
          maxBytes: 300 * 1024 * 1024,
          onOpen: (_) {},
          onNew: () {},
          onUpload: () {},
          onRename: (_) {},
          onDelete: (_) {},
        ),
      );
      AppConfig.lang = 'en';
      expect(prjPathError('main.py'), isNull);
      expect(prjPathError('src/a b.cpp'), isNull);
      for (final bad in ['', '/etc/x', '.env', 'a/../b', 'ملف.py', 'a/', 'x' * 121]) {
        expect(prjPathError(bad), isNotNull, reason: bad);
      }
      expect(prjPathError('main.py', taken: const ['main.py']), isNotNull);
    });
  });

  test('save line and the worst state', () {
    AppConfig.lang = 'ar';
    expect(prjSaveLabel(PrjSaveState.saved, savedAt: DateTime.now()).$1, 'حُفظ قبل لحظات');
    expect(prjSaveLabel(PrjSaveState.offline).$1, 'غير متصل — محفوظ على الجهاز');
    expect(prjWorstState([PrjSaveState.saved, PrjSaveState.dirty, PrjSaveState.offline]), PrjSaveState.offline);
    expect(prjWorstState([PrjSaveState.saved, PrjSaveState.conflict, PrjSaveState.saving]), PrjSaveState.conflict);
    expect(prjWorstState(const []), PrjSaveState.saved);
  });

}

class PrjWorkspacePageArgs {
  PrjWorkspacePageArgs(this.api, {this.me});
  final FakePrjApi api;
  final PrjMeUnlocked? me;
}

class _FixedRunner implements PrjRunner {
  _FixedRunner(this.outcome);
  final PrjRunOutcome outcome;
  final requests = <PrjRunRequest>[];
  @override
  Future<PrjRunOutcome> run(PrjRunRequest request) async {
    requests.add(request);
    return outcome;
  }
}
