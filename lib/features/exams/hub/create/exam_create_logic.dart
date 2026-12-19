// The "New exam" wizard of the Exam Hub, pure part: what the teacher has chosen so far, which steps that means, what
// each step says in the summary, and the problems stated before they bite. No widget and no call lives here.
//
// Online (D-661, unchanged): Where (a course, an organization or personal) → How (online) → Questions → Settings.
//
// On paper (D-697, the owner's flow): Where → How (on paper) → Questions (any type: the layout follows them) → Answer
// sheet (the four layouts of offline_flow.dart, the best fit preselected) → Bubble form (layouts 2 / 3 only: a ready
// sheet, an example sheet imported, or a new one designed) → Copies (one generic copy, or one per student) → Students
// (per student and no course only: an Excel / CSV list; a course's roster is automatic) → Attributes (what each copy
// carries, per student; generic bubble copies of a course say what the students shade) → Paper design → Review and
// create. A step that does not apply is not in the list at all.
//
// Unit-tested in test/org/exam_hub_f2_test.dart and test/org/offline_flow_test.dart.
library;

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart' show sharedCoursesCount;

import 'package:flutter_education_app/features/exams/exam_all.dart' show NewExamPlace;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show fmtPoints;
import 'package:flutter_education_app/features/exams/exam_info_fields.dart' show ExamInfoField, examInfoFieldsJson;
import 'package:flutter_education_app/features/exams/exam_quick.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_settings.dart' show proctorPresetName;
import 'package:flutter_education_app/features/exams/paper/exam_setup.dart' show ObjectiveQuestion, OmrTemplateItem;
import 'package:flutter_education_app/features/exams/paper/omr_counts.dart' show omrMinutesText;
import 'package:flutter_education_app/features/exams/hub/create/answer_format.dart';
import 'package:flutter_education_app/features/exams/hub/create/answer_sheet_plan.dart';
import 'package:flutter_education_app/features/exams/hub/create/offline_flow.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_audience.dart';

export 'package:flutter_education_app/features/exams/hub/create/answer_format.dart';
export 'package:flutter_education_app/features/exams/hub/create/answer_sheet_plan.dart';
export 'package:flutter_education_app/features/exams/hub/create/offline_flow.dart';
export 'package:flutter_education_app/features/exams/hub/create/exam_audience.dart';

/// `answer` is "How": online or on paper. `publish` is the online exam's Settings; `review` is the paper exam's last step
/// (its own settings, the versions, live in Copies). `sheets` is Copies, `identify` the student list of an exam with no
/// course.
enum CreateStep { where, visibility, answer, questions, layout, template, publish, sheets, identify, attributes, design, review }

enum CreateType { normal, bubble }

enum PublishKind { electronic, paper }

/// One printed exam per version, or a paper named for each student (follows Copies).
enum PaperPlan { versions, personal }

/// The question types a bubble can hold, in the order of the "add a question" row.
const kBubbleQuestionTypes = <String>['mcq_single', 'true_false'];

/// The written types (they go in the question paper).
const kWrittenQuestionTypes = <String>['short_answer', 'essay'];

/// How the printed versions are told apart. QR is what the scanner reads; the printed code is for people. Not "bubble":
/// not every sheet has a version row to shade.
const kVersionMarkers = <String>['qr', 'printed'];

String questionsCountText(int n) =>
    countText(n, ar1: 'سؤال واحد', ar2: 'سؤالان', arFew: '{n} أسئلة', arMany: '{n} سؤالًا', en1: '1 question', en: '{n} questions');

String versionsCountText(int n) =>
    countText(n, ar1: 'نموذج واحد', ar2: 'نموذجان', arFew: '{n} نماذج', arMany: '{n} نموذجًا', en1: '1 version', en: '{n} versions');

/// "5 marks" with Arabic's forms; a fraction takes the singular.
String marksCountText(double v) => v == v.roundToDouble()
    ? countText(v.toInt(), ar1: 'درجة واحدة', ar2: 'درجتان', arFew: '{n} درجات', arMany: '{n} درجة', en1: '1 mark', en: '{n} marks')
    : t('${fmtPoints(v)} درجة', '${fmtPoints(v)} marks');

/// A question a bubble sheet can carry (in some layout).
bool bubbleCanHold(String type) => const {...kMcqTypes, 'true_false'}.contains(type);

class ExamCreatePlan {
  ExamCreatePlan({NewExamPlace? place, String? title})
      : place = place,
        exam = QuickExam(kind: QuickKind.quiz, courseId: place?.courseId, orgId: place?.orgId, title: title);

  NewExamPlace? place;
  QuickExam exam;

  /// The other courses of this online exam (SHARED_EXAM_PLAN; ticked in the «الدورات» step since D-2463, in the order
  /// they were ticked); the home course is [QuickExam.courseId], the first one ticked, and is never in here.
  Set<int> extraCourseIds = {};

  /// Every course of the exam, the home course first.
  List<int> get courseIds => [if (exam.courseId != null) exam.courseId!, ...extraCourseIds.where((c) => c != exam.courseId)];

  /// The «الظهور» step (D-2463): where the exam shows inside the course pages.
  ExamVisibility visibility = ExamVisibility.all;

  /// The courses ticked under "some courses".
  Set<int> shownIds = {};

  /// The courses whose page shows the exam.
  Set<int> get shownCourseIds => switch (visibility) {
        ExamVisibility.all => courseIds.toSet(),
        ExamVisibility.none => <int>{},
        ExamVisibility.some => shownIds.where(courseIds.contains).toSet(),
      };

