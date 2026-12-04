// No overflow on any screen size for the v7 student pages rebuilt toward the design (redesign stu4): the nahw lesson
// hero over its reading and round cards, the transfer page's body and the student's own public profile frame.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/nahw/nahw_lesson_page.dart';
import 'package:flutter_education_app/features/nahw/nahw_models.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_widgets.dart';
import 'package:flutter_education_app/features/payments/enrollment/roadmap_enrollment_screen.dart';
import 'package:flutter_education_app/features/payments/enrollment/transfer/transfer_payment_screen.dart';
import 'package:flutter_education_app/features/profile/public_profile/public_profile_page.dart' show StudentMyProfileFrame;
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

NahwLesson _lesson() => NahwLesson.from({
      'id': 14,
      'level_id': 1,
      'title_ar': 'الفاعل وعلامات رفعه الأصلية والفرعية في الجملة الفعلية',
      'title_en': 'The subject of a verb and the signs of its case in a verbal sentence',
      'body_ar': 'الفاعل اسم مرفوع ييجي بعد الفعل.\nعلامته الضمة غالبًا.',
      'stage_reached': 1,
      'progress': {'lesson_id': 14, 'best_score': 50, 'max_score': 100, 'attempts': 2, 'completed': false},
      'exercises': [
        {'id': 1, 'kind': 'choose', 'stage': 'example', 'prompt': 'مين الفاعل؟', 'data': {'options': ['كتب', 'الطالب']}, 'answer': {'index': 1}},
        for (var i = 2; i <= 4; i++)
          {
            'id': i,
            'kind': 'choose',
            'stage': 'practice',
            'prompt': 'وين الفاعل في الجملة؟',
            'data': {'options': ['يقرأ', 'المعلم', 'القصة']},
            'answer': {'index': 1},
            'explanation': 'المعلم هو اللي بيقرأ.',
          },
        {'id': 9, 'kind': 'choose', 'stage': 'test', 'prompt': 'مين الفاعل؟', 'data': {'options': ['أ', 'ب']}, 'answer': {'index': 0}},
      ],
    });

void main() {
  testWidgets('nahw lesson: the hero over the reading card and the round card', (tester) async {
    final l = _lesson();
    Widget hero(String step) => NahwLessonHero(lesson: l, current: step, kicker: 'المستوى المبتدئ، الدرس 4', onOpen: (_) {});
    await expectNoLayoutErrors(tester, () => NahwReadingView(lesson: l, hero: hero('explain'), onStart: () {}));
    for (final checked in [false, true]) {
      await expectNoLayoutErrors(
        tester,
        () => NahwRoundView(
          hero: hero('practice'),
          exercise: l.stageExercises('practice')[1],
          index: 1,
          total: 3,
          score: 1,
          response: const NahwResponse(choice: 2),
          checked: checked,
          onChanged: (_) {},
          onCheck: () {},
          onNext: () {},
        ),
      );
    }
  });

  testWidgets('transfer body', (tester) async {
    final form = GlobalKey<FormState>();
    final ctl = [TextEditingController(), TextEditingController(), TextEditingController()];
    addTearDown(() {
      for (final x in ctl) {
        x.dispose();
      }
    });
    for (final remaining in [47 * 60 + 12, 20, 0]) {
      await expectNoLayoutErrors(
        tester,
        () => TransferPaymentBody(
          details: const TransferMethodDetails(
            bankTransferEnabled: true,
            accountName: 'NextBrain Education and Training Services Company',
            bankName: 'National Bank',
            iban: 'EG380019000500000000263180002',
            swiftCode: 'NBEGEGCX',
            bankInstructions: 'Write your name in the transfer note.',
            instapayEnabled: false,
            currency: 'EGP',
          ),
          isBankTransfer: true,
          amount: 1299.5,
          currencySymbol: 'EGP',
          formKey: form,
          senderName: ctl[0],
          senderPhone: ctl[1],
          reference: ctl[2],
          amountProblem: remaining == 0 ? 'The amount is under the minimum for this method.' : null,
          remainingSeconds: remaining,
          totalSeconds: 3600,
          onPickImage: () {},
          failure: remaining == 0 ? 'The receipt could not be sent.' : null,
        ),
      );
    }
  });

  testWidgets('student public profile frame', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => StudentMyProfileFrame(onEdit: () {}, onShare: () {}, view: ListView(children: const [SizedBox(height: 400)])),
      scaffold: false,
    );
  });

  testWidgets('receipt under review: the steps', (tester) async {
    await expectNoLayoutErrors(tester, () => ListView(children: const [ReceiptReviewSteps()]));
  });

  testWidgets('path checkout', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => RoadmapQuoteView(
        courseName: 'The science path for the third secondary year with every subject in it',
        currencySymbol: 'EGP',
        blocked: true,
        quote: RoadmapQuote.fromJson({
          'items': [
            {'course_id': 1, 'name': 'Chemistry for the second secondary year, the full course', 'state': 'owned'},
            {'course_id': 2, 'name': 'Biology', 'state': 'payable', 'price': 1999.5, 'is_current': true},
            {'course_id': 3, 'name': 'Mock tests', 'state': 'free'},
          ],
          'owned_count': 1,
          'free_count': 1,
          'payable_count': 1,
          'fees': {'course_price': 1999.5, 'platform_fee': 20, 'total': 2019.5},
        }),
      ),
    );
  });
}
