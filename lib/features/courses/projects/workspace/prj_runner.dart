// lib/features/courses/projects/workspace/prj_runner.dart — runs a team's code (D-2763): today ONE path, the
// server's sandbox (`POST …/me/run`, B3), the same on Android, iOS and the web, and the only one trusted for grading.
// Phase 2 adds Python on the device (Pyodide) behind the same [PrjRunner] interface (a RunnerRouter picks one).
//
// The answer is a [PrjRunOutcome] the run panel draws as it is — never an exception: a finished run (any status),
// «غير متاح الآن» (503 `runner_unavailable`, also 501 before B3 ships and 403 `feature_disabled` when the code
// switch `course.projects.code` is off), «انتظر قليلًا» (429 rate limit / busy, with the wait), or the server's
// error sentence.
library;

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart' show apiErrorDetail;

import '../prj_api.dart';
import '../prj_models.dart';
import '../prj_texts.dart';

/// What a run came back with.
sealed class PrjRunOutcome {
  const PrjRunOutcome();
}

/// The program ran (or failed to compile): [result] holds the status and the output.
class PrjRunDone extends PrjRunOutcome {
  const PrjRunDone(this.result);
  final PrjRunResult result;
}

/// The runner is not there (not installed yet, switched off): «غير متاح الآن».
class PrjRunUnavailable extends PrjRunOutcome {
  const PrjRunUnavailable({this.switchedOff = false});

  /// The code switch is off for this platform / organization (not a passing outage).
  final bool switchedOff;
}

/// Too many runs, or the runner's queue is full: try again after [retryAfter].
class PrjRunWait extends PrjRunOutcome {
  const PrjRunWait({required this.busy, this.retryAfter});

  /// The runner is busy (everyone's runs), not the person's own limit.
  final bool busy;
  final Duration? retryAfter;
}

/// Anything else: the sentence to show.
class PrjRunFailed extends PrjRunOutcome {
  const PrjRunFailed(this.message);
  final String message;
}

abstract class PrjRunner {
  Future<PrjRunOutcome> run(PrjRunRequest request);
}

/// The server's sandbox for the signed-in student's own team, or for [teamId] (staff).
class PrjServerRunner implements PrjRunner {
  PrjServerRunner(this.api, {required this.courseId, required this.projectId, this.teamId});
  final PrjApi api;
  final int courseId;
  final int projectId;
  final int? teamId;

  @override
  Future<PrjRunOutcome> run(PrjRunRequest request) async {
    try {
      final tid = teamId;
      final r = tid == null ? await api.run(courseId, projectId, request) : await api.runTeam(courseId, projectId, tid, request);
      return PrjRunDone(r);
    } on ApiException catch (e) {
      return prjRunOutcomeOf(e);
    }
  }
}

/// The outcome a run's [ApiException] stands for (public: the run panel's tests build every state from it).
PrjRunOutcome prjRunOutcomeOf(ApiException e) {
  final d = apiErrorDetail(e);
  switch (e.code) {
    case 'runner_unavailable':
    case 'not_implemented':
      return const PrjRunUnavailable();
    case 'feature_disabled':
      return const PrjRunUnavailable(switchedOff: true);
    case 'run_rate_limited':
    case 'runner_busy':
      final s = int.tryParse('${d['retry_after'] ?? ''}');
      return PrjRunWait(busy: e.code == 'runner_busy', retryAfter: s == null || s <= 0 ? null : Duration(seconds: s));
  }
  if (e.statusCode == 503 || e.statusCode == 501) return const PrjRunUnavailable();
  return PrjRunFailed(prjErrorMessage(e));
}