  /// Who may take it, and the invitation options (the Settings step).
  final ExamAudience audience = ExamAudience();

  /// `exam.shared_courses` was on when the wizard opened: only then are the audience and the purpose written (off, the
  /// settings are exactly the ones before D-2463).
  bool sharedOn = false;

  /// The access code goes in the invitation email (off unless the teacher ticks it).
  bool inviteSendCode = false;

  /// «نهاية دورة»; «بداية دورة» is the entry role of [exam] itself.
  bool finalExam = false;

  /// «بيانات يكتبها الطالب» (back D-2730): ungraded details asked before the first question, online exams only.
  List<ExamInfoField> infoFields = [];

  /// The teacher touched the list (an emptied list is sent then, so a removed field leaves the draft too).
  bool infoFieldsEdited = false;

  ExamPurpose get purpose => exam.isEntry ? ExamPurpose.entry : (finalExam ? ExamPurpose.finalExam : ExamPurpose.none);

  void setPurpose(ExamPurpose v) {
    exam.setEntry(v == ExamPurpose.entry);
    finalExam = v == ExamPurpose.finalExam;
    if (v != ExamPurpose.finalExam) exam.certificateId = null;
    if (v == ExamPurpose.entry) audience.kind = AudienceKind.all;   // an entry exam is for the course's visitors
  }

  /// How students answer: online, or a paper format that follows [layout]; [type] and [publish] follow it.
  AnswerFormat? answer;

  /// The paper's answer-sheet layout (D-697); null until the Answer sheet step, and on an online exam.
  PaperLayout? layout;
  CreateType? type;
  OmrTemplateItem? template;
  PublishKind? publish;
  PaperPlan paperPlan = PaperPlan.versions;
  int versions = 1;
  bool shuffleQuestions = true;
  bool shuffleOptions = true;

  /// The exam hall preset of an electronic exam (PROCTOR_PLAN B8 / BZ): `off`, `standard` or `strict`; null = the server's
  /// own seed is kept (nothing is sent).
  String? proctorPreset;

  // the answer sheets (D-687, kept by D-697)
  BubbleSource bubbleSource = BubbleSource.print;

  /// Null = the default: per student with a course, generic without.
  SheetCopies? copies;
  IdSource idSource = IdSource.academic;

  /// The answer-sheet step and the NB2 sheet are on offer (`exam.answer_sheet`, contract: the switch hides the whole
  /// step); the wizard sets it from the kill switch. Off: the best-fit layout, its paper part answered in the booklet.
  bool answerSheetOn = true;

  /// Where the bubble form came from (contract §1 `bubble.source`).
  BubbleFormSource bubbleForm = BubbleFormSource.template;

  /// Students on the uploaded list (an exam with no course).
  int peopleCount = 0;

  /// What each copy carries, in the printed order (the Attributes step, `sheet_plan.attributes`); empty = the server's
  /// default (the name and the exam identifier).
  List<({String key, String label})> attributes = const [];

  /// A paper design was saved for this exam (the Paper design step).
  bool designed = false;

  /// Questions the server holds that this wizard did not write (a Google Forms or Excel import, the full editor): shown
  /// in the one list beside the written ones, removed and moved there, edited in the full editor (D-717).
  List<HeldQuestion> held = [];

  int get importedQuestions => held.length;
  double get importedPoints => held.fold(0.0, (s, h) => s + h.points);
  int get importedNotBubble => held.where((h) => !h.objective).length;

  final _origins = Expando<QuestionOrigin>();
  List<Object> _order = [];

  /// Where a written question came from (generated or typed here).
  QuestionOrigin originOf(QuickQuestion q) => _origins[q] ?? QuestionOrigin.manual;
  void markOrigin(QuickQuestion q, QuestionOrigin o) => _origins[q] = o;

  /// The one list of questions in the exam's order (D-717): every source appends at the end, and the teacher's moves
  /// are kept. A question written here is its object, one held on the server its placement id.
  List<QuestionEntry> get entries {
    final locals = exam.questions;
    final byPlacement = {for (final h in held) h.placementId: h};
    final out = <QuestionEntry>[];
    final seenLocal = <QuickQuestion>{};
    final seenHeld = <int>{};
    for (final k in _order) {
      if (k is QuickQuestion && !seenLocal.contains(k) && locals.any((x) => identical(x, k))) {
        seenLocal.add(k);
        out.add(QuestionEntry.local(k));
      } else if (k is int && byPlacement.containsKey(k) && seenHeld.add(k)) {
        out.add(QuestionEntry.held(byPlacement[k]!));
      }
    }
    for (final q in locals) {
      if (seenLocal.add(q)) out.add(QuestionEntry.local(q));
    }
    for (final h in held) {
      if (seenHeld.add(h.placementId)) out.add(QuestionEntry.held(h));
    }
    _order = [for (final e in out) e.key];
    return out;
  }

  /// How many questions came from each source.
  Map<QuestionOrigin, int> get originCounts {
    final out = <QuestionOrigin, int>{};
    for (final e in entries) {
      final o = e.held?.origin ?? originOf(e.local!);
      out[o] = (out[o] ?? 0) + 1;
    }
    return out;
  }

  /// Moves a question in the one list; the written ones keep the same relative order in [QuickExam.questions].
  void moveEntry(int from, int to) {
    final list = entries;
    if (from < 0 || from >= list.length || to < 0 || to >= list.length || from == to) return;
    final e = list.removeAt(from);
    list.insert(to, e);
    _order = [for (final x in list) x.key];
    final locals = [for (final x in list) if (x.local != null) x.local!];
    exam.questions
      ..clear()
      ..addAll(locals);
  }

