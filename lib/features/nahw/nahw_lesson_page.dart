// lib/features/nahw/nahw_lesson_page.dart — one nahw lesson as a path (D-1349, V5 G8): Explanation (the reading
// text) → Examples (worked, answer and explanation shown; "Got it" = POST …/stages/example/done) → Practice (one
// exercise at a time, checked at once with its explanation) → Test (locked until the practice is passed; no answers
// shown until the end). A stage with no exercises is skipped and not drawn. After Practice / Test the page lists every
// exercise with its verdict, the right answer and the explanation (NahwStageResultView).
//
// A finished stage is ONE attempt `{client_id, stage, answers: [{exercise_id, …}]}`: the server grades it and answers
// with the results and the path. The device grades the same way first, so the result shows at once (and offline);
// with the device's outbox (D-1351) the attempt is an op (payload + stage) and the server's answer replaces the note
// when the sync engine brings it; without one it is posted and the `client_id` kept until the server answers (a retry
// is the same attempt). A passed stage opens the next one on the device at once; the server's `stages` then win.
//
//   NahwLessonPage     loads GET /api/v1/nahw/lessons/{id}, runs the path, posts the stages. `initialStage`
//                      (explain | example | practice | test) opens that step when it is open (the path maps link here)
//   NahwReadingView    the lesson text + the button to the first stage (plain values)
//   NahwRoundView      one exercise with its progress strip, Check (practice) or Next (test), and the feedback panel
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart';
import 'package:flutter_education_app/core/offline/sync/outbox.dart';
import 'package:flutter_education_app/core/offline/sync/sync_engine.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/core/display/app_fonts.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show AppWidthBox, Breakpoints;
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppFill, AppReveal;
import 'package:flutter_education_app/features/learn_kit/learn_kit.dart';
import 'package:flutter_education_app/features/self_learning/sl_motion.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'nahw_api.dart';
import 'nahw_exercise_view.dart';
import 'nahw_lesson_parts.dart';
import 'nahw_models.dart';
import 'nahw_path_views.dart';
import 'package:flutter_education_app/features/games/games_models.dart' show GameBadge;
import 'package:flutter_education_app/features/hubs/question_report.dart';
import 'package:flutter_education_app/config/app_config.dart';

/// Bumped after a saved attempt so the levels list reloads its progress.
class NahwBus {
  NahwBus._();
  static final revision = ValueNotifier<int>(0);

  static bool _wired = false;

  /// Once: an attempt the outbox saved bumps [revision], whichever page is open.
  static void wireSync([SyncEngine? engine]) {
    if (_wired) return;
    _wired = true;
    (engine ?? SyncEngine.instance).listen(SyncKinds.nahwAttempt, (r) {
      if (r.accepted) revision.value++;
    });
  }
}

String nahwExercisesText(int n) => countText(n,
    ar1: 'تمرين واحد', ar2: 'تمرينان', arFew: '$n تمارين', arMany: '$n تمريناً', en1: '1 exercise', en: '$n exercises');

/// The path after [key] was passed on the device: that stage (and the empty ones after it) done, the next one open.
NahwLesson nahwPassedLocally(NahwLesson l, String key, {int stars = 0}) {
  final counts = {for (final s in l.stages) s.key: s.count};
  final reached = nahwReachedFrom(key, false, counts);
  final r = reached > l.stageReached ? reached : l.stageReached;
  final old = {for (final s in l.stages) s.key: s.stars};
  final next = [
    for (final s in NahwStage.derive(counts, r))
      NahwStage(
        stage: s.stage,
        key: s.key,
        count: s.count,
        skipped: s.skipped,
        locked: s.locked,
        passed: s.passed,
        stars: s.key == key ? (stars > (old[s.key] ?? 0) ? stars : old[s.key] ?? 0) : old[s.key] ?? 0,
      ),
  ];
  return l.withStages(r, next);
}

/// Keeps "the examples of [lessonId] were viewed" in the outbox (offline). [EnqueueResult.postDirectly] = no outbox
/// here: the caller tells the server itself.
Future<EnqueueResult> nahwQueueExampleDone(int lessonId, {Outbox? outbox}) =>
    (outbox ?? Outbox.instance).enqueue(id: nahwClientId(), kind: SyncKinds.nahwExampleDone, payload: {'lesson_id': lessonId});

/// Reads the lesson again so the copy kept for offline use drops what was hidden; a failure keeps the old copy.
Future<void> nahwRefreshCopy(NahwApi api, int lessonId) async {
  try {
    await api.lesson(lessonId);
  } catch (_) {}
}

class NahwLessonPage extends StatefulWidget {
  const NahwLessonPage({super.key, required this.lessonId, this.title = '', this.api, this.initialStage, this.kicker, this.lockedWhy});

  /// Why a lesson cannot be opened yet (its level is locked), null = open. The path knows it; a deep link has none.
  final String? Function(int lessonId)? lockedWhy;

  final int lessonId;
  final String title;

