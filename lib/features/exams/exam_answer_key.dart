// The exam preview, the model answer and sending it to students (D-2780 – D-2789; plan D:/platform/EXAMKEY_PLAN.md).
// Pure parts (unit-tested: test/org/exam_answer_key_test.dart): [PreviewPaper] (`GET /exams/{id}/preview`),
// [PreviewQuestion], [QuestionReveal] (what a sitting card draws read-only), [KeyReleaseState] (the send status),
// [KeySendOutcome], the code texts and [ExamAnswerKeyApi]. The widgets are in exam_preview_screen.dart and
// exam_answer_key_send_sheet.dart. The app never decides a key: it shows what the server released.
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMap, asMapList, t;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart';
import 'package:flutter_education_app/features/exams/exam_grading.dart';
import 'package:flutter_education_app/features/exams/exam_taking.dart';

String? _text(Object? v) {
  final s = '${v ?? ''}'.trim();
  return s.isEmpty ? null : s;
}

/// What a read-only question card draws over its options: the right ones (ok tint), the student's picks (outlined, wrong
/// ones in the live tint), and for open types the model text + rubric. [display] is the server's readable answer.
class QuestionReveal {
  const QuestionReveal({
    this.correctIds = const {},
    this.studentPickIds = const {},
    this.modelText,
    this.rubric = const [],
    this.display,
    this.verdict,
  });
  final Set<String> correctIds;
  final Set<String> studentPickIds;
  final String? modelText;
  final List<ResultRubricRow> rubric;

  /// The correct answer as readable text (letters resolved, blanks / pairs spelled out).
  final String? display;

  /// `correct` | `wrong` | `partial` | null (a preview has none).
  final String? verdict;

  bool get hasModel => modelText != null && modelText!.isNotEmpty;

  /// The reveal of a previewed question: option ids of its public key.
  factory QuestionReveal.fromPreview(PreviewQuestion q) => QuestionReveal(
        correctIds: q.correctIds,
        modelText: q.modelAnswer,
        rubric: q.rubric,
        display: q.keyDisplay,
      );

  /// The reveal of a student's answer: their picks against the key's option ids.
  factory QuestionReveal.fromAnswer(ResultAnswer a, {String? verdict}) => QuestionReveal(
        correctIds: optionIdsOf(a.correctAnswer),
        studentPickIds: optionIdsOf(a.yourAnswer),
        modelText: a.modelAnswer,
        rubric: a.rubric,
        display: a.correctDisplay,
        verdict: verdict,
      );
}

/// Option ids named by an answer or a key value: `{correct: "o1"}`, `{correct: [..]}`, `{option: ..}`, `{options: [..]}`,
/// `{accept_any: [..]}`, a bare id or a list of them. A non-id key (blanks, pairs, a number) gives none.
Set<String> optionIdsOf(Object? v) {
  final out = <String>{};
  void add(Object? x) {
    if (x is bool) return;
    if (x is String && x.isNotEmpty) out.add(x);
    if (x is List) {
      for (final e in x) {
        add(e);
      }
    }
  }

  if (v is Map) {
    for (final k in const ['correct', 'option', 'options', 'accept_any']) {
      add(v[k]);
    }
  } else {
    add(v);
  }
  return out;
}

/// One previewed question: the body is byte-identical to the sitting's, the key is the teacher's.
class PreviewQuestion {
  PreviewQuestion({
    required this.questionId,
    required this.type,
    required this.points,
    required this.body,
    this.key = const {},
    this.keyDisplay,
    this.modelAnswer,
    this.rubric = const [],
    this.explanation,
    this.teacherNotes,
  });
  final int questionId;
  final String type;
  final double points;
  final Map<String, dynamic> body;
  final Map<String, dynamic> key;
  final String? keyDisplay;
  final String? modelAnswer;
  final List<ResultRubricRow> rubric;
  final String? explanation;
  final String? teacherNotes;

  Set<String> get correctIds => (type == 'mcq_single' || type == 'mcq_multi' || type == 'true_false') ? optionIdsOf(key) : const {};

  /// Open types are marked by hand or by keywords: a model text and no single right option.
  bool get isOpen => type == 'short_answer' || type == 'essay' || type == 'file_upload';