  /// The held questions after a read from the server: the ones known keep their origin, new ones take [origin].
  void setHeld(List<HeldQuestion> fresh, QuestionOrigin origin) {
    final keys = [for (final e in entries) e.key];   // the list as it stands: the new ones go after all of it
    final before = {for (final h in held) h.placementId: h.origin};
    held = [for (final h in fresh) h.withOrigin(before[h.placementId] ?? origin)];
    _order = [...keys, for (final h in held) if (!keys.contains(h.placementId)) h.placementId];
  }

  bool get isBubble => type == CreateType.bubble;
  bool get hasCourse => exam.courseId != null;
  bool get isPaper => publish == PublishKind.paper;
  bool get isElectronic => publish == PublishKind.electronic;

  /// What the questions are made of, for the Answer sheet step.
  QuestionMix get mix => QuestionMix.of([for (final q in exam.questions) q.type],
      isFile: exam.isFile, importedObjective: importedQuestions - importedNotBubble, importedOther: importedNotBubble);

  /// Questions that are written (they go in the paper).
  int get writtenQuestionCount => exam.isFile ? 0 : exam.questions.where((q) => answerSheetCanHold(q.type)).length;

  /// Questions that go on the bubble sheet in this layout.
  int get bubbleQuestionCount {
    if (exam.isFile || !isBubble) return 0;
    final types = (layout ?? PaperLayout.bubbleObjective).bubbleTypes;
    return exam.questions.where((q) => types.contains(q.type)).length + importedQuestions - importedNotBubble;
  }

  /// The paper part is answered on the machine-read NB2 sheet (contract default), or in the booklet: an exam made as a
  /// D-661 answer table, or while `exam.answer_sheet` is off.
  WrittenSheet get writtenSheet => answerSheetOn && answer != AnswerFormat.table ? WrittenSheet.nb2 : WrittenSheet.booklet;

  /// The NB2 sheet is printed for the paper part (layouts 1 to 3, written questions or objective ones routed to it).
  bool get wantsAnswerSheet {
    final l = layout;
    if (!isPaper || l == null || l == PaperLayout.questionsOnly || exam.isFile || writtenSheet != WrittenSheet.nb2) return false;
    return exam.questions.any((q) => answerSheetCanHold(q.type) || (bubbleCanHold(q.type) && !l.bubbleTypes.contains(q.type)));
  }

  /// NextBrain prints the bubble sheets (a sheet it can print, and the teacher does not have them already).
  bool get printsBubbleSheets => isBubble && bubbleSource == BubbleSource.print && !ownSheet;

  /// Every paper exam chooses its copies (D-697).
  bool get asksCopies => isPaper;

  SheetCopies get effectiveCopies {
    final c = copies ?? (hasCourse ? SheetCopies.personal : SheetCopies.generic);
    return c == SheetCopies.personal && !personalAllowed ? SheetCopies.generic : c;
  }

  bool get personalSheets => asksCopies && effectiveCopies == SheetCopies.personal;

  /// What each printed copy holds (the Copies step says it plainly, D-716).
  List<CopyPart> copyParts(SheetCopies v) => copyPartsOf(this, v);

  /// Per-student copies of an exam with no course: the students come from an uploaded list.
  bool get needsPeopleFile => personalSheets && !hasCourse;

  /// `settings.sheet_plan` v2 (contract §1): what is printed and for whom; null on an online exam or before a layout.
  OfflinePlan? get offlinePlan {
    final l = layout;
    if (!isPaper || l == null) return null;
    return OfflinePlan(
      layout: l,
      writtenSheet: writtenSheet,
      bubbleSource: l.usesBubble ? bubbleForm : null,
      bubbleIds: [if (l.usesBubble && template != null) template!.id],
      bubblePrint: bubbleSource == BubbleSource.print,
      copies: effectiveCopies,
      fromFile: !hasCourse,
      attributes: [for (final a in attributes) a.key],
      idSource: idSource,
    );
  }

  /// The plan in the v1 terms Deliver prints with (read back from v2 the same way).
  SheetPlan? get sheetPlan => offlinePlan == null ? null : SheetPlan.ofSettings({'sheet_plan': offlinePlan!.toJson()});

  /// Moves the plan to another place, every answer kept (a question belongs to the exam, not to the course yet).
  void setPlace(NewExamPlace p) {
    final o = exam;
    place = p;
    extraCourseIds = {};   // the candidates belong to the place's space
    exam = QuickExam(kind: o.kind, courseId: p.courseId, orgId: p.orgId, title: o.title, startsAt: o.startsAt, endsAt: o.endsAt)
      ..mode = o.mode
      ..source = o.source
      ..fileName = o.fileName
      ..fileBytes = o.fileBytes
      ..filePath = o.filePath
      ..filePoints = o.filePoints
      ..durationMinutes = o.durationMinutes
      ..maxAttempts = o.maxAttempts
      ..description = o.description
      ..poolSize = o.poolSize
      ..shuffle = o.shuffle
      ..shuffleChoices = o.shuffleChoices
      ..showExplanations = o.showExplanations
      ..highStakes = o.highStakes
      ..resultsPolicy = o.resultsPolicy
      ..resultsView = o.resultsView
      ..passingPercent = o.passingPercent
      ..passcode = o.passcode;
    exam.questions.addAll(o.questions);
    attributes = const [];   // another place has other students
    normalize();
  }

