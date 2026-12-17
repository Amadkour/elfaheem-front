// The course projects' grading (F5) on a phone (320), a tablet (800) and a wide window (1400), in Arabic and
// English, text × 1.3: the page (queue; the split view with a team open), the review in every tab, the rubric
// panel (one grade for the team, per student, late with the override open, not submitted, published), the
// contribution, the queue alone (empty, filtered) and the return dialog's form.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/projects/grading/prj_contribution.dart';
import 'package:flutter_education_app/features/courses/projects/grading/prj_grading_page.dart';
import 'package:flutter_education_app/features/courses/projects/grading/prj_rubric_panel.dart';
import 'package:flutter_education_app/features/courses/projects/grading/prj_team_review.dart';
import 'package:flutter_education_app/features/courses/projects/prj_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_harness.dart';
import 'prj_grading_data.dart';

/// [expectNoLayoutErrors] plus the tablet width (the harness has 320 and 1400).
Future<void> _allSizes(WidgetTester tester, Widget Function() build, {bool scaffold = true, Future<void> Function(WidgetTester)? act}) async {
  await expectNoLayoutErrors(tester, build, scaffold: scaffold, act: act);
  final prev = AppConfig.lang;
  addTearDown(() {
    AppConfig.lang = prev;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  for (final lang in layoutLangs) {
    AppConfig.lang = lang;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 900);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(layoutHost(build(), scaffold: scaffold));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (act != null) {
      await act(tester);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }
    expect(tester.takeException(), isNull, reason: 'layout error at 800x900 / $lang');
  }
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 2));
}

Widget _scroll(Widget child) => SingleChildScrollView(padding: const EdgeInsets.all(12), child: child);

void main() {
  setUp(() => AppConfig.lang = 'ar');

  group('page', () {
    testWidgets('the queue', (tester) async {
      await _allSizes(tester, () => PrjGradingPage(courseId: 3, projectId: 7, api: grApi(), title: 'مشروع تحليل بيانات الطقس في محافظات مصر', listenLive: false),
          scaffold: false);
    });

    testWidgets('a team open (split on wide windows, pushed on phones)', (tester) async {
      await _allSizes(
        tester,
        () => PrjGradingPage(courseId: 3, projectId: 7, api: grApi(), title: 'الطقس', listenLive: false),
        scaffold: false,
        act: (t) async {
          await t.tap(find.byKey(const ValueKey('prj.queue.team.9')));
        },
      );
    });

    testWidgets('an empty filtered queue', (tester) async {
      await _allSizes(
        tester,
        () => PrjGradingPage(courseId: 3, projectId: 7, api: grApi()..queueAnswer = const PrjQueue(), listenLive: false),
        scaffold: false,
      );
    });
  });

  group('review', () {
    Widget review({PrjReview? r}) => PrjTeamReview(api: grApi(review: r), courseId: 3, projectId: 7, teamId: 9);

    testWidgets('files (code first)', (tester) async {
      await _allSizes(tester, () => review());
    });

    testWidgets('the document and the upload', (tester) async {
      await _allSizes(tester, () => review(), act: (t) async {
        await t.tap(find.byKey(const ValueKey('prj.review.file.1')));
        await t.pump();
        await t.tap(find.byKey(const ValueKey('prj.review.file.2')));
      });
    });

    testWidgets('the grade tab (phone) / contribution', (tester) async {
      await _allSizes(tester, () => review(), act: (t) async {
        final tabs = find.text(AppConfig.lang == 'ar' ? 'المساهمة' : 'Contribution');
        if (tabs.evaluate().isNotEmpty) await t.tap(tabs.first);
      });
    });

    testWidgets('a solo student, not submitted', (tester) async {
      await _allSizes(tester, () => review(r: grReview(members: [grMembers.first], submitted: false)));
    });
  });

  group('rubric panel', () {
    testWidgets('one grade for the team, late', (tester) async {
      await _allSizes(tester, () => _scroll(PrjRubricPanel(draft: PrjGradeDraft.of(grReview()), rubric: grRubric, lateDays: 2)));
    });

    testWidgets('per student with the override open', (tester) async {
      await _allSizes(
        tester,
        () => _scroll(PrjRubricPanel(
          draft: PrjGradeDraft.of(grReview())..setSame(false),
          rubric: grRubric,
          lateDays: 12,
          graded: true,
        )),
        act: (t) async {
          await t.ensureVisible(find.byKey(const ValueKey('prj.grade.penalty.edit')));
          await t.pump();
          await t.tap(find.byKey(const ValueKey('prj.grade.penalty.edit')));
        },
      );
    });

    testWidgets('published, and not submitted', (tester) async {
      await _allSizes(tester, () => _scroll(Column(children: [
            PrjRubricPanel(draft: PrjGradeDraft.of(grReview()), rubric: grRubric, graded: true, published: true),
            PrjRubricPanel(draft: PrjGradeDraft.of(grReview()), rubric: const PrjRubric(maxPoints: 100), canGrade: false),
          ])));
    });
  });

  testWidgets('contribution (bars + lines, and empty)', (tester) async {
    await _allSizes(tester, () => _scroll(Column(children: [
          PrjContributionView(items: grReview().contribution),
          const PrjContributionView(items: []),
        ])));
  });

  testWidgets('the return form', (tester) async {
    await _allSizes(tester, () => _scroll(const PrjReturnForm()), act: (t) async {
      await t.tap(find.byKey(const ValueKey('prj.return.send')));
    });
  });
}
