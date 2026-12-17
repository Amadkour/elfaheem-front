// Accessibility of the course projects' workspace parts (F4): Flutter's guidelines (Android 48 × 48 and iOS 44 × 44
// tap targets, a label on every tappable node, WCAG text contrast) on the key bar, the run panel, the file tree and
// the header, in Arabic and English. The same rules as test/ui/a11y_guidelines_test.dart, on plain values.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/projects/prj_models.dart';
import 'package:flutter_education_app/features/courses/projects/workspace/prj_draft_store.dart';
import 'package:flutter_education_app/features/courses/projects/workspace/prj_file_tree.dart';
import 'package:flutter_education_app/features/courses/projects/workspace/prj_key_bar.dart';
import 'package:flutter_education_app/features/courses/projects/workspace/prj_run_panel.dart';
import 'package:flutter_education_app/features/courses/projects/workspace/prj_runner.dart';
import 'package:flutter_education_app/features/courses/projects/workspace/prj_workspace_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_harness.dart';
import 'prj_ws_data.dart';

Future<void> _check(WidgetTester tester, Widget Function() build) async {
  final handle = tester.ensureSemantics();
  final prev = AppConfig.lang;
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1000, 900);
  addTearDown(() {
    AppConfig.lang = prev;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  for (final lang in const ['ar', 'en']) {
    AppConfig.lang = lang;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(layoutHost(build(), scale: 1));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline), reason: lang);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline), reason: lang);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline), reason: lang);
    await expectLater(tester, meetsGuideline(textContrastGuideline), reason: lang);
  }
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
  handle.dispose();
}

void main() {
  testWidgets('key bar', (tester) async {
    await _check(tester, () => Align(alignment: Alignment.bottomCenter, child: PrjKeyBar(onInsert: (_) {}, onUndo: () {}, onRedo: () {})));
  });

  testWidgets('run panel: a finished run and «not available»', (tester) async {
    final stdin = TextEditingController(text: '1 2 3');
    addTearDown(stdin.dispose);
    for (final v in [
      PrjRunView.of(const PrjRunDone(PrjRunResult(stdout: 'hello\n', timeMs: 40, exitCode: 0))),
      PrjRunView.of(const PrjRunDone(PrjRunResult(status: PrjRunStatus.compileError, compileOutput: 'error: x'))),
      PrjRunView.of(const PrjRunUnavailable()),
    ]) {
      await _check(tester, () => PrjRunPanel(view: v, stdin: stdin, onRun: () {}));
    }
  });

  testWidgets('file tree', (tester) async {
    await _check(
      tester,
      () => SizedBox(
        width: 280,
        child: PrjFileTree(
          files: const [
            PrjWorkspaceFile(path: 'main.py', rev: 1),
            PrjWorkspaceFile(path: 'report.md', kind: 'doc', rev: 1),
            PrjWorkspaceFile(path: 'data/a.csv', kind: 'upload', mime: 'text/csv'),
          ],
          selectedPath: 'main.py',
          unsaved: const {'report.md'},
          canUpload: true,
          onOpen: (_) {},
          onNew: () {},
          onUpload: () {},
          onRename: (_) {},
          onDelete: (_) {},
        ),
      ),
    );
  });

  testWidgets('header', (tester) async {
    await _check(
      tester,
      () => Align(
        alignment: Alignment.topCenter,
        child: PrjWorkspaceHeader(
          title: 'Weather data',
          dueAt: DateTime.utc(2026, 12, 30, 18),
          members: wsMembers,
          saveState: PrjSaveState.offline,
          onBack: () {},
          onRun: () {},
          onSubmit: () {},
          onVersions: () {},
          onFiles: () {},
        ),
      ),
    );
  });
}