  /// The hero's pill: "Level Beginner, lesson 4" (the levels list knows it; a deep link has none).
  final String? kicker;
  final NahwApi? api;

  /// `explain` | `example` | `practice` | `test`: the step to open first (when it is shown and open); null = where the
  /// student left off.
  final String? initialStage;

  @override
  State<NahwLessonPage> createState() => _NahwLessonPageState();
}

class _NahwLessonPageState extends State<NahwLessonPage> {
  late final NahwApi _api = widget.api ?? NahwApi();
  NahwLesson? _lesson;
  String? _error;

  /// The step on screen.
  String _step = kNahwExplainStep;

  // the round of the open practice / test
  bool _inRound = false;
  int _index = 0;
  NahwResponse _response = const NahwResponse();
  bool _checked = false;
  int _score = 0;
  final Map<int, NahwResponse> _responses = {};

  // its result
  bool _showResult = false;
  String _resStage = 'practice';
  List<NahwResult> _results = const [];
  int _resScore = 0, _resMax = 0;
  int? _resStars;

  String? _clientId;

  /// The attempt waiting in the outbox (its op id), until the server's answer arrives.
  String? _queuedId;
  bool _saving = false;
  String? _saveError;
  NahwProgress? _saved;
  ({int id, String name})? _nextLesson;
  GameBadge? _badge;
  int _points = 0;

  bool _exampleBusy = false;
  String? _exampleError;

  /// The examples were finished offline with no outbox to keep it (the web): told to the server before the next
  /// attempt. With an outbox the op is queued instead (its order puts it ahead of the attempt), and the server also
  /// counts a practice attempt as the examples done, so nothing hangs on this page's state.
  bool _exampleOwed = false;

  @override
  void initState() {
    super.initState();
    NahwBus.wireSync();
    SyncEngine.instance.listen(SyncKinds.nahwAttempt, _onSync);
    _load();
  }

  @override
  void dispose() {
    SyncEngine.instance.unlisten(SyncKinds.nahwAttempt, _onSync);
    super.dispose();
  }

