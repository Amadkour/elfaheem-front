// Exams redesign P6 (T08): one student's paper next to the model answer at 320 × 640 and 1400 × 900, ar / en, × 1.3;
// what the pure half reads out of the two replies, and the mark edit's call.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/workspace/results/student_paper_page.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/results_data.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/student_paper_data.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../support/xw_results_sample.dart';
import '../support/xw_strings.dart';
import 'layout_harness.dart';

const _base = '/api/v1/exam';

void main() {
  setUpAll(loadXwSidecars);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    AppConfig.lang = 'ar';
    AppConfig.disableList = [];
  });

  test('both answers in words with the student\'s own letters, the explanation, the note, the tones', () {
    final p = xwPaper();
    expect(p.marked, isTrue);
    expect(p.minutes, 38);
    expect(p.answers[0].answer, '(ج) ٨');
    expect(p.answers[1].model, '(ب) ٤ — لأن الأساس بين الصفر والواحد');
    expect(p.answers[2].comment, contains('الطرح الأخير'));
    expect([for (final a in p.answers) a.tone], [AnswerTone.right, AnswerTone.wrong, AnswerTone.partial, AnswerTone.right, AnswerTone.unanswered]);
    expect([for (final f in PaperFilter.values) p.of(f).length], [5, 2, 1]);
  });

  testWidgets('the paper, both states of the key', (t) async {
    for (final sent in [false, true]) {
      await expectNoLayoutErrors(
          t,
          () => SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: StudentPaperView(
                  paper: xwPaper(keySent: sent),
                  name: 'مريم خالد عبد الرحمن السيد الشرقاوي',
                  attempts: const [PaperAttempt(90, 1), PaperAttempt(101, 2)],
                  position: 7,
                  total: 40,
                  onAttempt: (_) {},
                  onPrevious: () {},
                  onNext: () {},
                  onSendKey: sent ? null : () {},
                  onWithdrawKey: sent ? () {} : null,
                  onPrint: () {},
                  onProctor: () {},
                  onEdit: (_) {},
                ),
              ));
    }
  });

  testWidgets('the page: next student in the table\'s order, a mark edit posts to the answer', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1400, 2400);
    addTearDown(t.view.reset);
    Object? marked;
    final fake = FakeApi({
      'GET $_base/attempts/101/review': (_) => xwReview(),
      'GET $_base/attempts/101/key-view': (_) => xwKeyView,
      'GET $_base/attempts/102/review': (_) => {...xwReview(), 'id': 102, 'student_id': 12, 'score': 19},
      'GET $_base/attempts/102/key-view': (_) => xwKeyView,
      'POST $_base/answers/502/mark': (o) {
        marked = o.data;
        return {'ok': true};
      },
    }, latency: const Duration(milliseconds: 5))
      ..install();
    PaperOrder.remember(9, PaperOrder.fromBoard(xwBoard().stats.entries.where((e) => e.attemptId! <= 102).toList()..sort((a, b) => a.attemptId!.compareTo(b.attemptId!)), xwSources().siblings));
    var changed = 0;
    Future<void> settle() async {
      for (var i = 0; i < 15; i++) {
        await t.pump(const Duration(milliseconds: 60));
      }
    }

    await t.pumpWidget(layoutHost(StudentPaperPage(facts: ExamWsFacts.fromJson(xwExam()), attemptId: 101, onChanged: () => changed++, now: xwNow), scale: 1, scaffold: false));
    await settle();
    expect(find.text('المحاولة ٢ من ٢'), findsOneWidget);
    expect(find.text('أرسل النموذج لهذا الطالب'), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('xw.paper.edit.2')));
    await settle();
    await t.enterText(find.byType(TextField).first, '1');
    await t.pump();
    await t.tap(find.text('حفظ الدرجة'));
    await settle();
    expect((marked as Map)['score'], 1);
    expect(changed, 1);

    await t.tap(find.byKey(const ValueKey('xw.paper.next')));
    await settle();
    expect(find.text('يوسف أحمد'), findsWidgets);
    expect(find.text('٢ من ٢'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
    fake.uninstall();
  });
}
