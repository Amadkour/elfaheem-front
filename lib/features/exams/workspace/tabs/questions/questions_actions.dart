// What the Questions tab does (exams redesign P3, T03): the calls of the full editor (`ExamEditorScreen`), one function
// each, so a question can be added, edited, moved or taken out without leaving the workspace. Every function ends with
// `ws.refresh()` after a change. The editors themselves are the existing ones: `showQuestionEditor`,
// `QuestionPickerSheet`, `openExamGenerator`, `ExcelImportSheet`, `GoogleFormsImportSheet`.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asDouble, asInt;
import 'package:flutter_education_app/features/exams/exam_authoring.dart';
import 'package:flutter_education_app/features/exams/exam_authoring_screen.dart' show ExamEditorScreen, ExcelImportSheet, QuestionPickerSheet, showQuestionEditor;
import 'package:flutter_education_app/features/exams/exam_forms_import.dart' show GoogleFormsImportSheet;
import 'package:flutter_education_app/features/exams/exam_gen_api.dart' show kExamAutoCreateKey;
import 'package:flutter_education_app/features/exams/exam_generate_sheet.dart' show openExamGenerator;
import 'package:flutter_education_app/features/exams/workspace/tabs/questions/questions_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';

/// Writing questions by the model (off: the button is not drawn).
bool wsCanGenerate(ExamWsContext ws) => ws.facts.exam.courseId != null && !AppConfig.disableList.contains(kExamAutoCreateKey);

bool wsFormsImportOn() => !AppConfig.disableList.contains('exam.google_forms_import');

class WsQuestionActions {
  WsQuestionActions(this.ws, {ExamAuthoringApi? api}) : api = api ?? ExamAuthoringApi();
  final ExamWsContext ws;
  final ExamAuthoringApi api;

  int get _id => ws.examId;
  int? get _org => ws.facts.exam.orgId;
  int? get _course => ws.facts.exam.courseId;

  ExamView? get _view => wsExamView(ws.facts.exam.raw);

  /// The section new questions go into: the last one, made when the exam has none. Null after an error (said).
  Future<SectionDraft?> _section() async {
    final v = _view;
    if (v != null && v.sections.isNotEmpty) return v.sections.last.section;
    final r = await api.addSection(_id, (SectionDraft()..title = xwFill('xw_q_section_n', {'n': '1'})).toBody());
    if (!r.ok) {
      showAppNotice(authoringError(r), error: true);
      return null;
    }
    return SectionDraft.fromJson(r.map);
  }

  /// «سؤال جديد»: the question editor, then the question is placed at the end.
  Future<void> addNew(BuildContext context) async {
    final saved = await showQuestionEditor(context, orgId: _org, courseId: _course, api: api);
    if (saved == null) return;
    final s = await _section();
    if (s == null) return;
    final r = await api.place(_id, s.id!, questionId: asInt(saved['id']));
    if (!r.ok) showAppNotice(authoringError(r), error: true);
    await ws.refresh();
  }

  /// «من بنك الأسئلة».
  Future<void> fromBank(BuildContext context) async {
    final s = await _section();
    if (s == null || !context.mounted) return;
    await showAppSheet<void>(
        context,
        (_) => QuestionPickerSheet(
              orgId: _org,
              courseId: _course,
              api: api,
              placedIds: _view?.placedIds ?? const {},
              sectionTitle: (_view?.sections.length ?? 0) > 1 ? s.title : '',
              onPlace: (qid, pts, req) async {
                final r = await api.place(_id, s.id!, questionId: qid, points: pts, required: req);
                return r.ok ? null : authoringError(r);
              },
            ));
    await ws.refresh();
  }

  /// «اقترح بالذكاء الاصطناعي»: the generator, then each accepted question is created and placed.
  Future<void> generate(BuildContext context) async {
    final course = _course;
    if (course == null) return;
    final had = [for (final s in _view?.sections ?? const <SectionView>[]) for (final q in s.questions) q.prompt];
    final got = await openExamGenerator(context, courseId: course, orgId: _org, avoidPrompts: had);
    if (got == null || got.items.isEmpty) return;
    final s = await _section();
    if (s == null) return;
    var added = 0;
    for (final q in got.questions) {
      final d = q.toDraft();
      final made = await api.createQuestion(d.toCreate(orgId: _org, courseId: course));
      final r = made.ok ? await api.place(_id, s.id!, questionId: asInt(made.map['id']), points: d.points) : made;
      if (!r.ok) {
        showAppNotice(authoringError(r), error: true);
        break;
      }
      added++;
    }
    if (added > 0) showAppNotice(xwCount(added, 'xw_q_added'));
    if (got.notice.isNotEmpty) showAppNotice(got.notice);
    await ws.refresh();
  }