  /// The outbox brought the server's answer for this page's attempt.
  void _onSync(SyncResult r) {
    if (r.id != _queuedId || !mounted) return;
    setState(() {
      _queuedId = null;
      if (r.accepted) {
        _apply(NahwStageAnswer.from(r.entity));
      } else if (r.rejected) {
        _saveError = nahwCodeText(r.code) ?? syncRejectedText(r.code);
      }
    });
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final l = await _api.lesson(widget.lessonId);
      if (!mounted) return;
      setState(() {
        _lesson = l;
        _step = _firstStep(l);
        if (_step != kNahwExplainStep && _step != 'example') _startRound(_step);
      });
    } catch (e) {
      if (mounted) setState(() => _error = nahwErrorText(e));
    }
  }

  String _firstStep(NahwLesson l) {
    final want = widget.initialStage;
    final shown = {kNahwExplainStep, for (final s in l.visibleStages) s.key};
    if (want != null && shown.contains(want) && !(l.stage(want)?.locked ?? false)) return want;
    // nothing done yet (an empty stage counts as passed by itself): the lesson starts with its explanation
    if (l.exercises.isEmpty || !l.visibleStages.any((s) => s.passed)) return kNahwExplainStep;
    return l.nextStage?.key ?? kNahwExplainStep;
  }

  bool get _midRound => _inRound && !_showResult && (_index > 0 || _checked || _responses.isNotEmpty);

  Future<void> _open(String step) async {
    if (step == _step && !_showResult) return;
    if (_midRound && !await _leaveOk()) return;
    if (!mounted) return;
    setState(() {
      _step = step;
      _inRound = false;
      _showResult = false;
      final s = _lesson?.stage(step);
      if (s != null && step != 'example' && !s.locked) _startRound(step);
    });
  }

  /// The step after the explanation: the first open stage not passed, else the first one.
  String? _afterExplain(NahwLesson l) => l.nextStage?.key ?? l.visibleStages.firstOrNull?.key;

  void _startRound(String key) {
    _inRound = true;
    _showResult = false;
    _index = 0;
    _score = 0;
    _responses.clear();
    _response = const NahwResponse();
    _checked = false;
    _saveError = null;
    _saved = null;
    _clientId = null;
    _queuedId = null;
    _resStars = null;
    _badge = null;
    _points = 0;
  }

  List<NahwExercise> get _round => _lesson?.stageExercises(_step) ?? const [];

  void _check() {
    final e = _round[_index];
    final g = nahwGrade(e, _response);
    setState(() {
      _checked = true;
      if (g.correct) _score++;
      _responses[e.id] = _response;
    });
  }

  void _next() {
    final list = _round;
    final e = list[_index];
    _responses[e.id] = _response;
    if (_index + 1 >= list.length) {
      _finish();
      return;
    }
    setState(() {
      _index++;
      _response = const NahwResponse();
      _checked = false;
    });
  }

  void _finish() {
    final list = _round;
    final results = nahwLocalResults(list, _responses);
    final score = results.where((r) => r.correct).length;
    setState(() {
      _showResult = true;
      _resStage = _step;
      _results = results;
      _resScore = score;
      _resMax = list.length;
      _resStars = learnStars(score, list.length);
      if (nahwPassed(score, list.length)) _lesson = nahwPassedLocally(_lesson!, _step, stars: _resStars!);
    });
    _save();
  }

  /// The server's answer to a stage: its results and score win, and the path is the server's.
  void _apply(NahwStageAnswer a) {
    final l = _lesson;
    if (l == null) return;
    if (a.results.isNotEmpty) _results = a.results;
    if (a.score != null && a.maxScore != null && a.maxScore! > 0) {
      _resScore = a.score!;
      _resMax = a.maxScore!;
    }
    final stage = a.stages.where((s) => s.key == _resStage).firstOrNull;
    if (stage != null && stage.stars > 0) _resStars = stage.stars;
    _lesson = l.withStages(a.stageReached ?? l.stageReached, a.stages, progress: a.progress);
    _saved = a.progress ?? _saved;
    _nextLesson = a.next ?? _nextLesson;
    _badge = a.badge;
    _points = a.points;
  }

  /// On to the next lesson, in this page's place (a lesson of a level still locked says what opens it).
  void _openNext() {
    final next = _nextLesson!;
    final why = widget.lockedWhy?.call(next.id);
    if (why != null) {
      showAppNotice(why);
      return;
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
        settings: RouteSettings(name: '/nahw/lessons/${next.id}'),
        builder: (_) => NahwLessonPage(lessonId: next.id, title: next.name, api: widget.api, lockedWhy: widget.lockedWhy)));
  }

  /// "Hide this question": it leaves the round and the lesson at once; the stored copy is read again for offline use.
  Future<void> _hide(int exerciseId) async {
    final h = await showHideQuestion(context, QuestionRef.nahw(exerciseId));
    if (h == null || !mounted) return;
    nahwRefreshCopy(_api, widget.lessonId);
    NahwBus.revision.value++;
    final ids = {for (final r in h.refs) ?int.tryParse(r)};
    if (_showResult) {
      setState(() => _results = [for (final r in _results) if (!ids.contains(r.exerciseId)) r]);
      return;
    }
    if (!_inRound) return;
    setState(() {
      final before = _round;
      final here = ids.contains(before[_index].id);
      _index -= before.take(_index).where((e) => ids.contains(e.id)).length;
      _lesson = _lesson!.without(ids);
      _responses.removeWhere((id, _) => ids.contains(id));
      if (here) {
        _response = const NahwResponse();
        _checked = false;
      }
      final left = _round;
      _score = left.where((e) => _responses[e.id] != null && nahwGrade(e, _responses[e.id]!).correct).length;
      if (left.isEmpty) {
        // nothing left in this stage: back to the lesson, whose path goes on without it
        _inRound = false;
        _step = kNahwExplainStep;
      }
    });
    // it was the last one: what was answered is the stage's result
    if (_inRound && _index >= _round.length) _finish();
  }

  Future<void> _tellExampleDone() async {
    if (!_exampleOwed) return;
    try {
      await _api.exampleDone(_lesson!.id);
      _exampleOwed = false;
    } catch (_) {
      // still owed: the next attempt tries again
    }
  }

  Future<void> _save() async {
    final l = _lesson!;
    final stage = _resStage;
    final list = l.stageExercises(stage);
    final answers = [for (final e in list) if (_responses[e.id] != null) _responses[e.id]!.toAnswer(e)];
    _clientId ??= nahwClientId();
    final id = _clientId!;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    await _tellExampleDone();
    final q = await Outbox.instance.enqueue(id: id, kind: SyncKinds.nahwAttempt, payload: {
      'lesson_id': l.id,
      'stage': stage,
      'score': _resScore,
      'max_score': list.length,
      'answers': answers,
    });
    if (q != EnqueueResult.postDirectly) {
      // the outbox owns it now: the engine sends it and [_onSync] takes the answer
      _clientId = null;
      if (mounted) {
        setState(() {
          _saving = false;
          _queuedId = id;
        });
      }
      return;
    }
    try {
      final r = await _api.submitStage(l.id, clientId: id, stage: stage, answers: answers, score: _resScore, maxScore: list.length);
      _clientId = null;
      NahwBus.revision.value++;
      if (mounted) {
        setState(() {
          _saving = false;
          _apply(r);
        });
      }
    } catch (e) {
      if (nahwDefiniteAnswer(e)) _clientId = null;
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = nahwErrorText(e);
        });
      }
    }
  }

  Future<void> _exampleDone() async {
    final l = _lesson!;
    final after = l.stage('practice')?.skipped == false ? 'practice' : (l.stage('test')?.skipped == false ? 'test' : null);
    if (l.stage('example')?.passed ?? false) {
      if (after != null) await _open(after);
      return;
    }
    setState(() {
      _exampleBusy = true;
      _exampleError = null;
    });
    try {
      final a = await _api.exampleDone(l.id);
      NahwBus.revision.value++;
      if (!mounted) return;
      setState(() {
        _exampleBusy = false;
        _lesson = l.withStages(a.stageReached ?? l.stageReached, a.stages, progress: a.progress);
      });
    } catch (e) {
      if (!mounted) return;
      if (nahwDefiniteAnswer(e)) {
        setState(() {
          _exampleBusy = false;
          _exampleError = nahwErrorText(e);
        });
        return;
      }
      // offline: the examples count on the device; the outbox keeps the op (sent before the next attempt, even
      // after this page is gone), else the page tells the server before the next attempt
      final q = await nahwQueueExampleDone(l.id);
      if (!mounted) return;
      setState(() {
        _exampleBusy = false;
        _exampleOwed = q == EnqueueResult.postDirectly;
        _lesson = nahwPassedLocally(l, 'example');
      });
    }
    if (after != null && mounted) await _open(after);
  }

  Future<bool> _leaveOk() async {
    if (!_midRound) return true;
    return appConfirm(context,
        message: t('ستضيع إجاباتك في هذه المرحلة. هل تريد الخروج؟', 'Your answers in this stage will be lost. Leave?'),
        confirmLabel: t('خروج', 'Leave'));
  }

  String? _note(NahwLesson l) {
    final best = _saved;
    if (best == null) return _queuedId != null ? keptOnDeviceText() : null;
    if (best.completed) return t('أتممت الدرس · أفضل نتيجة ${best.percent}%', 'Lesson complete · best ${best.percent}%');
    return null;
  }

  Widget _resultView(NahwLesson l) {
    final passed = nahwPassed(_resScore, _resMax);
    final test = l.stage('test');
    final toTest = _resStage == 'practice' && passed && test != null && !test.skipped && !test.locked;
    return NahwStageResultView(
      hero: _hero(l),
      stage: _resStage,
      score: _resScore,
      max: _resMax,
      stars: _resStars,
      exercises: l.stageExercises(_resStage),
      results: _results,
      responses: Map.of(_responses),
      saving: _saving,
      saveError: _saveError,
      onRetrySave: _save,
      note: _note(l),
      onReplay: _saving ? null : () => setState(() => _startRound(_resStage)),
      onNext: !passed || _saving
          ? null
          : toTest
              ? () => _open('test')
              : _nextLesson != null
                  ? _openNext
                  : () => Navigator.of(context).maybePop(),
      nextLabel: toTest
          ? t('إلى الاختبار', 'On to the test')
          : _nextLesson != null
              ? 'w3_next_lesson'.tr.replaceAll('{name}', _nextLesson!.name)
              : t('تم، أنهيت الدرس', 'Done: lesson finished'),
      badge: _badge == null
          ? null
          : AppStatusBadge(
              key: const ValueKey('nahw.result.badge'),
              accent: AppAccent.mint,
              icon: Icons.star_rounded,
              label: 'nh_new_badge'.tr.replaceAll('{n}', _badge!.name)),
      points: _points,
      onHide: canHideQuestions(context) ? _hide : null,
      onDone: _saving ? null : () => Navigator.of(context).maybePop(),
    );
  }

  Widget _stepBody(NahwLesson l) {
    if (_step == kNahwExplainStep) {
      final next = _afterExplain(l);
      return NahwReadingView(
        lesson: l,
        hero: _hero(l),
        onStart: next == null ? null : () => _open(next),
        startLabel: next == null ? null : _startLabel(l, next),
      );
    }
    final s = l.stage(_step);
    if (s == null) return const SizedBox.shrink();
    if (s.locked) {
      final need = l.nextStage;
      return NahwLockedView(
        stage: _step,
        goLabel: need == null ? null : t('افتح ${nahwStepName(need.key)}', 'Open ${nahwStepName(need.key)}'),
        onGo: need == null ? null : () => _open(need.key),
      );
    }
    if (_step == 'example') {
      return NahwExamplesView(
        exercises: l.stageExercises('example'),
        passed: s.passed,
        busy: _exampleBusy,
        error: _exampleError,
        onDone: _exampleDone,
      );
    }
    if (_showResult) return _resultView(l);
    final list = _round;
    if (!_inRound || list.isEmpty) return const SizedBox.shrink();
    return NahwRoundView(
      hero: _hero(l),
      exercise: list[_index],
      index: _index,
      total: list.length,
      score: _step == 'test' ? null : _score,
      label: nahwStepName(_step),
      reveal: _step != 'test',
      response: _response,
      checked: _checked,
      onChanged: (r) => setState(() => _response = r),
      onCheck: _check,
      onNext: _next,
      onHide: canHideQuestions(context) ? () => _hide(list[_index].id) : null,
    );
  }

  String _startLabel(NahwLesson l, String key) {
    final n = l.stageExercises(key).length;
    return switch (key) {
      'example' => t('التالي: أمثلة محلولة (${nahwExampleCountText(n)})', 'Next: worked examples (${nahwExampleCountText(n)})'),
      'practice' => t('ابدأ التدريب (${nahwExercisesText(n)})', 'Start the practice (${nahwExercisesText(n)})'),
      _ => t('ابدأ الاختبار (${nahwExercisesText(n)})', 'Start the test (${nahwExercisesText(n)})'),
    };
  }

  /// Stu2Nahw screen=lesson: the level and lesson kicker, the lesson's title and the path as the hero's segments.
  Widget _hero(NahwLesson l, {bool overlap = true}) => NahwLessonHero(
        lesson: l,
        current: _step,
        kicker: widget.kicker,
        onOpen: _open,
        overlap: overlap,
      );

  /// The explanation and the round ride up over the hero inside their own scroll; the other steps (examples, a
  /// locked stage, the result) keep their lists under it.
  bool get _framed => _step == kNahwExplainStep || ((_inRound || _showResult) && _step != 'example');

  @override
  Widget build(BuildContext context) {
    final l = _lesson;
    final Widget body;
    if (l == null) {
      body = _error != null
          ? AppErrorState(message: _error!, onRetry: _load)
          : const Padding(padding: AppSpace.card, child: AppListSkeleton(items: 4));
    } else if (_framed && !(l.stage(_step)?.locked ?? false)) {
      body = _stepBody(l);
    } else {
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _hero(l, overlap: false),
        Expanded(child: _stepBody(l)),
      ]);
    }
    return PopScope(
      canPop: !_midRound,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _leaveOk() && mounted) nav.pop();
      },
      child: SdArea(area: AppArea.nahw, child: BasePage(
        width: AppWidth.reading,
        // the hero carries the lesson's title; the bar names the page (Stu2Nahw "درس النحو")
        appBar: AppHeader(title: t('درس النحو', 'Grammar lesson')),
        child: SafeArea(child: body),
      )),
    );
  }
}