  factory PreviewQuestion.fromJson(Map<String, dynamic> j) => PreviewQuestion(
        questionId: asInt(j['question_id']),
        type: '${j['type'] ?? ''}',
        points: j['points'] is num ? (j['points'] as num).toDouble() : double.tryParse('${j['points']}') ?? 0,
        body: asMap(j['body']),
        key: asMap(j['key']),
        keyDisplay: _text(j['key_display']),
        modelAnswer: _text(j['model_answer']),
        rubric: [for (final r in asMapList(j['rubric'])) ResultRubricRow.fromJson(r)],
        explanation: _text(j['explanation']),
        teacherNotes: _text(j['teacher_notes']),
      );
}

/// The exam's header facts of the preview.
class PreviewExam {
  PreviewExam({
    required this.id,
    required this.title,
    this.description,
    this.durationMinutes,
    this.totalPoints = 0,
    this.questionCount = 0,
    this.delivery = '',
    this.shuffleQuestions = false,
    this.shuffleOptions = false,
    this.pooled = false,
    this.hasPaperFile = false,
  });
  final int id;
  final String title;
  final String? description;
  final int? durationMinutes;
  final double totalPoints;
  final int questionCount;
  final String delivery;
  final bool shuffleQuestions;
  final bool shuffleOptions;
  final bool pooled;
  final bool hasPaperFile;

  /// "Reshuffle" makes sense only when the order can differ between students.
  bool get canReshuffle => shuffleQuestions || shuffleOptions || pooled;

  factory PreviewExam.fromJson(Map<String, dynamic> j) => PreviewExam(
        id: asInt(j['id']),
        title: '${j['title'] ?? ''}',
        description: _text(j['description']),
        durationMinutes: j['duration_minutes'] == null ? null : asInt(j['duration_minutes']),
        totalPoints: j['total_points'] is num ? (j['total_points'] as num).toDouble() : double.tryParse('${j['total_points']}') ?? 0,
        questionCount: asInt(j['question_count']),
        delivery: '${j['delivery'] ?? ''}',
        shuffleQuestions: j['shuffle_questions'] == true,
        shuffleOptions: j['shuffle_options'] == true,
        pooled: j['pooled'] == true,
        hasPaperFile: j['has_paper_file'] == true,
      );
}

/// `GET /exams/{id}/preview`: the exam as a student would get it, with the key beside every question. [paper] is the
/// SAME [Paper] the sitting builds from (so `ExamQuestionCard` draws it unchanged); [questions] holds the key side by
/// question id.
class PreviewPaper {
  PreviewPaper({required this.exam, required this.seed, this.form, this.forms = const [], required this.paper, required this.questions});
  final PreviewExam exam;
  final int seed;
  final String? form;

  /// Printed versions ("A", "B"…); empty = one.
  final List<String> forms;
  final Paper paper;
  final Map<int, PreviewQuestion> questions;

  PreviewQuestion? questionOf(int questionId) => questions[questionId];

  int get openCount => questions.values.where((q) => q.isOpen).length;

  /// The sum of the questions' points (the header's «مجموع الدرجات» when the exam does not say).
  double get pointsTotal => questions.values.fold(0.0, (a, q) => a + q.points);

  factory PreviewPaper.fromJson(Map<String, dynamic> j) {
    final p = asMap(j['paper']);
    final qs = <int, PreviewQuestion>{};
    for (final s in asMapList(p['sections'])) {
      for (final q in asMapList(s['questions'])) {
        final pq = PreviewQuestion.fromJson(q);
        qs[pq.questionId] = pq;
      }
    }
    return PreviewPaper(
      exam: PreviewExam.fromJson(asMap(j['exam'])),
      seed: asInt(j['seed']),
      form: _text(j['form']),
      forms: [for (final f in (j['forms'] is List ? j['forms'] as List : const [])) '$f'],
      paper: Paper.fromJson(p),
      questions: qs,
    );
  }
}

/// Where the model answer stands for one exam (`exam.settings.key_release`) or one attempt (`flags.key_sent`).
class KeyReleaseState {
  const KeyReleaseState({this.all = false, this.sentAt, this.explain = false, this.sentCount, this.total});
  final bool all;
  final String? sentAt;
  final bool explain;

  /// Attempts that can see it / attempts counted (null = the list did not say).
  final int? sentCount;
  final int? total;

  bool get any => all || sentAt != null || (sentCount ?? 0) > 0;

  /// `release` is `settings.key_release` `{all, at, by, explain}`; null / empty = not sent.
  factory KeyReleaseState.fromSettings(Object? release, {int? sentCount, int? total}) {
    final m = release is Map ? asMap(release) : const <String, dynamic>{};
    return KeyReleaseState(
        all: m['all'] == true, sentAt: _text(m['at']), explain: m['explain'] == true, sentCount: sentCount, total: total);
  }

