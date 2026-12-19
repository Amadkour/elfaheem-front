// The Questions tab (exams redesign P3, T03). On a draft: the add bar, a card per question with its model answer, and
// «قبل الإرسال» beside them. Once the exam is sent the questions are read-only (students may already hold them): the
// cards stay, and «عدّل» opens the full editor, which says what may still change.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show ExamView, PlacedQuestion, SectionView;
import 'package:flutter_education_app/features/exams/workspace/frame/ws_layout.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/questions/questions_actions.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/questions/questions_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/questions/questions_parts.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';

class WsQuestionsTab extends WsTabBody {
  const WsQuestionsTab();

  @override
  WsTab get tab => WsTab.questions;

  @override
  int? badge(ExamWsContext ws) => ws.facts.exam.questionCount == 0 ? null : ws.facts.exam.questionCount;

  @override
  Widget build(BuildContext context, ExamWsContext ws) {
    final view = wsExamView(ws.facts.exam.raw);
    if (view == null) return const AppListSkeleton(items: 4, withAvatar: false);
    final acts = WsQuestionActions(ws);
    final draft = ws.facts.draft && ws.facts.exam.canManage;
    final file = ws.facts.exam.raw['settings'] is Map && (ws.facts.exam.raw['settings'] as Map)['paper_file'] is Map;
    return WsTwoPane(
      main: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (draft)
          WsAddBar(
            onNew: () => acts.addNew(context),
            onBank: () => acts.fromBank(context),
            onGenerate: wsCanGenerate(ws) ? () => acts.generate(context) : null,
            onImport: () => acts.import(context),
          )
        else if (ws.facts.exam.canManage && !ws.facts.archived)
          WsNote(
            icon: Icons.lock_outline_rounded,
            tone: context.colors.kit.accent(AppAccent.sky),
            text: xw('xw_q_locked'),
            action: xw('xw_q_edit_short'),
            onAction: () => acts.fullEditor(context),
          ),
        AppSpace.gapMd,
        if (view.questionCount == 0)
          AppEmpty(icon: Icons.quiz_outlined, title: xw(file ? 'xw_q_file_title' : 'xw_q_empty_title'), message: xw(file ? 'xw_q_file_line' : 'xw_q_empty_line'))
        else
          ..._cards(context, view, draft ? acts : null),
      ]),
      side: draft
          ? WsSendChecklist(
              checks: wsChecklist(view, facts: ws.facts, students: ws.board?.rows.length),
              onSettings: () => ws.openSheet(WsSheet.settings),
              onFullEditor: () => acts.fullEditor(context),
              onDesign: ws.paperMode ? () => ws.openSheet(WsSheet.print) : null,
            )
          : null,
    );
  }

  List<Widget> _cards(BuildContext context, ExamView view, WsQuestionActions? acts) {
    var n = 0;
    final many = view.sections.length > 1;
    return [
      for (final (si, s) in view.sections.indexed) ...[
        if (many) ...[
          if (si > 0) AppSpace.gapXs,
          AppSectionTitle(s.section.title.trim().isEmpty ? xwFill('xw_q_section_n', {'n': '${si + 1}'}) : s.section.title.trim(),
              subtitle: xwCount(s.questions.length, 'xw_n_questions')),
        ],
        for (final (i, q) in s.questions.indexed) ...[
          if (n > 0) AppSpace.gapMd,
          _card(context, s, q, ++n, i, acts),
        ],
      ],
    ];
  }

  Widget _card(BuildContext context, SectionView s, PlacedQuestion q, int n, int i, WsQuestionActions? acts) => WsQuestionCard(
        key: ValueKey('xw.q.card.${q.placementId}'),
        number: n,
        question: q,
        first: i == 0,
        last: i == s.questions.length - 1,
        onEdit: acts == null ? null : () => acts.edit(context, s.section, q),
        onMenu: acts == null
            ? null
            : (m) => switch (m) {
                  WsQuestionMenu.edit => acts.edit(context, s.section, q),
                  WsQuestionMenu.up => acts.move(s, q, -1),
                  WsQuestionMenu.down => acts.move(s, q, 1),
                  WsQuestionMenu.remove => acts.remove(context, q),
                },
      );
}