/// The lesson's hero (Stu2Nahw screen=lesson): the level and lesson as a glass pill, the lesson's title, and the path
/// (the explanation, then each stage shown) as segments under the step's name: on the gradient's bottom on phones,
/// on its end side on wide pages. A segment is a tap target that opens its step (a locked one says why).
class NahwLessonHero extends StatelessWidget {
  const NahwLessonHero({super.key, required this.lesson, required this.current, this.kicker, this.onOpen, this.overlap = true});

  final NahwLesson lesson;

  /// `explain` or a stage key.
  final String current;
  final String? kicker;
  final ValueChanged<String>? onOpen;

  /// The card below rides up over it.
  final bool overlap;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final steps = NahwHeroSteps(lesson: lesson, current: current, onOpen: onOpen);
    return AppHero(
      title: lesson.title,
      kicker: kicker,
      kickerPill: true,
      overlap: overlap,
      wipe: false,
      trailing: wide ? Align(alignment: AlignmentDirectional.bottomEnd, child: FractionallySizedBox(widthFactor: .6, child: steps)) : null,
      bottom: wide ? null : steps,
    );
  }
}

/// The step's name over one segment per step; done and current segments are lit.
class NahwHeroSteps extends StatelessWidget {
  const NahwHeroSteps({super.key, required this.lesson, required this.current, this.onOpen});