  /// "How": online, or on paper (the layout comes after the questions).
  void setOffline(bool offline) {
    if (!offline) return setAnswer(AnswerFormat.online);
    publish = PublishKind.paper;
    answer = layout?.answerFormat ?? AnswerFormat.onPaper;
    type = layout?.usesBubble == true ? CreateType.bubble : CreateType.normal;
    normalize();
  }

  /// The answer-sheet layout; answer format and kind follow it.
  void setLayout(PaperLayout l) {
    layout = l;
    publish = PublishKind.paper;
    answer = l.answerFormat;
    type = l.usesBubble ? CreateType.bubble : CreateType.normal;
    normalize();
  }

  /// An answer format as D-661 knew it (old prefs, tests): online stays online; a bubble sheet is layout 3; on the paper
  /// or an answer table is layout 1 (the table keeps its booklet).
  void setAnswer(AnswerFormat v) {
    answer = v;
    type = v == AnswerFormat.bubble ? CreateType.bubble : CreateType.normal;
    publish = v == AnswerFormat.online ? PublishKind.electronic : PublishKind.paper;
    layout = switch (v) {
      AnswerFormat.online => layout,   // kept for the way back to paper; no plan is written while online
      AnswerFormat.bubble => PaperLayout.bubbleObjective,
      _ => layout?.usesBubble == false ? layout : PaperLayout.allInPaper,
    };
    normalize();
  }

  /// One copy per student (named) or generic copies; the print plan follows.
  void setCopies(SheetCopies v) {
    copies = v;
    normalize();
  }

  /// The students answer in a separate booklet / table (`settings.answer_booklet`; only an exam made as a D-661 table).
  bool get answerBooklet => answer == AnswerFormat.table;

  /// Keeps the choices consistent after any change, and the exam's own mode in step with them.
  void normalize() {
    if (isPaper && exam.isEntry) exam.setEntry(false);   // an entry exam is taken online (PROCTOR_PLAN §3.1)
    if (isPaper || !hasCourse) extraCourseIds = {};   // only an online course exam is shared (an entry one too, D-2461)
    if (exam.isEntry) finalExam = false;
    audience.fit(courseIds);
    exam.mode = isBubble || isPaper ? QuickMode.offline : (isElectronic ? QuickMode.online : exam.mode);
    if (isPaper) paperPlan = effectiveCopies == SheetCopies.personal && !exam.isFile ? PaperPlan.personal : PaperPlan.versions;
    if (paperPlan == PaperPlan.personal && !personalAllowed) paperPlan = PaperPlan.versions;
    if (!versionsAllowed) versions = 1;
  }

  /// The sheet is the teacher's own: NextBrain neither prints it nor puts a QR on it.
  bool get ownSheet => isBubble && (template?.kind ?? 'bubble') != 'bubble';

  /// An uploaded file prints as it is, and an own sheet carries no version mark: one version in both cases.
  bool get versionsAllowed => !exam.isFile && !ownSheet;

  /// Multiple choice or true / false answered on the NB2 sheet gets a row of choice boxes in the exam's own question and
  /// option order, so a version that shuffles either would credit the marks to the wrong question or option: neither is
  /// offered nor sent then (contract §4, 409 `versions_shuffle_options`).
  bool get shuffleAllowed {
    final l = layout;
    if (!wantsAnswerSheet || l == null) return true;
    return !exam.questions.any((q) => bubbleCanHold(q.type) && !l.bubbleTypes.contains(q.type));
  }

  bool get shuffleOptionsAllowed => shuffleAllowed;

  /// A bubble sheet numbers its rows in the exam's order too.
  bool get shuffleQuestionsAllowed => !isBubble && shuffleAllowed;

  /// A copy named for each student: something NextBrain prints must carry the name (the question paper, or the bubble
  /// sheet beside an uploaded file). The students come from the course, or from a list without one. An own bubble form
  /// (D-716) is not printed by NextBrain, but the question paper and the answer paper beside it are, so they carry the
  /// name; the form itself is handed out blank and matched by the ID the student shades on it.
  bool get personalAllowed => !exam.isFile || printsBubbleSheets;

  int get effectiveVersions => isPaper && paperPlan == PaperPlan.versions && versionsAllowed ? versions : 1;

  int get questionCount => exam.isFile ? 0 : exam.questions.length + importedQuestions;
  double get totalPoints => exam.totalPoints + importedPoints;

  /// Something the teacher would lose by leaving.
  bool get hasContent => exam.questions.isNotEmpty || exam.hasFile || importedQuestions > 0;

  /// What the wizard writes into `settings`: the answer format always; on paper the booklet, the print plan and the
  /// sheet plan v2 (contract §1; `PUT /exams/{id}/offline-plan` checks it again on Finish).
  Map<String, dynamic> get settingsJson => {
        if (sharedOn && hasCourse) 'purpose': purposeWire(purpose),
        if (sharedOn && hasCourse) 'audience': exam.isEntry ? const {'kind': 'all'} : audience.toJson(),
        if (sharedOn && hasCourse) 'invite_send_code': inviteSendCode && audience.kind == AudienceKind.students,
        if (answer != null) 'answer_format': answerFormatKey(answer!),
        if (isPaper) 'answer_booklet': answerBooklet,
        if (isPaper) 'paper_plan': paperPlanJson,
        if (offlinePlan != null) 'sheet_plan': offlinePlan!.toJson(),
        if (isElectronic && (infoFields.isNotEmpty || infoFieldsEdited)) 'info_fields': examInfoFieldsJson(infoFields),
      };