  /// An attempt's flags: `key_sent` (iso string) and `key_explain` ("1" | "0").
  factory KeyReleaseState.fromFlags(Object? flags) {
    final m = flags is Map ? asMap(flags) : const <String, dynamic>{};
    return KeyReleaseState(sentAt: _text(m['key_sent']), explain: '${m['key_explain']}' == '1');
  }

  /// The card's status line: «لم يُرسل» / «أُرسل إلى ١٢ من ٣٠» / «أُرسل للجميع».
  String get statusText {
    if (all) return t('أُرسل للجميع', 'Sent to everyone');
    if ((sentCount ?? 0) > 0) {
      return total == null
          ? t('أُرسل إلى $sentCount', 'Sent to $sentCount')
          : t('أُرسل إلى $sentCount من $total', 'Sent to $sentCount of $total');
    }
    if (sentAt != null) return t('أُرسل', 'Sent');
    return t('لم يُرسل', 'Not sent');
  }
}

/// `{sent, waiting, already, skipped:[{attempt_id, reason}], notified, mail:{configured, delivered, guests}}`.
class KeySendOutcome {
  KeySendOutcome({
    this.sent = 0,
    this.waiting = 0,
    this.already = 0,
    this.skipped = const [],
    this.notified = 0,
    this.mailConfigured = true,
    this.mailDelivered = true,
    this.mailGuests = 0,
  });
  final int sent;
  final int waiting;
  final int already;
  final List<({int attemptId, String reason})> skipped;
  final int notified;
  final bool mailConfigured;
  final bool mailDelivered;
  final int mailGuests;

  /// The e-mail did not go (the release stands): the teacher is told to send again.
  bool get mailFailed => mailConfigured && !mailDelivered;

  factory KeySendOutcome.fromJson(Map<String, dynamic> j) {
    final mail = asMap(j['mail']);
    return KeySendOutcome(
      sent: asInt(j['sent']),
      waiting: asInt(j['waiting']),
      already: asInt(j['already']),
      skipped: [for (final s in asMapList(j['skipped'])) (attemptId: asInt(s['attempt_id']), reason: '${s['reason'] ?? ''}')],
      notified: asInt(j['notified']),
      mailConfigured: mail['configured'] != false,
      mailDelivered: mail['delivered'] != false,
      mailGuests: asInt(mail['guests']),
    );
  }

  /// The notice after sending.
  String get text {
    final b = StringBuffer();
    if (sent > 0) {
      b.write(t('أُرسل نموذج الإجابة إلى $sent', 'The model answer was sent to $sent'));
    } else if (already > 0) {
      b.write(t('أُرسل من قبل', 'Already sent'));
    } else {
      b.write(t('لم يُرسل شيء', 'Nothing was sent'));
    }
    if (waiting > 0) b.write(t('، وينتظر $waiting اكتمال التصحيح', ', and $waiting wait for their marking to finish'));
    if (skipped.isNotEmpty) b.write(t('، وتُخطي ${skipped.length}', ', and ${skipped.length} were skipped'));
    if (mailFailed) b.write(t('. لم تُرسل الرسائل البريدية، أعد الإرسال', '. The e-mails were not sent, send again'));
    return b.toString();
  }

  /// Why one attempt was skipped, in words.
  static String skipReasonText(String reason) => switch (reason) {
        'no_answers' => t('درجة مستوردة بلا إجابات', 'An imported mark with no answers'),
        'attempt_open' => t('ما زال الطالب يجيب', 'The student is still answering'),
        'attempt_void' => t('المحاولة ملغاة', 'The attempt is cancelled'),
        _ => reason,
      };
}

/// `409 exam_not_over {ends_at, open_attempts}`: the exam must end (and nobody still answering) before the key goes out.
class ExamNotOver {
  ExamNotOver({this.endsAt, this.openAttempts = 0});
  final DateTime? endsAt;
  final int openAttempts;

  /// null = the failure is not "exam not over".
  static ExamNotOver? from(EngineResult r) {
    if (r.ok || r.code != 'exam_not_over') return null;
    return ExamNotOver(endsAt: examParseUtc(r.detail['ends_at']), openAttempts: asInt(r.detail['open_attempts']));
  }

  /// «٢ طالب ما زالوا يجيبون»; empty when nobody is.
  String get stillAnswering =>
      openAttempts > 0 ? t('$openAttempts طالب ما زالوا يجيبون', '$openAttempts students are still answering') : '';
}

/// `409 key_released {count}`: the action is refused while the model answer is out (withdraw it first).
int? keyReleasedCount(EngineResult r) => !r.ok && r.code == 'key_released' ? asInt(r.detail['count']) : null;