  final NahwLesson lesson;
  final String current;
  final ValueChanged<String>? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final stages = lesson.visibleStages;
    final steps = [kNahwExplainStep, for (final s in stages) s.key];
    final at = steps.indexOf(current).clamp(0, steps.length - 1);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(nahwStepName(steps[at]), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
      Row(children: [
        for (var i = 0; i < steps.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpace.xs),
          Expanded(
            child: _HeroStep(
              key: ValueKey('nahw.step.${steps[i]}'),
              index: i,
              count: steps.length,
              name: nahwStepName(steps[i]),
              stage: i == 0 ? null : stages[i - 1],
              lit: i <= at || (i > 0 && stages[i - 1].passed),
              current: i == at,
              onTap: onOpen == null ? null : () => onOpen!(steps[i]),
            ),
          ),
        ],
      ]),
    ]);
  }
}

class _HeroStep extends StatelessWidget {
  const _HeroStep({
    super.key,
    required this.index,
    required this.count,
    required this.name,
    this.stage,
    this.lit = false,
    this.current = false,
    this.onTap,
  });

  final int index, count;
  final String name;
  final NahwStage? stage;
  final bool lit, current;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = stage;
    final state = (s?.locked ?? false)
        ? t('مقفول', 'Locked')
        : (s?.passed ?? false)
            ? t('أُنجزت', 'Done')
            : current
                ? t('مفتوح الآن', 'Open now')
                : t('متاح', 'Open');
    return Semantics(
      button: onTap != null,
      selected: current,
      label: [t('الخطوة ${index + 1} من $count', 'Step ${index + 1} of $count'), name, state].join('، '),
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: SizedBox(
            height: AppTouch.min,
            child: Center(
              child: AnimatedContainer(
                duration: AppMotion.of(context).fast,
                height: AppSpace.xs + AppSpace.xxs,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  color: lit ? null : c.heroGlass,
                  gradient: lit ? LinearGradient(colors: [c.kit.warmOnDark, c.onHero]) : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// [card] riding up over [hero] (Stu2Nahw: one white card under the gradient), or alone in the padded list when
/// there is no hero (the views pumped on their own).
Widget nahwFramed(Widget? hero, Widget card) {
  if (hero == null) return ListView(padding: AppSpace.card, children: [card]);
  return ListView(padding: const EdgeInsets.only(bottom: AppSpace.xl), children: [
    AppHeroOverlap(
      hero: hero,
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
        child: AppWidthBox(width: AppWidth.reading, gutters: false, child: card),
      ),
    ),
  ]);
}

class NahwReadingView extends StatelessWidget {
  const NahwReadingView({super.key, required this.lesson, this.onStart, this.startLabel, this.hero, this.startIcon, this.top, this.footer});

  final NahwLesson lesson;
  final VoidCallback? onStart;

  /// The button's trailing icon (null = the forward chevron).
  final IconData? startIcon;

  /// Over the reading card (the "Learn the rules" step: "Rule 2 of 5" and the text size).
  final Widget? top;

  /// Under the button (the "Learn the rules" step: Previous and the quiet Skip).
  final Widget? footer;

  /// The button's words (null = "Start the exercises (n)").
  final String? startLabel;

  /// The lesson's hero the card rides up over (the page gives it).
  final Widget? hero;

  /// One paragraph (Stu2Nahw step=explain): the first is the rule, "Example: …" is its sentence word by word on a warm
  /// board with what follows as ticked lines, and a short line after it is one of them.
  List<Widget> _part(BuildContext context, String text, int at) {
    final m = RegExp(r'^(?:مثال|مثل)\s*:\s*(.+)$').firstMatch(text);
    if (m != null) {
      final bits = [for (final s in m.group(1)!.split(RegExp(r'(?<=[.؟!])\s+'))) if (s.trim().isNotEmpty) s.trim()];
      final words = bits.first.replaceAll(RegExp(r'[.؟!«»]'), '').split(RegExp(r'\s+'));
      return [
        NahwWordBoard(words: words),
        for (final b in bits.skip(1)) ...[AppSpace.gapXs, _NahwPoint(text: b)],
      ];
    }
    if (at > 0 && text.length < 60) return [_NahwPoint(text: text)];
    return [Text(text, style: AppType.section(context).copyWith(fontWeight: FontWeight.w400, height: 1.9, color: context.colors.textDark))];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = lesson.progress;
    final paragraphs = [for (final l in lesson.bodyAr.split('\n')) if (l.trim().isNotEmpty) l.trim()];
    // Stu2Nahw screen=lesson: one card with the reading text, the best result as one quiet line, and the forward
    // button at its foot; one entrance per route
    final x = lesson.extras;
    final start = AppButton.hot(
      key: const ValueKey('nahw.start'),
      label: onStart == null
          ? t('لا تمارين بعد', 'No exercises yet')
          : startLabel ??
              t('ابدأ التمارين (${nahwExercisesText(lesson.exercises.length)})',
                  'Start the exercises (${nahwExercisesText(lesson.exercises.length)})'),
      trailingIcon: startIcon ?? Icons.chevron_right_rounded,
      size: AppButtonSize.lg,
      expand: true,
      onPressed: onStart,
    );
    final foot = footer;
    final card = AppReveal(
      group: 'nahw.reading',
      index: 0,
      child: AppCard(
        padding: AppSpace.card,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (p != null) ...[
            Semantics(
              container: true,
              excludeSemantics: true,
              label: p.completed
                  ? t('أتممته، أفضل نتيجة ${p.percent}%', 'Completed · best ${p.percent}%')
                  : t('أفضل نتيجة ${p.percent}%، المحاولات ${p.attempts}', 'Best ${p.percent}% · ${p.attempts} attempts'),
              child: Row(children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: SizedBox(
                      height: AppSpace.xs,
                      child: AppFill(
                        value: p.percent / 100,
                        builder: (context, f) => Stack(fit: StackFit.expand, children: [
                          ColoredBox(color: c.inputBg),
                          FractionallySizedBox(
                            alignment: AlignmentDirectional.centerStart,
                            widthFactor: f.clamp(0.0, 1.0),
                            child: ColoredBox(color: p.completed ? c.success : c.primary),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Flexible(
                  child: Text(
                    p.completed ? t('أتممته، ${p.percent}%', 'Completed · ${p.percent}%') : t('أفضل نتيجة ${p.percent}%', 'Best ${p.percent}%'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.meta(context),
                  ),
                ),
              ]),
            ),
            AppSpace.gapMd,
          ],
          // the lesson text is Arabic (the subject is Arabic grammar): always right to left
          Directionality(
            textDirection: TextDirection.rtl,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < paragraphs.length; i++) ...[
                if (i > 0) AppSpace.gapSm,
                ..._part(context, paragraphs[i], i),
              ],
            ]),
          ),
          if (x.isEmpty) ...[AppSpace.gapLg, start, if (foot != null) ...[AppSpace.gapSm, foot]],
        ]),
      ),
    );
    final head = top;
    if (x.isEmpty && head == null) return nahwFramed(hero, card);
    if (x.isEmpty) return nahwFramed(hero, Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [head!, AppSpace.gapMd, card]));
    // the examples and the common mistakes follow the rule; the way on is at the end of the reading
    return nahwFramed(
      hero,
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (head != null) ...[head, AppSpace.gapMd],
        card,
        if (x.examples.isNotEmpty) ...[AppSpace.gapMd, NahwExamplesCard(examples: x.examples, attribution: x.attribution)],
        if (x.mistakes.isNotEmpty) ...[AppSpace.gapMd, NahwMistakesCard(mistakes: x.mistakes)],
        AppSpace.gapLg,
        start,
        if (foot != null) ...[AppSpace.gapSm, foot],
      ]),
    );
  }
}

/// What the student does on an exercise of [kind], as the pill on the round's card.
String nahwKindHint(String kind) => switch (kind) {
      'word' => t('اضغط على الكلمة', 'Tap the word'),
      'choose' => t('اختر الإجابة', 'Pick the answer'),
      'case_ending' => t('اختر الحركة', 'Pick the ending'),
      'fill' => t('أكمل الجملة', 'Fill the gap'),
      'classify' => t('اضغط على الكلمة ثم على مجموعتها', 'Tap a word, then its group'),
      'fix' => t('اضغط على الكلمة الخاطئة', 'Tap the wrong word'),
      _ => t('أجب', 'Answer'),
    };

class NahwRoundView extends StatelessWidget {
  const NahwRoundView({
    super.key,
    required this.exercise,
    required this.index,
    required this.total,
    required this.response,
    required this.onChanged,
    this.score = 0,
    this.checked = false,
    this.onCheck,
    this.onNext,
    this.reveal = true,
    this.label,
    this.hero,
    this.onHide,
    this.onSkip,
    this.onBack,
    this.test = true,
    this.segments = false,
    this.busy = false,
    this.error,
    this.count,
    this.tag,
  });

