// lib/features/org/govorg/timetable/go_tt_home.dart — the landing card of «الجدول الدراسي» (plan §4.1): ONE sentence and
// ONE button, chosen from the board's health (the server has no `health.next`; the same table is applied here from
// `GET /tt/versions/{v}` + the preflight). The build wizard shows only to the one central coordinator (`canEdit`).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'go_tt_build.dart';
import 'go_tt_models.dart';
import 'go_tt_wizard.dart';

enum GoTtStep { start, data, build, rest, review, reviewing, publish, view }

/// What the landing card says and does.
class GoTtNext {
  const GoTtNext(this.step, this.sentence, this.button);

  final GoTtStep step;
  final String sentence;
  final String button;
}

/// The plan's §4.1 table. [board] null = no version yet; [dataMissing] = blocker lines of the preflight;
/// [total] = meetings the term needs (placed + left).
GoTtNext goTtNext({GoTtBoard? board, int dataMissing = 0, int total = 0}) {
  if (board == null) return GoTtNext(GoTtStep.start, goTtS('gov_tt_n_none', 'لا يوجد جدول لهذا الفصل بعد.', 'There is no timetable for this term yet.'), goTtS('gov_tt_b_start', 'ابدأ جدول الفصل', 'Start the term timetable'));
  if (board.status == 'published') {
    return GoTtNext(GoTtStep.view, goTtS('gov_tt_n_pub', 'الجدول منشور — المراجعة {r}.', 'The timetable is published — revision {r}.').replaceAll('{r}', '${board.revision}'), goTtS('gov_tt_b_view', 'عرض الجدول', 'View the timetable'));
  }
  if (board.status == 'department_review') {
    final all = board.review.depts.length, done = all - board.review.waiting.length;
    return GoTtNext(GoTtStep.reviewing, goTtS('gov_tt_n_dept', 'الجدول لدى الأقسام للتوقيع: وقّع {a} من {b}.', 'With the departments for sign-off: {a} of {b} signed.').replaceAll('{a}', '$done').replaceAll('{b}', '$all'), goTtS('gov_tt_b_reviewing', 'تابع المراجعة', 'Continue the review'));
  }
  if (board.status == 'committee_review') {
    return GoTtNext(GoTtStep.reviewing, goTtS('gov_tt_n_committee', 'الجدول لدى لجنة الجداول بانتظار الاعتماد.', 'With the timetable committee, waiting for approval.'), goTtS('gov_tt_b_reviewing', 'تابع المراجعة', 'Continue the review'));
  }
  if (board.status == 'approved') return GoTtNext(GoTtStep.publish, goTtS('gov_tt_n_appr', 'الجدول معتمد.', 'The timetable is approved.'), goTtS('gov_tt_b_publish', 'انشر الجدول', 'Publish the timetable'));
  if (dataMissing > 0) {
    return GoTtNext(GoTtStep.data, goTtS('gov_tt_n_data', 'ينقص {n} من البيانات قبل البناء.', '{n} data items are missing before the build.').replaceAll('{n}', '$dataMissing'), goTtS('gov_tt_b_data', 'أكمل البيانات', 'Complete the data'));
  }
  if (board.places.isEmpty) {
    return GoTtNext(GoTtStep.build, goTtS('gov_tt_n_ready', 'كل شيء جاهز. {n} لقاءً بانتظار التوزيع.', 'Everything is ready. {n} meetings await placing.').replaceAll('{n}', '${board.unplaced > 0 ? board.unplaced : total}'), goTtS('gov_tt_b_build', 'ابنِ الجدول تلقائيًا', 'Build the timetable'));
  }
  if (board.unplaced == 0 && board.healthHard > 0) {
    return GoTtNext(GoTtStep.rest, goTtS('gov_tt_n_hard', 'وُزِّعت كل اللقاءات، وبقي {n} تعارض يجب حلُّه.', 'Every meeting is placed; {n} conflicts must be fixed.').replaceAll('{n}', '${board.healthHard}'), goTtS('gov_tt_b_hard', 'عالج التعارضات', 'Fix the conflicts'));
  }
  if (board.unplaced > 0) {
    final all = board.places.length + board.unplaced;
    return GoTtNext(GoTtStep.rest, goTtS('gov_tt_n_left', 'وُزِّع {a} من {b}. بقي {c}.', '{a} of {b} placed. {c} left.').replaceAll('{a}', '${board.places.length}').replaceAll('{b}', '$all').replaceAll('{c}', '${board.unplaced}'), goTtS('gov_tt_b_rest', 'عالج الباقي', 'Fix the rest'));
  }
  return GoTtNext(GoTtStep.review, goTtS('gov_tt_n_clean', 'الجدول كامل ولا توجد تعارضات.', 'The timetable is complete with no conflicts.'), goTtS('gov_tt_b_review', 'أرسل للمراجعة', 'Send for review'));
}