  /// What is left to print, and how the Deliver step reads it (`settings.paper_plan`).
  Map<String, dynamic> get paperPlanJson => {
        'mode': paperPlan == PaperPlan.personal ? 'personal' : 'versions',
        'versions': effectiveVersions,
      };

  /// `PUT /exams/{id}/setup`, with no version marks: a mark needs two versions to exist, so the marks follow them.
  Map<String, dynamic>? get setupBody {
    if (isElectronic) return {'delivery': 'online'};
    if (!isPaper) return null;
    final t0 = template;
    return {
      'delivery': 'paper',
      'paper_format': isBubble ? 'both' : 'paper',
      if (isBubble && t0 != null) ...{'omr_template_id': t0.id, 'omr_template_version': t0.version},
      'form_markers': const <String>[],
    };
  }
}

// ── one list of questions from many sources (D-717) ─────────────────────────────────────────────────────────────

/// Where a question in the list came from. Every source appends to the same list.
enum QuestionOrigin { manual, generated, forms, excel, editor }

String questionOriginLabel(QuestionOrigin o) => switch (o) {
      QuestionOrigin.manual => t('مكتوب هنا', 'Written here'),
      QuestionOrigin.generated => t('تلقائي', 'Generated'),
      QuestionOrigin.forms => 'Google Forms',
      QuestionOrigin.excel => t('ملف Excel', 'Excel file'),
      QuestionOrigin.editor => t('المحرر الكامل', 'Full editor'),
    };

/// A question on the server's draft that the wizard did not write: an import, or one added in the full editor.
class HeldQuestion {
  const HeldQuestion({required this.placementId, required this.sectionId, required this.type, required this.prompt, required this.points, this.origin = QuestionOrigin.editor});
  final int placementId, sectionId;
  final String type, prompt;
  final double points;
  final QuestionOrigin origin;

  /// A bubble sheet can carry it.
  bool get objective => ObjectiveQuestion.types.contains(type);

  HeldQuestion withOrigin(QuestionOrigin o) => HeldQuestion(placementId: placementId, sectionId: sectionId, type: type, prompt: prompt, points: points, origin: o);
}

/// One row of the questions list: written here ([local]) or held on the server ([held]).
class QuestionEntry {
  const QuestionEntry.local(QuickQuestion this.local) : held = null;
  const QuestionEntry.held(HeldQuestion this.held) : local = null;
  final QuickQuestion? local;
  final HeldQuestion? held;

  /// What the order remembers: the question object, or the placement id.
  Object get key => local ?? held!.placementId;
}

// ── what each printed copy holds (D-716) ────────────────────────────────────────────────────────────────────────

enum CopyPartKind { questionPaper, answerSheet, booklet, bubbleSheet, ownBubbleForm, uploadedFile }

/// One part of a printed copy: what it is, whether it carries the student's name and details, and whether NextBrain
/// prints it.
typedef CopyPart = ({CopyPartKind kind, bool named, bool printedByUs});

/// The parts of one copy, in the order they are handed out. A named copy puts the student's name and the chosen details
/// on every part NextBrain prints; the teacher's own bubble form is never printed here, so it is handed out blank and
/// read by the ID the student shades on it.
List<CopyPart> copyPartsOf(ExamCreatePlan p, SheetCopies v) {
  final named = v == SheetCopies.personal;
  final l = p.layout;
  final booklet = !p.exam.isFile && l != null && l != PaperLayout.questionsOnly && p.writtenSheet == WrittenSheet.booklet;
  return [
    if (p.exam.isFile) (kind: CopyPartKind.uploadedFile, named: false, printedByUs: true) else (kind: CopyPartKind.questionPaper, named: named, printedByUs: true),
    if (p.wantsAnswerSheet) (kind: CopyPartKind.answerSheet, named: named, printedByUs: true),
    if (booklet) (kind: CopyPartKind.booklet, named: named, printedByUs: true),
    if (p.isBubble && p.ownSheet)
      (kind: CopyPartKind.ownBubbleForm, named: false, printedByUs: false)
    else if (p.isBubble && p.bubbleSource == BubbleSource.print)
      (kind: CopyPartKind.bubbleSheet, named: named, printedByUs: true),
  ];
}

String copyPartLabel(CopyPartKind k) => switch (k) {
      CopyPartKind.questionPaper => t('ورقة الأسئلة', 'The question paper'),
      CopyPartKind.answerSheet => t('ورقة الإجابة الكتابية', 'The written answer sheet'),
      CopyPartKind.booklet => t('كراسة الإجابة', 'The answer booklet'),
      CopyPartKind.bubbleSheet => t('ورقة التظليل', 'The bubble sheet'),
      CopyPartKind.ownBubbleForm => t('ورقة التظليل الخاصة بك', 'Your own bubble form'),
      CopyPartKind.uploadedFile => t('ملف الامتحان المرفوع', 'The uploaded exam file'),
    };

/// What the part says about the student.
String copyPartNote(CopyPart part) {
  if (part.kind == CopyPartKind.ownBubbleForm) {
    return t('لا تطبعها NextBrain: وزّع أوراقك كما هي، ويظلل الطالب رقمه عليها فتُطابق به',
        'Not printed by NextBrain: hand out your sheets as they are; the student shades their ID on it, and that is how it is matched');
  }
  if (part.kind == CopyPartKind.uploadedFile) return t('يُطبع كما هو، بلا اسم', 'Printed as it is, without a name');
  return part.named
      ? t('يُطبع عليها اسم الطالب وبياناته التي تختارها', "Printed with the student's name and the details you choose")
      : t('سطر يكتب فيه الطالب اسمه ورقمه', 'A line where the student writes their name and number');
}

