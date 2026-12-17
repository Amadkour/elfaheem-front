// lib/features/org/govorg/timetable/go_tt_build.dart — the one-click build (plan §4.3): start a job, show its progress
// (JobWatch: the live event, a slow poll only as the fallback; no timer of our own), stop it keeping the best result so
// far, and draw the result card. The default build is the QUICK (greedy) one; «تحسين» runs the CP-SAT improvement.
// Back: POST /tt/versions/{v}/build {mode, engine, expected_revision} → 202 job · GET /build/{job} · POST /build/{job}/cancel.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show translate;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../../../core/api_client.dart';
import '../../../../core/live/event_wait.dart';
import '../../../admin/admin_common.dart' show t, asInt, asMap, asStr;
import '../../org_providers.dart' show orgBase;
import '../../org_v3.dart' show orgErrorText;

String goTtS(String key, String ar, String en) {
  final v = translate(key);
  return v == key || v.isEmpty ? t(ar, en) : v;
}

/// mode: `all` (empty draft) | `rest` (keeps every placement) | `repair`; engine: `greedy` (quick) | `improve` (CP-SAT).
class GoTtBuildApi {
  GoTtBuildApi(this.orgId, {ApiClient? client}) : _api = client ?? ApiClient();

  final int orgId;
  final ApiClient _api;

  String _base(int vid) => '$orgBase/orgs/$orgId/govorg/tt/versions/$vid/build';

  Future<GoTtBuildJob> start(int vid, int expectedRevision, {String mode = 'rest', String engine = 'greedy'}) async =>
      GoTtBuildJob.fromJson(asMap(await _api.post(_base(vid), body: {'mode': mode, 'engine': engine, 'expected_revision': expectedRevision})));

  Future<GoTtBuildJob> job(int vid, String id) async => GoTtBuildJob.fromJson(asMap(await _api.get('${_base(vid)}/$id')));

  Future<void> cancel(int vid, String id) async => _api.post('${_base(vid)}/$id/cancel', body: const {});
}

/// The job as the server sends it; `result` is the autobuild summary once `done`.
class GoTtBuildJob {
  const GoTtBuildJob({this.id = '', this.status = 'running', this.progress = 0, this.mode = 'rest', this.result = const {}, this.errorText = ''});

  factory GoTtBuildJob.fromJson(Map<String, dynamic> j) {
    final e = asMap(j['error']);
    return GoTtBuildJob(
      id: asStr(j['id']),
      status: asStr(j['status']).isEmpty ? 'running' : asStr(j['status']),
      progress: asInt(j['progress']).clamp(0, 100),
      mode: asStr(j['mode']),
      result: asMap(j['result']),
      errorText: e.isEmpty ? '' : t(asStr(e['text_ar']), asStr(e['text_en'])),
    );
  }

  final String id;
  final String status;
  final int progress;
  final String mode;
  final Map<String, dynamic> result;
  final String errorText;

  bool get running => status == 'running';
  bool get done => status == 'done';
  bool get failed => status == 'failed';
}

/// The result card's plain values.
class GoTtBuildSummary {
  const GoTtBuildSummary({this.required = 0, this.placed = 0, this.left = 0, this.text = '', this.engine = '', this.stopped = false});

  factory GoTtBuildSummary.fromResult(Map<String, dynamic> r) => GoTtBuildSummary(
        required: asInt(r['required']),
        placed: asInt(r['placed']),
        left: asInt(r['left']),
        text: t(asStr(r['summary_ar']), asStr(r['summary_en'])),
        engine: asStr(r['engine']),
        stopped: asStr(r['fallback']) == 'cancelled',
      );

  final int required;
  final int placed;
  final int left;
  final String text;
  final String engine;
  final bool stopped;
}

/// Progress while a build runs: a bar, the percent and «إيقاف» (keeps the best result so far).
class GoTtBuildProgress extends StatelessWidget {
  const GoTtBuildProgress({super.key, required this.progress, required this.onStop, this.stopping = false});

  final int progress;
  final VoidCallback? onStop;
  final bool stopping;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: AppSpace.card,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(goTtS('gov_tt_building', 'جارٍ بناء الجدول…', 'Building the timetable…'), style: AppType.section(context).copyWith(color: c.textDark)),
        AppSpace.gapXs,
        Semantics(
          label: goTtS('gov_tt_building', 'جارٍ بناء الجدول…', 'Building the timetable…'),
          value: '$progress%',
          child: AppProgressBar(value: progress.toDouble()),
        ),
        AppSpace.gapXs,
        Text('$progress%', style: AppType.label(context).copyWith(color: c.textMedium)),
        AppSpace.gapSm,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.secondary(
            label: stopping ? goTtS('gov_tt_stopping', 'جارٍ الإيقاف…', 'Stopping…') : goTtS('gov_tt_stop', 'إيقاف', 'Stop'),
            onPressed: stopping ? null : onStop,
          ),
        ),
        AppSpace.gapXs,
        Text(goTtS('gov_tt_stop_hint', 'الإيقاف يُبقي أفضل نتيجة وصل إليها البناء.', 'Stopping keeps the best result reached so far.'),
            style: AppType.label(context).copyWith(color: c.textMedium)),
      ]),
    );
  }
}

/// «وُزِّع 176 من 182» with the left-overs, «تراجع» and the next step.
class GoTtBuildResultCard extends StatelessWidget {
  const GoTtBuildResultCard({super.key, required this.summary, this.onUndo, this.onFixRest, this.onImprove});