  /// "Hide this question" (null: not offered).
  final Future<void> Function()? onHide;

  /// A level test or a review: go on without an answer / to the question before.
  final VoidCallback? onSkip, onBack;

  /// With [reveal] off: a test ("Finish the test"), or a review of rules (false).
  final bool test;

  /// The progress as one segment per question (Stu2Quran 133) instead of the thin bar.
  final bool segments;

  /// The answers are being sent / why that failed.
  final bool busy;
  final String? error;

  /// "Review 2 of 5" and the pill's words (null: "Exercise 2 of 5", what to do).
  final String? count, tag;

  final NahwExercise exercise;
  final int index;
  final int total;

  /// Null: not shown (a test keeps its score for the end).
  final int? score;
  final NahwResponse response;
  final bool checked;
  final ValueChanged<NahwResponse> onChanged;
  final VoidCallback? onCheck;
  final VoidCallback? onNext;

  /// Practice: Check, then the verdict and its explanation. Test (false): Next, nothing shown until the end.
  final bool reveal;

  /// The stage's name ("Practice", "Test"): the hero shows it; kept for callers without a hero.
  final String? label;

  /// The lesson's hero the card rides up over (the page gives it).
  final Widget? hero;

  /// More questions than this and a segment is too small to see.
  static const int _maxSegments = 20;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final g = checked ? nahwGrade(exercise, response) : null;
    final last = index + 1 >= total;
    final why = exercise.explanation.trim();
    final count = this.count ?? appDigits(t('تمرين ${index + 1} من $total', 'Exercise ${index + 1} of $total'));
    // the stage's name is on the hero over its segments
    final head = [if (hero == null && label != null && label!.isNotEmpty) label!, count, if (score != null) appDigits(t('صح: $score', 'Right: $score'))].join(' · ');
    // Stu2Nahw step=ex: the count and what to do on one line, the exercise, then Check / Next as the forward button
    final card = AppCard(
      padding: AppSpace.card,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          label: head,
          child: ExcludeSemantics(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpace.sm,
              runSpacing: AppSpace.xs,
              children: [
                Text(head, style: AppType.meta(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w600)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
                  decoration: BoxDecoration(color: k.ok.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
                  child: Text(tag ?? nahwKindHint(nahwWordChoice(exercise) == null ? exercise.kind : 'word'),
                      style: AppType.meta(context).copyWith(color: k.ok.ink, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        ),
        // the round's progress as a thin bar (the hero's segments are the lesson's path)
        AppSpace.gapSm,
        if (segments && total <= _maxSegments)
          ExcludeSemantics(
            child: Row(children: [
              for (var i = 0; i < total; i++) ...[
                if (i > 0) const SizedBox(width: AppSpace.xxs),
                Expanded(
                  child: Container(
                    height: AppSpace.xxs + AppBorder.strong,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      color: i < index ? k.ok.color : (i == index ? k.ok.ink : k.track),
                    ),
                  ),
                ),
              ],
            ]),
          )
        else
          ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: LinearProgressIndicator(
            value: total <= 0 ? 0 : ((index + (checked || !reveal && response.complete(exercise) ? 1 : 0)) / total).clamp(0.0, 1.0),
            minHeight: AppSpace.xxs,
            color: k.ok.color,
            backgroundColor: c.inputBg,
          ),
        ),
        if (!reveal) ...[
          AppSpace.gapXs,
          Text(test ? t('تظهر الإجابات بعد إنهاء الاختبار.', 'The answers show once you finish the test.') : 'nh_rev_note'.tr,
              style: AppType.meta(context)),
        ],
        AppSpace.gapMd,
        NahwExerciseView(exercise: exercise, response: response, checked: checked, onChanged: onChanged),
        AppSpace.gapMd,
        if (error != null) ...[
          Semantics(liveRegion: true, child: Text(error!, style: AppType.body(context).copyWith(color: c.danger))),
          AppSpace.gapSm,
        ],
        if (!reveal)
          AppButton.hot(
            key: const ValueKey('nahw.next'),
            label: last ? (test ? t('أنهِ الاختبار', 'Finish the test') : 'nh_rev_finish'.tr) : t('التالي', 'Next'),
            busy: busy,
            trailingIcon: last ? Icons.flag_rounded : Icons.chevron_right_rounded,
            size: AppButtonSize.lg,
            expand: true,
            onPressed: response.complete(exercise) && !busy ? onNext : null,
          )
        else if (g == null)
          AppButton.hot(
            key: const ValueKey('nahw.check'),
            label: t('تحقّق', 'Check'),
            size: AppButtonSize.lg,
            expand: true,
            onPressed: response.complete(exercise) ? onCheck : null,
          )
        else ...[
          // the feedback rises in once and a right answer gets the light celebration (D-1611); a wrong one is the
          // calm primary panel with the right answer and why, never the error red
          SlFeedbackIn(
            key: ValueKey('nahw.feedback.in.${exercise.id}'),
            child: Stack(clipBehavior: Clip.none, children: [
              LearnFeedback(
                key: const ValueKey('nahw.feedback'),
                correct: g.correct,
                neutral: !g.correct,
                title: g.correct
                    ? null
                    : exercise.kind == 'classify' && g.score > 0
                        ? nahwPartText(g)
                        : t('ليست هذه، وإليك السبب', 'Not this one: here is why'),
                explanation: g.correct
                    ? why
                    : [t('الإجابة الصحيحة: ${nahwAnswerText(exercise)}', 'The right answer: ${nahwAnswerText(exercise)}'), if (why.isNotEmpty) why]
                        .join('\n'),
              ),
              if (g.correct) const Positioned.fill(child: SlCelebration()),
            ]),
          ),
          AppSpace.gapMd,
          AppButton.hot(
            key: const ValueKey('learn.feedback.action'),
            label: last ? t('النتيجة', 'See the result') : t('التالي', 'Next'),
            trailingIcon: Icons.chevron_right_rounded,
            size: AppButtonSize.lg,
            expand: true,
            onPressed: onNext,
          ),
        ],
        if (onBack != null || onSkip != null || onHide != null) ...[
          AppSpace.gapXs,
          Wrap(alignment: WrapAlignment.center, spacing: AppSpace.xs, children: [
            if (onBack != null)
              AppButton.ghost(
                key: const ValueKey('nahw.back'),
                label: 'nh_previous'.tr,
                icon: Icons.chevron_left_rounded,
                size: AppButtonSize.sm,
                onPressed: busy ? null : onBack,
              ),
            if (onSkip != null)
              AppButton.ghost(key: const ValueKey('nahw.skip'), label: 'nh_skip'.tr, size: AppButtonSize.sm, onPressed: busy ? null : onSkip),
            if (onHide != null) NahwHideButton(key: const ValueKey('nahw.hide'), onPressed: busy ? null : onHide),
          ]),
        ],
      ]),
    );
    return nahwFramed(hero, card);
  }
}

/// A short line of the explanation with its toned glyph: a question, an answer, a sign.
class _NahwPoint extends StatelessWidget {
  const _NahwPoint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final set = AppAreaScope.of(context);
    return Row(children: [
      Container(
        width: AppIconSize.xl,
        height: AppIconSize.xl,
        decoration: BoxDecoration(color: set.tint, borderRadius: BorderRadius.circular(AppRadius.control)),
        child: Icon(text.contains('؟') ? Icons.help_outline_rounded : Icons.check_rounded, size: AppIconSize.sm, color: set.ink),
      ),
      const SizedBox(width: AppSpace.sm),
      Expanded(child: Text(text, style: AppType.bodyStrong(context).copyWith(color: context.colors.textDark, height: 1.8, fontFamilyFallback: AppFonts.fallback))),
    ]);
  }
}