// ── the steps ───────────────────────────────────────────────────────────────────────────────────────────────────

/// The student list step: per-student copies of an exam with no course (a course's roster is automatic).
bool needsIdentifierStep(ExamCreatePlan p, {required bool identifiersOn}) => p.isPaper && p.needsPeopleFile;

/// The Attributes step: what each copy carries (contract §4: a named copy its values, a generic copy a labelled write-in
/// line for each). A generic copy of an exam with no course has nothing to choose from but the name, so it has no step.
bool needsAttributesStep(ExamCreatePlan p, {required bool identifiersOn}) => p.isPaper && identifiersOn && (p.personalSheets || p.hasCourse);

/// Generic copies of a course are matched on what the students write in the ID boxes: the Attributes step says which
/// (the exam identifier or the platform number).
bool asksIdSource(ExamCreatePlan p) => p.isPaper && p.hasCourse && !p.personalSheets && p.layout != PaperLayout.questionsOnly;

/// The Paper design step: a paper NextBrain draws (an uploaded file prints as it is).
bool needsDesignStep(ExamCreatePlan p) => p.isPaper && !p.exam.isFile;

/// The Answer sheet step: a paper exam, while `exam.answer_sheet` is on (off, the best fit is taken without asking).
bool needsLayoutStep(ExamCreatePlan p) => p.isPaper && p.answerSheetOn;

/// The «الظهور» step (D-2463): a course exam while `exam.shared_courses` is on ([sharedOn]; off, the wizard is exactly
/// the one before).
bool needsVisibilityStep(ExamCreatePlan p, {required bool sharedOn}) => sharedOn && p.hasCourse;

List<CreateStep> createSteps(ExamCreatePlan p, {required bool whereNeeded, required bool omrOn, required bool identifiersOn, bool sharedOn = false}) => [
      if (whereNeeded) CreateStep.where,
      if (needsVisibilityStep(p, sharedOn: sharedOn)) CreateStep.visibility,
      CreateStep.answer,
      CreateStep.questions,
      if (!p.isPaper) CreateStep.publish,
      if (p.isPaper) ...[
        if (needsLayoutStep(p)) CreateStep.layout,
        if (omrOn && p.isBubble) CreateStep.template,
        CreateStep.sheets,
        if (needsIdentifierStep(p, identifiersOn: identifiersOn)) CreateStep.identify,
        if (needsAttributesStep(p, identifiersOn: identifiersOn)) CreateStep.attributes,
        if (needsDesignStep(p)) CreateStep.design,
        CreateStep.review,
      ],
    ];

String createStepLabel(CreateStep s) => switch (s) {
      CreateStep.where => t('المكان', 'Where'),
      CreateStep.visibility => t('الظهور', 'Visibility'),
      CreateStep.answer => t('طريقة الاختبار', 'How'),
      CreateStep.questions => t('الأسئلة', 'Questions'),
      CreateStep.layout => t('ورقة الإجابة', 'Answer sheet'),
      CreateStep.template => t('نموذج التظليل', 'Bubble form'),
      CreateStep.publish => t('الإعدادات', 'Settings'),
      CreateStep.sheets => t('النسخ', 'Copies'),
      CreateStep.identify => t('الطلاب', 'Students'),
      CreateStep.attributes => t('بيانات الطالب', 'Attributes'),
      CreateStep.design => t('تصميم الورقة', 'Paper design'),
      CreateStep.review => t('المراجعة', 'Review'),
    };

/// The two ways an exam is taken, the first step after Where.
const kCreateModes = <AnswerFormat>[AnswerFormat.online, AnswerFormat.onPaper];

/// Kept for the callers of D-661: every format the teacher can pick (the bubble sheet only while OMR is on).
List<AnswerFormat> answerFormatsFor({required bool omrOn}) => [
      AnswerFormat.online,
      if (omrOn) AnswerFormat.bubble,
      AnswerFormat.onPaper,
      AnswerFormat.table,
    ];

/// The mode an answer format belongs to: online, or on paper.
AnswerFormat createModeOf(AnswerFormat f) => f == AnswerFormat.online ? AnswerFormat.online : AnswerFormat.onPaper;

String answerFormatLabel(AnswerFormat f) => switch (f) {
      AnswerFormat.online => t('على المنصة', 'In the app'),
      AnswerFormat.onPaper => t('على ورقة الأسئلة نفسها', 'On the question paper'),
      AnswerFormat.table => t('كرّاسة أو جدول إجابة', 'Booklet or answer table'),
      AnswerFormat.bubble => t('ورقة تظليل', 'Bubble sheet'),
    };