/// The stepper of three words: البيانات ← البناء ← الاعتماد.
class GoTtStepper extends StatelessWidget {
  const GoTtStepper({super.key, required this.step});

  final GoTtStep step;

  @override
  Widget build(BuildContext context) {
    final at = switch (step) {
      GoTtStep.start || GoTtStep.data => 0,
      GoTtStep.build || GoTtStep.rest => 1,
      _ => 2,
    };
    final names = [goTtS('gov_tt_s_data', 'البيانات', 'Data'), goTtS('gov_tt_s_build', 'البناء', 'Build'), goTtS('gov_tt_s_approve', 'الاعتماد', 'Approval')];
    return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
      for (var i = 0; i < names.length; i++) AppStatusBadge(label: names[i], tone: i == at ? AppTone.brand : (i < at ? AppTone.success : AppTone.neutral)),
    ]);
  }
}

/// The landing card: the stepper, one sentence, one button. [onPrimary] null = the viewer may not act (no button).
class GoTtLandingCard extends StatelessWidget {
  const GoTtLandingCard({super.key, required this.next, this.onPrimary, this.busy = false});

  final GoTtNext next;
  final VoidCallback? onPrimary;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: AppSpace.card,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        GoTtStepper(step: next.step),
        AppSpace.gapSm,
        Text(next.sentence, style: AppType.section(context).copyWith(color: c.textDark)),
        if (onPrimary != null) ...[
          AppSpace.gapSm,
          Align(alignment: AlignmentDirectional.centerStart, child: AppButton.hot(label: next.button, onPressed: onPrimary, busy: busy)),
        ],
      ]),
    );
  }
}

/// The page section: loads the board + preflight, draws the landing card and, for the coordinator only, the wizard / build.
class GoTtHome extends StatefulWidget {
  const GoTtHome({super.key, required this.orgId, required this.versionId, required this.loadBoard, required this.loadPreflight, required this.buildApi, this.board, this.termName = '', this.onOpenGrid, this.onOpenFix, this.onFixRest, this.onSubmit, this.onPublish, this.onUndo, this.onParity, this.refresh = 0});

  final int orgId;
  final int versionId;
  final Future<GoTtBoard> Function() loadBoard;
  final Future<GoTtPreflight> Function() loadPreflight;
  final GoTtBuildApi buildApi;

  /// The page's live board (the grid's controller): newer than the one this card loaded, so the sentence follows every move.
  final GoTtBoard? board;
  final String termName;
  final VoidCallback? onOpenGrid;
  final ValueChanged<GoTtPreflightLine>? onOpenFix;

  /// «عالج الباقي» after a build: the findings drawer (fix buttons), else the grid.
  final VoidCallback? onFixRest;
  final VoidCallback? onSubmit;
  final VoidCallback? onPublish;
  final Future<void> Function()? onUndo;

