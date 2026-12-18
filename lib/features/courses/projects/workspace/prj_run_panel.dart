// lib/features/courses/projects/workspace/prj_run_panel.dart — the run panel of the workspace (D-2764): «المخرجات»
// (what the program printed, plain selectable text, never markup), the status chip («تم» · «خطأ ترجمة» · «خطأ
// تشغيل» · «تجاوز الوقت» · «تجاوز الذاكرة» · «تجاوز حد المخرجات»), the time, «نسخ المخرجات», and «المدخلات» (stdin).
// Code, console and stdin are left-to-right inside an Arabic page.
//
//   PrjRunPanel(view: PrjRunView.of(outcome), stdin: _stdin, onRun: _run)     plain values: no API, no provider
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_code_theme.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

import '../prj_models.dart';
import 'prj_runner.dart';

enum PrjRunPhase { idle, running, done, unavailable, wait, failed }

/// What the panel draws: one phase and what goes with it.
@immutable
class PrjRunView {
  const PrjRunView._(this.phase, {this.result, this.message, this.retryAfter, this.switchedOff = false, this.busy = false});

  const PrjRunView.idle() : this._(PrjRunPhase.idle);
  const PrjRunView.running() : this._(PrjRunPhase.running);

  factory PrjRunView.of(PrjRunOutcome o) => switch (o) {
        PrjRunDone(:final result) => PrjRunView._(PrjRunPhase.done, result: result),
        PrjRunUnavailable(:final switchedOff) => PrjRunView._(PrjRunPhase.unavailable, switchedOff: switchedOff),
        PrjRunWait(:final busy, :final retryAfter) => PrjRunView._(PrjRunPhase.wait, busy: busy, retryAfter: retryAfter),
        PrjRunFailed(:final message) => PrjRunView._(PrjRunPhase.failed, message: message),
      };

  final PrjRunPhase phase;
  final PrjRunResult? result;
  final String? message;
  final Duration? retryAfter;
  final bool switchedOff;
  final bool busy;
}

/// The chip of a finished run: its words and tone.
(String, AppTone) prjRunStatusChip(PrjRunStatus s) => switch (s) {
      PrjRunStatus.ok => (t('تم', 'Done'), AppTone.success),
      PrjRunStatus.compileError => (t('خطأ ترجمة', 'Compile error'), AppTone.danger),
      PrjRunStatus.runtimeError => (t('خطأ تشغيل', 'Runtime error'), AppTone.danger),
      PrjRunStatus.timeout => (t('تجاوز الوقت', 'Time limit'), AppTone.warning),
      PrjRunStatus.memory => (t('تجاوز الذاكرة', 'Memory limit'), AppTone.warning),
      PrjRunStatus.outputLimit => (t('تجاوز حد المخرجات', 'Output limit'), AppTone.warning),
    };

class PrjRunPanel extends StatelessWidget {
  const PrjRunPanel({
    super.key,
    required this.view,
    required this.stdin,
    this.onRun,
    this.runHint,
    this.showRunButton = true,
    this.readOnly = false,
  });

  final PrjRunView view;
  final TextEditingController stdin;

  /// Null = nothing to run (no runnable file open, or the person cannot run).
  final VoidCallback? onRun;

  /// What a run starts from («يبدأ من main.py»), under the button.
  final String? runHint;

  /// The page header already carries «تشغيل» on wide windows: the panel's own button is for the phone tab.
  final bool showRunButton;
  final bool readOnly;