/// Bilingual texts for the codes of the preview, the send and the guest result link; null = not one of ours.
String? keyCodeTextOrNull(String? code, {Map<String, dynamic> detail = const {}}) => switch (code) {
      'exam_not_over' => t('لا يمكن إرسال نموذج الإجابة قبل انتهاء الاختبار', 'The model answer cannot be sent before the exam is over'),
      'attempt_open' => t('ما زال الطالب يجيب عن الاختبار', 'The student is still answering'),
      'attempt_void' => t('هذه المحاولة ملغاة', 'This attempt is cancelled'),
      'key_released' => t('نموذج الإجابة مُرسَل، اسحبه أولًا ثم أعد المحاولة', 'The model answer is out: withdraw it first, then try again'),
      'no_answers' => t('درجة مستوردة بلا إجابات', 'An imported mark with no answers'),
      'review_pending' => t('بعض الإجابات لم يكتمل تصحيحها', 'Some answers are not marked yet'),
      'result_link_invalid' => t('رابط النتيجة غير صحيح', 'This result link is not valid'),
      'result_link_expired' => t('انتهت صلاحية رابط النتيجة', 'This result link has expired'),
      'guest_scope' => t('هذا الرابط يفتح نتيجتك فقط', 'This link opens your result only'),
      'exam_not_found' => t('الاختبار غير موجود', 'The exam does not exist'),
      _ => null,
    };

/// [keyCodeTextOrNull], then the general exam texts, then the server's own message.
String keyCodeText(EngineResult r) {
  final own = keyCodeTextOrNull(r.code, detail: r.detail);
  if (own != null) return own;
  final c = r.code;
  if (c != null && c.isNotEmpty) {
    final g = examCodeText(c);
    if (g != c) return g;
  }
  return r.message.isNotEmpty ? r.message : (c ?? '');
}

/// The calls (every body is built here, so a test can read what was sent).
class ExamAnswerKeyApi {
  ExamAnswerKeyApi([ApiClient? api]) : _api = api ?? ApiClient();
  final ApiClient _api;
  static const base = ExamEngineApi.base;

  /// [form]: a printed version ("B"); [seed]: another order of a shuffled exam (default = the exam id, server side);
  /// [all]: every placed question in exam order (pools unrolled).
  Future<EngineResult> preview(int examId, {String? form, int? seed, bool all = false}) =>
      engineCall(() => _api.get('$base/exams/$examId/preview', queryParams: {
            if (form != null && form.isNotEmpty) 'form': form,
            'seed': ?seed,
            if (all) 'all': 1,
          }));

  static Map<String, dynamic> sendBody({List<int>? attemptIds, bool all = false, bool gradedOnly = false, bool explain = true, bool notifyAgain = false}) => {
        if (attemptIds != null && attemptIds.isNotEmpty) 'attempt_ids': attemptIds,
        if (all) 'all': true,
        if (gradedOnly) 'graded_only': true,
        'explain': explain,
        if (notifyAgain) 'notify_again': true,
      };

  Future<EngineResult> send(int examId,
          {List<int>? attemptIds, bool all = false, bool gradedOnly = false, bool explain = true, bool notifyAgain = false}) =>
      engineCall(() => _api.post('$base/exams/$examId/answer-key/send',
          body: sendBody(attemptIds: attemptIds, all: all, gradedOnly: gradedOnly, explain: explain, notifyAgain: notifyAgain)));

  Future<EngineResult> withdraw(int examId, {List<int>? attemptIds, bool all = false}) => engineCall(() => _api.post(
      '$base/exams/$examId/answer-key/withdraw',
      body: {if (attemptIds != null && attemptIds.isNotEmpty) 'attempt_ids': attemptIds, if (all) 'all': true}));

  /// Exactly the `answers[]` the student gets (the teacher's «معاينة ما سيصل للطالب»).
  Future<EngineResult> keyView(int attemptId) => engineCall(() => _api.get('$base/attempts/$attemptId/key-view'));

  /// The guest's e-mailed link: public, no account. `{attempt_id, exam:{title}, result}`.
  Future<EngineResult> guestResult(String token) =>
      engineCall(() => _api.post('$base/public/invites/result', body: {'token': token}, auth: false));
}

/// The answers of a `key-view` / result reply as [ResultAnswer]s.
List<ResultAnswer> keyViewAnswers(Map<String, dynamic> reply) => [for (final a in asMapList(reply['answers'])) ResultAnswer.fromJson(a)];