  final GoTtBuildSummary summary;
  final VoidCallback? onUndo;
  final VoidCallback? onFixRest;

  /// Offered after a quick build that left meetings: runs the CP-SAT improvement.
  final VoidCallback? onImprove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = summary;
    final text = s.text.isNotEmpty
        ? s.text
        : goTtS('gov_tt_result', 'وُزِّع {a} من {b} لقاءً.', '{a} of {b} meetings placed.').replaceAll('{a}', '${s.placed}').replaceAll('{b}', '${s.required}');
    final clean = s.left == 0;
    return AppCard(
      padding: AppSpace.card,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(clean ? Icons.check_circle_outline : Icons.info_outline, color: clean ? c.success : c.warning),
          AppSpace.gapXs,
          Expanded(child: Text(text, style: AppType.section(context).copyWith(color: c.textDark))),
        ]),
        if (s.stopped) ...[
          AppSpace.gapXs,
          Text(goTtS('gov_tt_stopped', 'أُوقف البناء وبقيت أفضل نتيجة.', 'The build was stopped; the best result was kept.'),
              style: AppType.label(context).copyWith(color: c.textMedium)),
        ],
        if (!clean) ...[
          AppSpace.gapXs,
          Text(goTtS('gov_tt_left', 'بقي {n} لقاء. لكل لقاء سببه وحلٌّ بنقرة.', '{n} left. Each has its reason and a one-tap fix.').replaceAll('{n}', '${s.left}'),
              style: AppType.body(context).copyWith(color: c.textMedium)),
        ],
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          if (!clean && onFixRest != null) AppButton.primary(label: goTtS('gov_tt_fix_rest', 'عالج الباقي', 'Fix the rest'), onPressed: onFixRest),
          if (!clean && onImprove != null) AppButton.tonal(label: goTtS('gov_tt_improve', 'تحسين', 'Improve'), onPressed: onImprove),
          if (onUndo != null) AppButton.secondary(label: goTtS('gov_tt_undo_build', 'تراجع', 'Undo'), onPressed: onUndo),
        ]),
      ]),
    );
  }
}

/// Starts a build, follows it and draws progress → result. The page owns the revision: [revision] is read at start,
/// [onFinished] reloads the board.
class GoTtBuildRunner extends StatefulWidget {
  const GoTtBuildRunner({super.key, required this.api, required this.versionId, required this.revision, required this.mode, this.engine = 'greedy', this.autoStart = true, this.onFinished, this.onUndo, this.onFixRest, this.onImprove, this.every = const Duration(seconds: 2)});

  final GoTtBuildApi api;
  final int versionId;
  final int Function() revision;
  final String mode;

  /// `greedy` (quick, the default) or `improve`.
  final String engine;
  final bool autoStart;
  final VoidCallback? onFinished;
  final VoidCallback? onUndo;
  final VoidCallback? onFixRest;
  final VoidCallback? onImprove;
  final Duration every;

  @override
  State<GoTtBuildRunner> createState() => _GoTtBuildRunnerState();
}

class _GoTtBuildRunnerState extends State<GoTtBuildRunner> {
  GoTtBuildJob? _job;
  String? _error;
  bool _starting = false;
  bool _stopping = false;
  JobWatch? _watch;

  @override
  void initState() {
    super.initState();
    if (widget.autoStart) _start();
  }

  @override
  void dispose() {
    _watch?.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_starting) return;
    setState(() {
      _starting = true;
      _error = null;
      _job = null;
      _stopping = false;
    });
    try {
      var j = await widget.api.start(widget.versionId, widget.revision(), mode: widget.mode, engine: widget.engine);
      if (!mounted) return;
      setState(() => _job = j);
      final w = _watch = JobWatch(id: j.id);
      try {
        while (mounted && j.running) {
          await w.next(widget.every, fallbackEvery: const Duration(seconds: 8));
          if (!mounted || w.disposed) return;
          j = await widget.api.job(widget.versionId, j.id);
          if (mounted) setState(() => _job = j);
        }
      } finally {
        w.dispose();
      }
      if (!mounted) return;
      if (j.failed) _error = j.errorText.isNotEmpty ? j.errorText : goTtS('gov_tt_build_failed', 'تعذّر بناء الجدول، ولم يتغير شيء.', 'The build failed; nothing changed.');
      widget.onFinished?.call();
    } on Object catch (e) {
      if (mounted) _error = orgErrorText(ApiException.from(e));
    }
    if (mounted) setState(() => _starting = false);
  }

  Future<void> _stop() async {
    final j = _job;
    if (j == null) return;
    setState(() => _stopping = true);
    try {
      await widget.api.cancel(widget.versionId, j.id);
    } on Object catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final j = _job;
    if (_error != null) {
      return AppBanner(icon: Icons.error_outline, text: _error!, color: context.colors.danger, action: AppButton.ghost(label: goTtS('gov_tt_retry', 'أعد المحاولة', 'Try again'), onPressed: _start));
    }
    if (j == null && !_starting) {
      return AppButton.primary(label: goTtS('gov_tt_build_btn', 'ابنِ الجدول تلقائيًا', 'Build the timetable'), onPressed: _start, expand: true);
    }
    if (j == null || j.running) return GoTtBuildProgress(progress: j?.progress ?? 0, onStop: _stop, stopping: _stopping);
    return GoTtBuildResultCard(
      summary: GoTtBuildSummary.fromResult(j.result),
      onUndo: widget.onUndo,
      onFixRest: widget.onFixRest,
      onImprove: widget.onImprove,
    );
  }
}
