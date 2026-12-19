// Exams redesign P0: the workspace kit (ws_kit.dart) lays out at 320 × 640 and 1400 × 900, Arabic and English,
// text × 1.3 — the pill for every stage, the stepper online and paper, every now-card variant with a refused action,
// the header with its ⋯ and the phone app-bar row, KPIs (3 and 4), and the answer pair in every tone with long text.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/xw_strings.dart';
import 'layout_harness.dart';

final now = DateTime.utc(2026, 12, 18, 10);
String iso(Duration d) => now.add(d).toIso8601String().replaceAll('Z', '');

ExamWsFacts facts({bool paper = false, String status = 'published'}) => ExamWsFacts.fromJson({
      'id': 1,
      'title': 'اختبار الوحدة الثانية في الدوال الأسية واللوغاريتمية للصف الثالث الثانوي',
      'status': status,
      'question_count': 20,
      'starts_at': iso(const Duration(minutes: -23)),
      'ends_at': iso(const Duration(minutes: 22)),
      'grading': {'ended': false, 'state': 'waiting', 'submitted': 0, 'papers': 0},
      'settings': {if (paper) 'mode': 'offline'},
    }, printed: true);

const longAnswer = 'نمرّ بالنقطة (٠، ١)، والدالة متزايدة دائمًا، ومجالها كل الأعداد الحقيقية، ومداها الأعداد الموجبة، '
    'والمحور السيني خط تقارب أفقي لها عندما تقترب س من سالب ما لا نهاية، وهذا يكفي لرسم المنحنى بدقة كاملة.';

void main() {
  setUpAll(loadXwSidecars);
  tearDown(() => AppConfig.lang = 'ar');

  testWidgets('state pills for every stage', (tester) async {
    await expectNoLayoutErrors(
        tester, () => Wrap(spacing: 8, runSpacing: 8, children: [for (final s in ExamStage.values) ExamStatePill(stage: s)]));
  });

  testWidgets('stepper: online live, paper, all done', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => ListView(padding: const EdgeInsets.all(16), children: [
              ExamStepper(steps: examSteps(facts(), now: now)),
              ExamStepper(steps: examSteps(facts(paper: true), now: now), onTap: (_) {}),
              ExamStepper(steps: [
                for (var i = 0; i < 5; i++)
                  WsStep(index: i, label: examStepLabels(paper: true)[i], state: WsStepState.done, line: 'انتهى الخميس ١٨ ديسمبر ٢٠٢٦، ٨:٠٠ م'),
              ]),
            ]));
  });

  testWidgets('now card: tint with two actions and a refusal, petrol, live bar', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => ListView(padding: const EdgeInsets.all(16), children: [
              ExamNowCard(
                title: 'صُحّح الجميع. انشر النتائج ليرى كل طالب درجته، ويمكنك إرسال نموذج الإجابة بعدها أو معها',
                line: 'إرسال نموذج الإجابة إلى الجميع ينشر النتائج أيضًا.',
                icon: Icons.campaign_outlined,
                primaryLabel: wsActionLabel(WsAction.publishResults),
                primaryIcon: Icons.send_rounded,
                onPrimary: () {},
                secondaryLabel: wsActionLabel(WsAction.sendKey),
                secondaryIcon: Icons.key_rounded,
                onSecondary: () {},
                secondaryGuard: const Guard.no('exam_not_over', 'xw_why_not_over'),
                extra: const SizedBox(height: 24, child: Placeholder()),
              ),
              const SizedBox(height: 16),
              ExamNowCard(
                variant: ExamNowVariant.petrol,
                title: 'يفتح الخميس ٩:٠٠ ص',
                line: '٤٠ من ٦٢ طالبًا أنهوا فحص الجهاز',
                primaryLabel: wsActionLabel(WsAction.preview),
                onPrimary: () {},
                secondaryLabel: wsActionLabel(WsAction.copyLink),
                onSecondary: () {},
              ),
              const SizedBox(height: 16),
              const ExamNowCard(
                variant: ExamNowVariant.live,
                title: 'يُغلق بعد ٢٢:١٤',
                child: SizedBox(height: 60, child: Placeholder()),
              ),
            ]));
  });

  testWidgets('header: every state button, ⋯ with a refused item, back', (tester) async {
    final f = facts(status: 'closed');
    final menu = [
      for (final a in examMenu(f)) ExamWsMenuItem(a, guard: a == WsAction.archive ? null : ExamWsGuards(f).canDelete()),
    ];
    await expectNoLayoutErrors(
        tester,
        () => ListView(padding: const EdgeInsets.all(16), children: [
              for (final s in [ExamStage.draft, ExamStage.scheduled, ExamStage.live, ExamStage.printing, ExamStage.results])
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: ExamWsHeader(
                    title: f.title,
                    stage: s,
                    chips: const [
                      ExamWsChip(Icons.menu_book_outlined, 'الرياضيات ٣ ثانوي (أ، ب) ودورة المراجعة النهائية'),
                      ExamWsChip(Icons.computer_outlined, 'على المنصة'),
                      ExamWsChip(Icons.timer_outlined, '٤٥ دقيقة'),
                      ExamWsChip(Icons.verified_user_outlined, 'مراقبة عادية'),
                    ],
                    stateButton: examStateButton(s),
                    onState: () {},
                    onSettings: () {},
                    menu: menu,
                    onMenu: (_) {},
                    onBack: () {},
                  ),
                ),
            ]),
        act: (tester) async {
          await tester.tap(find.byKey(const ValueKey('xw.header.more')).first);
        });
  });

  testWidgets('KPI rows of 3 and 4', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => ListView(padding: const EdgeInsets.all(16), children: const [
              ExamKpiRow(items: [ExamKpi('صُحّح آليًا', '٨٨٪'), ExamKpi('تنتظرك', '١٢'), ExamKpi('اعتراضات الطلاب على الدرجات', '٣')]),
              SizedBox(height: 16),
              ExamKpiRow(items: [
                ExamKpi('المتوسط', '١٤٫٢', hint: 'من ٢٠'),
                ExamKpi('نجحوا', '٨٣٪'),
                ExamKpi('أعلى درجة', '٢٠'),
                ExamKpi('أقل درجة', '٦'),
              ]),
            ]));
  });

  testWidgets('answer pair: every tone, long text, no model, the phone toggle', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => ListView(padding: const EdgeInsets.all(16), children: [
              for (final t in AnswerTone.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AnswerPair(answer: t == AnswerTone.unanswered ? '' : longAnswer, model: longAnswer, tone: t),
                ),
              const AnswerPair(answer: '(ج) ٨', model: null, tone: AnswerTone.right),
              const AnswerPair(answer: '(أ) ص = ٢^س', model: '(ب) ص = (½)^س', tone: AnswerTone.wrong, initialView: AnswerPairView.model),
            ]),
        act: (tester) async {
          final tab = find.text('مع بعض');
          if (tab.evaluate().isNotEmpty) await tester.tap(tab.first, warnIfMissed: false);
        });
  });
}