  /// Writes the org setting `tt.week_parity` (the switch shows the server's value, never a local one).
  final Future<void> Function(bool on)? onParity;

  /// Raised by the page after a change that the data check must see again (group sizes): the home reloads.
  final int refresh;

  @override
  State<GoTtHome> createState() => _GoTtHomeState();
}

class _GoTtHomeState extends State<GoTtHome> {
  GoTtBoard? _board;
  GoTtPreflight? _pre;
  Object? _error;
  bool _wizard = false;
  int _step = 0;
  String _engine = 'greedy';
  String _mode = 'rest';
  int _run = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(GoTtHome old) {
    super.didUpdateWidget(old);
    if (old.refresh != widget.refresh) _load();
  }

  Future<void> _load() async {
    try {
      final b = await widget.loadBoard();
      final p = await widget.loadPreflight();
      if (mounted) setState(() {
        _board = b;
        _pre = p;
        _error = null;
      });
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _openWizard({String engine = 'greedy', String? mode}) => setState(() {
        _wizard = true;
        _step = mode == null ? 0 : 2;
        _engine = engine;
        _mode = mode ?? (_board?.places.isEmpty ?? true ? 'all' : 'rest');
        _run++;
      });

  void _primary(GoTtNext n) {
    switch (n.step) {
      case GoTtStep.start || GoTtStep.data:
        setState(() {
          _wizard = true;
          _step = n.step == GoTtStep.data ? 1 : 0;
        });
      case GoTtStep.build:
        _openWizard(mode: 'all');
      case GoTtStep.rest:
        // meetings left → place the rest; only conflicts left → the findings drawer (one fix button each)
        final b = widget.board ?? _board;
        if ((b?.unplaced ?? 1) > 0 || widget.onFixRest == null) {
          _openWizard(mode: 'rest');
        } else {
          widget.onFixRest!();
        }
      case GoTtStep.review || GoTtStep.reviewing:
        widget.onSubmit?.call();
      case GoTtStep.publish:
        widget.onPublish?.call();
      case GoTtStep.view:
        widget.onOpenGrid?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.board ?? _board;
    if (_error != null && b == null) return AppErrorState(message: appErrorMessage(_error), onRetry: _load);
    if (b == null) return const SizedBox(height: AppSpace.xxxl * 2, child: AppListSkeleton(items: 2, withAvatar: false));
    final blockers = _pre?.lines.where((l) => l.blocker).length ?? 0;
    final next = goTtNext(board: b, dataMissing: blockers);
    // the build is the central coordinator's; anyone else sees the sentence and may open the grid
    final coordinator = b.canEdit;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      GoTtLandingCard(next: next, onPrimary: coordinator || next.step == GoTtStep.view || next.step == GoTtStep.reviewing || next.step == GoTtStep.publish ? () => _primary(next) : null),
      if (coordinator && _wizard) ...[
        AppSpace.gapSm,
        AppCard(
          padding: AppSpace.card,
          child: GoTtWizard(
            step: _step,
            onStep: (s) => setState(() => _step = s),
            termName: widget.termName,
            parity: b.parityEnabled,
            onParity: (v) async {
              await widget.onParity?.call(v);
              await _load();
            },
            preflight: _pre,
            onOpenFix: widget.onOpenFix,
            buildStep: GoTtBuildRunner(
              key: ValueKey('tt-build-$_run'),
              api: widget.buildApi,
              versionId: widget.versionId,
              revision: () => _board?.revision ?? 0,
              mode: _mode,
              engine: _engine,
              autoStart: _run > 0,
              onFinished: _load,
              onUndo: widget.onUndo == null ? null : () async {
                await widget.onUndo!();
                await _load();
              },
              onFixRest: widget.onFixRest ?? widget.onOpenGrid,
              onImprove: () => _openWizard(engine: 'improve', mode: 'rest'),
            ),
          ),
        ),
      ],
    ]);
  }
}