  /// «استيراد»: from Excel or Google Forms (asked only when both are on).
  Future<void> import(BuildContext context) async {
    var forms = false;
    if (wsFormsImportOn()) {
      final pick = await showAppSheet<bool>(
          context,
          (ctx) => AppSheetContent(icon: Icons.file_upload_outlined, title: xw('xw_q_import_title'), children: [
                AppTile(
                    key: const ValueKey('xw.q.import.excel'),
                    icon: Icons.table_chart_outlined,
                    title: xw('xw_q_import_excel'),
                    subtitle: xw('xw_q_import_excel_line'),
                    onTap: () => Navigator.of(ctx).pop(false)),
                AppSpace.gapXs,
                AppTile(
                    key: const ValueKey('xw.q.import.forms'),
                    icon: Icons.quiz_outlined,
                    title: xw('xw_q_import_forms'),
                    subtitle: xw('xw_q_import_forms_line'),
                    onTap: () => Navigator.of(ctx).pop(true)),
              ]));
      if (pick == null || !context.mounted) return;
      forms = pick;
    }
    final s = await _section();
    if (s == null || !context.mounted) return;
    final view = _view;
    final sections = [
      for (final (i, x) in (view == null || view.sections.isEmpty ? [s] : [for (final sv in view.sections) sv.section]).indexed)
        (x.id!, x.title.trim().isEmpty ? xwFill('xw_q_section_n', {'n': '${i + 1}'}) : x.title.trim()),
    ];
    await showAppSheet<bool>(
        context,
        (_) => forms
            ? GoogleFormsImportSheet(api: api, examId: _id, orgId: _org, sections: sections)
            : ExcelImportSheet(api: api, examId: _id, sections: sections));
    await ws.refresh();
  }

  /// Edit on a draft: the bank's current version is changed and this exam takes the new one, keeping the question's own
  /// place, marks and «required» here (the same steps as the full editor, without its extra question).
  Future<void> edit(BuildContext context, SectionDraft s, PlacedQuestion q) async {
    final cur = await api.question(q.questionId);
    if (!context.mounted) return;
    if (!cur.ok) {
      showAppNotice(authoringError(cur), error: true);
      return;
    }
    final saved = await showQuestionEditor(context, draft: QuestionDraft.fromJson(cur.map), orgId: _org, courseId: _course, api: api);
    if (saved == null) return;
    final was = asDouble(cur.map['points']);
    final r1 = await api.unplace(_id, q.placementId);
    final r2 = r1.ok
        ? await api.place(_id, s.id!,
            questionId: q.questionId, version: asInt(saved['version']), points: q.points != was ? q.points : null, position: asInt(q.raw['position']), required: q.required)
        : r1;
    if (!r2.ok) showAppNotice(authoringError(r2), error: true);
    await ws.refresh();
  }

  Future<void> remove(BuildContext context, PlacedQuestion q) async {
    if (!await appConfirm(context, danger: true, confirmLabel: xw('xw_q_remove'), message: xw('xw_q_remove_ask'))) return;
    final r = await api.unplace(_id, q.placementId);
    if (!r.ok) showAppNotice(authoringError(r), error: true);
    await ws.refresh();
  }

  /// One place up (-1) or down (+1) inside its section.
  Future<void> move(SectionView s, PlacedQuestion q, int delta) async {
    final ids = [for (final x in s.questions) x.placementId];
    final next = moveInOrder(ids, q.placementId, delta);
    if (next.join(',') == ids.join(',')) return;
    final r = await api.reorderQuestions(_id, s.section.id!, next);
    if (!r.ok) showAppNotice(authoringError(r), error: true);
    await ws.refresh();
  }

  /// The full editor (sections, order by dragging, time boxes, appeals, accommodations, every advanced setting).
  Future<void> fullEditor(BuildContext context) async {
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => ExamEditorScreen(examId: _id, courseId: _course, orgId: _org)));
    await ws.refresh();
  }
}