  /// Below this height the panel scrolls as one list (a docked panel on a short window).
  static const double _columnMin = 320;
  static const double _consoleMin = 160;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(builder: (context, box) {
      final roomy = box.hasBoundedHeight && box.maxHeight >= _columnMin;
      final head = _Head(view: view);
      final console = _Console(view: view);
      final input = _Stdin(controller: stdin, readOnly: readOnly);
      final run = showRunButton
          ? Padding(
              padding: const EdgeInsets.only(top: AppSpace.sm),
              child: AppButton.primary(
                key: const ValueKey('prj.run.panel.run'),
                label: t('تشغيل', 'Run'),
                icon: Icons.play_arrow_rounded,
                busy: view.phase == PrjRunPhase.running,
                expand: true,
                onPressed: onRun,
              ),
            )
          : null;
      final hint = runHint == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: AppSpace.xxs),
              child: Text(runHint!, style: AppType.meta(context), maxLines: 2, overflow: TextOverflow.ellipsis),
            );
      final children = <Widget>[
        head,
        AppSpace.gapXs,
        if (roomy) Expanded(child: console) else SizedBox(height: _consoleMin, child: console),
        AppSpace.gapSm,
        input,
        ?run,
        ?hint,
      ];
      return ColoredBox(
        color: c.cardBg,
        child: roomy
            ? Padding(
                padding: const EdgeInsets.all(AppSpace.sm),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
              )
            : ListView(padding: const EdgeInsets.all(AppSpace.sm), children: children),
      );
    });
  }
}

class _Head extends StatelessWidget {
  const _Head({required this.view});
  final PrjRunView view;