/// One line under each choice: what it means for the students and for the marking.
String answerFormatHint(AnswerFormat f) => switch (f) {
      AnswerFormat.online => t('يؤدّيه الطالب من هاتفه أو حاسوبه، ويُصحّح الاختيار من متعدد فور التسليم. يدعم المراقبة والأداء دون اتصال.',
          'Students take it on their phone or computer; multiple choice is marked on submit. Supports proctoring and offline sitting.'),
      AnswerFormat.onPaper => t('ورقة واحدة يكتب الطالب إجاباته فيها، وتصحّحها بالكاميرا أو تُدخل الدرجات.',
          'One paper the student writes on; you mark it with the camera or type the marks.'),
      AnswerFormat.table => t('ورقة أسئلة وكرّاسة منفصلة، تتّسع للأسئلة المقالية أيضًا.', 'A question paper and a separate booklet, with room for essays too.'),
      AnswerFormat.bubble => t('تطبع الأسئلة وورقة التظليل، ثم تصوّر الأوراق أو تمسحها فتُصحّح على مفتاح الإجابة.',
          'You print the questions and the bubble sheet, then photograph or scan the papers; they are marked on the key.'),
    };

/// One line for the summary rail / the chips; null = nothing chosen yet.
String? createStepValue(CreateStep s, ExamCreatePlan p) => switch (s) {
      CreateStep.where => p.extraCourseIds.isEmpty ? p.place?.name : sharedCoursesCount(p.courseIds.length),
      CreateStep.visibility => p.visibility == ExamVisibility.some ? sharedCoursesCount(p.shownCourseIds.length) : visibilityLabel(p.visibility),
      CreateStep.answer => p.answer == null ? null : answerFormatLabel(p.answer!),
      CreateStep.questions => _questionsValue(p),
      CreateStep.layout => p.layout == null ? null : paperLayoutShort(p.layout!),
      CreateStep.template => p.template?.title,
      CreateStep.publish => _publishValue(p),
      CreateStep.sheets => p.asksCopies ? _copiesValue(p) : null,
      CreateStep.identify => p.peopleCount > 0 ? studentsCountText(p.peopleCount) : null,
      CreateStep.attributes => p.attributes.isEmpty ? null : p.attributes.map((a) => a.label).join(t('، ', ', ')),
      CreateStep.design => p.designed ? t('تصميم محفوظ', 'Design saved') : null,
      CreateStep.review => null,
    };

String _copiesValue(ExamCreatePlan p) => p.effectiveCopies == SheetCopies.personal
    ? sheetCopiesLabel(SheetCopies.personal)
    : '${sheetCopiesLabel(SheetCopies.generic)} · ${versionsCountText(p.effectiveVersions)}';

String? _questionsValue(ExamCreatePlan p) {
  if (p.exam.isFile) return p.exam.hasFile ? '${t('ملف', 'File')} · ${marksCountText(p.exam.filePoints)}' : null;
  if (p.questionCount == 0) return null;
  return '${questionsCountText(p.questionCount)} · ${marksCountText(p.totalPoints)}';
}

String? _publishValue(ExamCreatePlan p) {
  if (p.publish == null) return null;
  if (p.isElectronic) {
    final from = p.exam.startsAt;
    // a supervised exam asks students for a rules page and a camera: say so before it is sent
    final hall = p.proctorPreset;
    return '${from == null ? t('يُفتح فور النشر', 'Opens when you publish') : AppTime.dateTime(from)} · ${omrMinutesText(p.exam.durationMinutes)}'
        '${hall == null || hall == 'off' ? '' : ' · ${t('مراقبة', 'Supervision')}: ${proctorPresetName(hall)}'}';
  }
  if (p.paperPlan == PaperPlan.personal) return t('ورقي · ورقة لكل طالب', 'Paper · one for each student');
  return '${t('ورقي', 'Paper')} · ${versionsCountText(p.effectiveVersions)}';
}

String questionsWord() => t('الأسئلة', 'Questions');
String totalWord() => t('الدرجة الكلية', 'Total marks');

/// The live estimate: (label, value), only what can honestly be counted.
List<(String, String)> createEstimate(ExamCreatePlan p) => [
      if (p.questionCount > 0) (questionsWord(), '${p.questionCount}'),
      if (p.totalPoints > 0) (totalWord(), fmtPoints(p.totalPoints)),
      if (p.isPaper && p.paperPlan == PaperPlan.versions && (p.questionCount > 0 || p.effectiveVersions > 1)) (t('النماذج', 'Versions'), '${p.effectiveVersions}'),
      if (p.isElectronic) (t('المدة', 'Duration'), omrMinutesText(p.exam.durationMinutes)),
    ];

// ── what stands in the way ──────────────────────────────────────────────────────────────────────────────────────

/// A bubble exam's questions against its sheet.
class BubbleCheck {
  const BubbleCheck({this.notHeld = const [], this.importedNotHeld = 0, this.over = 0, this.choicesOver = 0, this.choicesOverNumbers = const [], this.capacity});

  /// Questions neither the bubble sheet nor the paper can hold. Empty in the paper flow (D-697): what the sheet does not
  /// hold is answered in the question paper.
  final List<QuickQuestion> notHeld;

  /// The same, among those imported to the server.
  final int importedNotHeld;

  /// Questions past the sheet's last row.
  final int over;

  /// Questions with more choices than the sheet's bubbles. A warning, not a block (D-722): printing offers the ways out
  /// (remove wrong choices, leave them off the sheet, answer them on the written sheet, another sheet).
  final int choicesOver;

  /// Their numbers in the exam (1-based), for the warning.
  final List<int> choicesOverNumbers;

  /// The sheet's rows, when known.
  final int? capacity;

  bool get blocks => notHeld.isNotEmpty || importedNotHeld > 0 || over > 0;

  /// Something to say on the bubble sheet step (a block, or the choices warning).
  bool get speaks => blocks || choicesOver > 0;
}

BubbleCheck bubbleCheckOf(ExamCreatePlan p) {
  if (!p.isBubble) return const BubbleCheck();
  final tpl = p.template;
  final cap = tpl != null && tpl.questions > 0 ? tpl.questions : null;
  final bubbles = tpl?.options;
  final types = (p.layout ?? PaperLayout.bubbleObjective).bubbleTypes;
  final wide = <int>[
    if (bubbles != null)
      for (var i = 0; i < p.exam.questions.length; i++)
        if (types.contains(p.exam.questions[i].type) && p.exam.questions[i].options.where((o) => o.text.trim().isNotEmpty).length > bubbles) i + 1,
  ];
  return BubbleCheck(
    over: cap != null && p.bubbleQuestionCount > cap ? p.bubbleQuestionCount - cap : 0,
    choicesOver: wide.length,
    choicesOverNumbers: wide,
    capacity: cap,
  );
}

/// The smallest sheet with room for [questions], else the largest; null when there is none. Printed sheets first.
OmrTemplateItem? recommendedTemplate(List<OmrTemplateItem> all, int questions) {
  final printed = [for (final x in all) if (x.kind == 'bubble') x];
  final list = printed.isEmpty ? all : printed;
  if (list.isEmpty) return null;
  final fit = [for (final x in list) if (x.questions >= questions) x]..sort((a, b) => a.questions.compareTo(b.questions));
  if (fit.isNotEmpty) return fit.first;
  return (List.of(list)..sort((a, b) => b.questions.compareTo(a.questions))).first;
}

/// The sheet a plan should hold while the teacher has not picked one by hand: today's while it has room, else the
/// recommendation for the questions written so far.
OmrTemplateItem? refitTemplate(ExamCreatePlan p, List<OmrTemplateItem> all) {
  final now = p.template;
  final n = p.bubbleQuestionCount;
  return now != null && (now.questions <= 0 || now.questions >= n) ? now : recommendedTemplate(all, n);
}

/// A sheet with room for every question when the plan's own is too small; null when there is none.
OmrTemplateItem? largerTemplate(ExamCreatePlan p, List<OmrTemplateItem> all) {
  final x = recommendedTemplate(all, p.bubbleQuestionCount);
  return bubbleCheckOf(p).over > 0 && x != null && x.questions >= p.bubbleQuestionCount ? x : null;
}

/// The remembered way as it can be offered now: without the bubble sheets it is a paper exam.
AnswerFormat? rememberedAnswer(AnswerFormat? last, {required bool omrOn}) => last == AnswerFormat.bubble && !omrOn ? AnswerFormat.onPaper : last;

/// The teacher's own sheet types waiting for the platform's approval (`omr.require_approval`).
List<OmrTemplateItem> pendingTemplates(List<OmrTemplateItem> all) => [for (final x in all) if (x.status == 'pending_approval') x];

/// The questions step: exam-level codes for [quickCodeText], and per question its index → codes.
(List<String>, Map<int, List<String>>) questionStepErrors(ExamCreatePlan p) {
  const here = {'title_required', 'no_questions', 'file_required', 'points_positive'};
  final (all, perQ) = p.exam.validate();
  return ([for (final e in all) if (here.contains(e) && !(e == 'no_questions' && p.importedQuestions > 0)) e], perQ);
}

/// The electronic exam's settings: codes for [quickCodeText].
List<String> publishStepErrors(ExamCreatePlan p) {
  if (!p.isElectronic) return const [];
  const here = {'bad_duration', 'bad_attempts', 'bad_pool', 'bad_window'};
  return [for (final e in p.exam.validate().$1) if (here.contains(e)) e];
}

/// Versions that would all come out the same: nothing to shuffle was switched on, or nothing can be shuffled.
bool versionsWouldMatch(ExamCreatePlan p) {
  if (p.effectiveVersions < 2) return false;
  final canQuestions = p.shuffleQuestionsAllowed && p.shuffleQuestions && p.questionCount > 1;
  final canOptions = p.shuffleOptions && p.shuffleOptionsAllowed && p.exam.questions.any((q) => q.type == 'mcq_single');
  return !canQuestions && !canOptions && p.importedQuestions == 0;
}

/// [identifierValid]: kept for the callers; nothing in the paper flow waits on it any more.
bool createStepReady(CreateStep s, ExamCreatePlan p, {bool identifierValid = false, bool omrOn = true}) {
  switch (s) {
    case CreateStep.where:
      return p.place != null;
    case CreateStep.visibility:
      return p.visibility != ExamVisibility.some || p.shownCourseIds.isNotEmpty;
    case CreateStep.answer:
      return p.answer != null;
    case CreateStep.questions:
      final (errors, perQ) = questionStepErrors(p);
      // a bubble exam made the D-661 way (its sheet chosen first) is still checked against it
      return errors.isEmpty && perQ.isEmpty && (p.layout != null || !bubbleCheckOf(p).blocks);
    case CreateStep.layout:
      final l = p.layout;
      return l != null && paperLayoutAvailable(l, p.mix, omrOn: omrOn);
    case CreateStep.template:
      // the sheet comes after the questions: it must hold them
      return p.template != null && !bubbleCheckOf(p).blocks;
    case CreateStep.publish:
      return p.publish != null && publishStepErrors(p).isEmpty && (p.exam.isEntry || p.audience.ready);
    case CreateStep.sheets:
      return true;
    case CreateStep.identify:
      return p.peopleCount > 0;
    case CreateStep.attributes:
      return true;
    case CreateStep.design:
    case CreateStep.review:
      return true;
  }
}