  @override
  Widget build(BuildContext context) {
    final r = view.result;
    final chip = switch (view.phase) {
      PrjRunPhase.done when r != null => prjRunStatusChip(r.status),
      PrjRunPhase.running => (t('يعمل…', 'Running…'), AppTone.info),
      PrjRunPhase.unavailable => (t('غير متاح الآن', 'Not available now'), AppTone.neutral),
      PrjRunPhase.wait => (t('انتظر قليلًا', 'Wait a moment'), AppTone.warning),
      PrjRunPhase.failed => (t('ما قدرنا نشغّله', 'Could not run'), AppTone.danger),
      _ => null,
    };
    final copyable = r != null && r.console.isNotEmpty;
    return Row(children: [
      Flexible(
        child: Text(t('المخرجات', 'Output'), style: AppType.section(context), maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      if (chip != null) ...[
        AppSpace.gapXs,
        Flexible(child: AppStatusBadge(key: const ValueKey('prj.run.status'), label: chip.$1, tone: chip.$2, dense: true)),
      ],
      if (r != null && view.phase == PrjRunPhase.done && r.exitCode != null) ...[
        AppSpace.gapXs,
        Text(t('${r.timeMs} م.ث', '${r.timeMs} ms'), style: AppType.meta(context)),
      ],
      const Spacer(),
      AppIconButton(
        icon: Icons.copy_rounded,
        tooltip: t('نسخ المخرجات', 'Copy the output'),
        onPressed: copyable
            ? () async {
                await Clipboard.setData(ClipboardData(text: r.console));
                showAppNotice(t('نُسخت المخرجات', 'Output copied'));
              }
            : null,
      ),
    ]);
  }
}

class _Console extends StatelessWidget {
  const _Console({required this.view});
  final PrjRunView view;

  @override
  Widget build(BuildContext context) {
    final ct = AppCodeTheme.of(context);
    final r = view.result;
    final mono = ct.sized(AppCodeTheme.small, color: ct.consoleText);
    Widget body;
    switch (view.phase) {
      case PrjRunPhase.done when r != null:
        final spans = <TextSpan>[
          if (r.compileOutput.trim().isNotEmpty) TextSpan(text: '${r.compileOutput.trimRight()}\n', style: mono.copyWith(color: ct.consoleError)),
          if (r.stdout.isNotEmpty) TextSpan(text: r.stdout.endsWith('\n') ? r.stdout : '${r.stdout}\n', style: mono),
          if (r.stderr.trim().isNotEmpty) TextSpan(text: '${r.stderr.trimRight()}\n', style: mono.copyWith(color: ct.consoleError)),
          if (r.truncated) TextSpan(text: t('… قُصّت المخرجات عند ٦٤ ك.ب', '… output cut at 64 KB'), style: mono.copyWith(color: ct.gutterText)),
        ];
        body = spans.isEmpty
            ? Text(t('انتهى البرنامج دون أن يطبع شيئًا', 'The program finished without printing anything'), style: AppType.meta(context))
            : ConstrainedBox(
                // the selectable text is a long-press target: at least a finger's size
                constraints: const BoxConstraints(minHeight: AppTouch.min, minWidth: double.infinity),
                child: SelectableText.rich(
                  TextSpan(children: spans),
                  key: const ValueKey('prj.run.console'),
                  textDirection: TextDirection.ltr,
                ),
              );
      case PrjRunPhase.running:
        body = Row(children: [
          const SizedBox.square(dimension: AppIconSize.md, child: CircularProgressIndicator(strokeWidth: AppBorder.focus)),
          AppSpace.gapSm,
          Flexible(child: Text(t('يعمل البرنامج على الخادم…', 'Running on the server…'), style: AppType.meta(context))),
        ]);
      case PrjRunPhase.unavailable:
        body = _Note(
          icon: Icons.cloud_off_rounded,
          title: t('غير متاح الآن', 'Not available now'),
          line: view.switchedOff
              ? t('تشغيل الكود واقف في هذي المنصة الحين. شغلك محفوظ، وتقدر تسلّمه.', 'Running code is switched off here for now. Your work is saved and you can still submit it.')
              : t('خادم التشغيل مو متاح الحين. شغلك محفوظ — جرّب تشغّله بعدين.', 'The runner is not available right now. Your work is saved — try running later.'),
        );
      case PrjRunPhase.wait:
        final s = view.retryAfter?.inSeconds;
        body = _Note(
          icon: Icons.hourglass_top_rounded,
          title: view.busy ? t('خادم التشغيل مشغول', 'The runner is busy') : t('شغّلت كثيرًا في وقت قصير', 'You ran a lot in a short time'),
          line: s == null ? t('انتظر قليلًا ثم شغّل من جديد.', 'Wait a little, then run again.') : t('جرّب بعد $s ثانية.', 'Try again in $s s.'),
        );
      case PrjRunPhase.failed:
        body = _Note(icon: Icons.error_outline_rounded, title: t('ما قدرنا نشغّله', 'Could not run'), line: view.message ?? '');
      default:
        body = Text(t('شغّل الكود لترى ما يطبعه هنا.', 'Run the code to see what it prints here.'), style: AppType.meta(context));
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ct.console,
        borderRadius: AppRadius.controlAll,
        border: Border.all(color: ct.edge, width: AppBorder.hairline),
      ),
      child: Directionality(
        textDirection: view.phase == PrjRunPhase.done ? TextDirection.ltr : Directionality.of(context),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.sm),
          child: Align(alignment: AlignmentDirectional.topStart, child: body),
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.title, required this.line});
  final IconData icon;
  final String title;
  final String line;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: AppIconSize.md, color: context.colors.textMedium),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppType.bodyStrong(context)),
            if (line.isNotEmpty) Text(line, style: AppType.meta(context)),
          ]),
        ),
      ]);
}

class _Stdin extends StatelessWidget {
  const _Stdin({required this.controller, required this.readOnly});
  final TextEditingController controller;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final ct = AppCodeTheme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppFieldLabel(t('المدخلات', 'Input (stdin)')),
      TextField(
        key: const ValueKey('prj.run.stdin'),
        controller: controller,
        readOnly: readOnly,
        minLines: 1,
        maxLines: 3,
        keyboardType: TextInputType.multiline,
        textDirection: TextDirection.ltr,
        style: ct.sized(AppCodeTheme.small, color: ct.consoleText),
        decoration: appFieldDecoration(context, hint: t('ما يكتبه المستخدم للبرنامج، سطرًا بسطر', 'What the user types to the program, line by line')),
      ),
    ]);
  }
}
