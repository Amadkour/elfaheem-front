// features/analytics/student/flags/student_flags_screen.dart: Review (redesign S-C, Stu2Exams?screen=review).
//
// Two banks, one course or every course (courseId null, the Exams area's Review page):
//   [Saved]      questions the student bookmarked during an exam ("Got it" removes the bookmark)
//   [Got wrong]  questions answered wrongly (his answer next to the right one)
// The hero counts them and starts a run through them as flash cards (question, then the answer). Course chips narrow
// the list when it spans several courses.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_responsive.dart';
import 'package:flutter_education_app/features/exams/stu_exam_sit.dart';
import 'package:flutter_education_app/features/courses/student/stu_bits.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/features/analytics/student/flags/student_flags_api.dart';
import 'package:flutter_education_app/features/analytics/student/flags/student_flags_provider.dart';
import 'package:flutter_education_app/utils/helpers.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:provider/provider.dart';

class StudentFlagsScreen extends StatelessWidget {
  const StudentFlagsScreen({
    super.key,
    this.courseId,
    this.courseTitle,
    this.initialTab = 0,
    this.courseNames = const {},
    this.provider,
  });

  /// Null: every course.
  final int? courseId;
  final String? courseTitle;

  /// 0 = saved, 1 = got wrong.
  final int initialTab;

  /// Course id -> name, for the course chips and each card's course line.
  final Map<int, String> courseNames;

  /// A ready provider (tests); null = one for [courseId], loaded now.
  final StudentFlagsProvider? provider;

  @override
  Widget build(BuildContext context) {
    final view = AppAreaScope(
      area: AppArea.exam,
      child: _View(courseTitle: courseTitle, initialTab: initialTab, courseNames: courseNames),
    );
    if (provider != null) return ChangeNotifierProvider.value(value: provider!, child: view);
    return ChangeNotifierProvider(create: (_) => StudentFlagsProvider(courseId: courseId)..load(), child: view);
  }
}

class _View extends StatefulWidget {
  const _View({required this.courseTitle, required this.initialTab, required this.courseNames});

  final String? courseTitle;
  final int initialTab;
  final Map<int, String> courseNames;

  @override
  State<_View> createState() => _ViewState();
}

class _ViewState extends State<_View> {
  late int _tab = widget.initialTab.clamp(0, 1);

  /// The tabs' share of a wide card's head (`.ex-rseg`).
  static const double _tabsWide = 380;
  int? _course;

  void _practice(List<FlaggedQuestion> items) {
    if (items.isEmpty) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => ScReviewRunPage(items: items, courseNames: widget.courseNames)));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<StudentFlagsProvider>();
    final all = _tab == 0 ? p.review : p.read;
    final courses = {for (final q in [...p.review, ...p.read]) q.courseId};
    final shown = _course == null ? all : all.where((q) => q.courseId == _course).toList();
    final total = p.review.length + p.read.length;
    final empty = !p.loading && p.error == null && total == 0;

    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.desktop;
    final start = empty || all.isEmpty
        ? null
        : AppButton.hot(label: 'sc_review_start'.tr, icon: Icons.play_arrow_rounded, onPressed: () => _practice(shown));
    final hero = AppHero(
      wipe: false,
      title: empty
          ? 'sc_review_empty_title'.tr
          : appDigits(countText(total,
              ar1: 'سؤال واحد يستحق نظرة',
              ar2: 'سؤالان يستحقان نظرة',
              arFew: '{n} أسئلة تستحق نظرة',
              arMany: '{n} سؤالًا يستحق نظرة',
              en1: '1 question worth a look',
              en: '{n} questions worth a look')),
      subtitle: empty ? 'sc_review_empty_sub'.tr : (widget.courseTitle ?? (wide ? 'sc_review_sub'.tr : null)),
      // the button under the title on a phone, at the hero's end on a wide page
      headAction: wide ? start : null,
      actions: [if (!wide && start != null) start],
    );

    Widget card;
    if (p.loading && total == 0) {
      card = const AppCard(child: AppLoadingState(items: 3));
    } else if (p.error != null && total == 0) {
      card = AppCard(child: AppErrorState(message: p.error, onRetry: p.load));
    } else if (empty) {
      card = AppCard(
        child: AppEmpty(
          icon: Icons.bookmark_added_outlined,
          title: 'sc_review_all_clear'.tr,
          message: 'sc_review_all_clear_sub'.tr,
          actionLabel: 'sc_review_back_to_exams'.tr,
          onAction: () => Navigator.maybePop(context),
        ),
      );
    } else {
      final tabs = AppTabs(
        expand: true,
        index: _tab,
        onChanged: (i) => setState(() => _tab = i),
        items: [
          AppTabItem(appDigits('${'sc_review_tab_saved'.tr}، ${p.review.length}')),
          AppTabItem(appDigits('${'sc_review_tab_wrong'.tr}، ${p.read.length}')),
        ],
      );
      final filter = courses.length < 2
          ? null
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                AppChip(label: 'sc_all'.tr, selected: _course == null, onTap: () => setState(() => _course = null)),
                for (final id in courses) ...[
                  const SizedBox(width: AppSpace.xs),
                  AppChip(
                    label: widget.courseNames[id] ?? 'sc_course_n'.tr.replaceAll('{n}', appDigits('$id')),
                    leading: Center(child: _Dot(color: subjectColors(context, widget.courseNames[id]).tone.color)),
                    selected: _course == id,
                    onTap: () => setState(() => _course = id),
                  ),
                ],
              ]),
            );
      card = AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (wide && filter != null)
            Row(children: [
              SizedBox(width: _tabsWide, child: tabs),
              const SizedBox(width: AppSpace.md),
              Expanded(child: Align(alignment: AlignmentDirectional.centerEnd, child: filter)),
            ])
          else ...[
            tabs,
            if (filter != null) ...[const SizedBox(height: AppSpace.sm), filter],
          ],
          const SizedBox(height: AppSpace.md),
          AppWipeSwitcher(
            switchKey: '$_tab.$_course',
            child: _Bank(
              items: shown,
              wrong: _tab == 1,
              enabled: _tab == 0 ? p.settings.allowReview : p.settings.allowRead,
              courseNames: widget.courseNames,
              onGotIt: _tab == 0 ? p.removeReview : null,
            ),
          ),
        ]),
      );
    }

    return BasePage(
      appBar: AppHeader(onRefresh: p.load, title: 'sc_review_page_title'.tr),
      width: AppWidth.wide,
      child: AppRefresh(
        onRefresh: p.load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: AppSpace.xl),
          children: [
            AppHeroOverlap(
              hero: hero,
              body: Padding(padding: EdgeInsets.symmetric(horizontal: wide ? AppSpace.lg : AppSpace.md), child: card),
            ),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: AppSpace.xs + AppSpace.xxs / 2,
        height: AppSpace.xs + AppSpace.xxs / 2,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}

// ── One bank ────────────────────────────────────────────────────────────────────────────────────────────────────────

class _Bank extends StatelessWidget {
  const _Bank({
    required this.items,
    required this.wrong,
    required this.enabled,
    required this.courseNames,
    required this.onGotIt,
  });

  final List<FlaggedQuestion> items;
  final bool wrong;
  final bool enabled;
  final Map<int, String> courseNames;
  final Future<void> Function(FlaggedQuestion q)? onGotIt;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return AppEmpty(
        icon: wrong ? Icons.task_alt_rounded : Icons.bookmark_border_rounded,
        title: !enabled ? 'flag_disabled'.tr : (wrong ? 'flag_empty_read'.tr : 'flag_empty_review'.tr),
      );
    }
    Widget one(int i) => AppDeal(
          index: i,
          group: 'sc.review',
          child: ScFlaggedCard(
            key: ValueKey('sc.flag.${items[i].questionId}'),
            course: courseNames[items[i].courseId],
            exam: items[i].examName,
            question: items[i].title,
            yourAnswer: wrong ? items[i].lastWrongAnswer : null,
            rightAnswer: wrong ? items[i].correctAnswer : null,
            note: items[i].at == null ? null : (wrong ? 'sc_review_wrong_at' : 'sc_review_saved_at').tr.replaceAll('{t}', stuAgo(items[i].at!)),
            onGotIt: onGotIt == null ? null : () => onGotIt!(items[i]),
          ),
        );
    // `.ex-rg`: two cards in a row on a wide page
    return LayoutBuilder(builder: (context, box) {
      final two = box.maxWidth >= Breakpoints.mobile;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < items.length; i += two ? 2 : 1) ...[
          if (i > 0) const SizedBox(height: AppSpace.sm),
          if (!two)
            one(i)
          else
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: one(i)),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: i + 1 < items.length ? one(i + 1) : const SizedBox.shrink()),
            ]),
        ],
      ]);
    });
  }
}

/// One question of the Review page, plain values: the course (with its colour) and the exam, the question, and for
/// a wrong one the student's answer beside the right one; "Got it" when the bookmark can be removed.
class ScFlaggedCard extends StatelessWidget {
  const ScFlaggedCard({
    super.key,
    this.course,
    required this.exam,
    required this.question,
    this.yourAnswer,
    this.rightAnswer,
    this.note,
    this.onGotIt,
  });

  final String? course;
  final String exam;
  final String question;
  final String? yourAnswer;
  final String? rightAnswer;

  /// "Saved yesterday".
  final String? note;
  final VoidCallback? onGotIt;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sub = subjectColors(context, course);
    Widget answer(String label, String text, KitTone tone) => Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
          decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.control)),
          // the label leads in the page's direction whatever the answer's own letters
          child: ExamRichText('$label: \u2068$text\u2069', style: AppType.label(context).copyWith(color: tone.ink, fontWeight: FontWeight.w700)),
        );
    final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          _Dot(color: sub.tone.color),
          const SizedBox(width: AppSpace.xs),
          Flexible(
            child: Text.rich(
              TextSpan(children: [
                if (course != null)
                  TextSpan(text: '$course، ', style: TextStyle(color: sub.tone.ink, fontWeight: FontWeight.w600)),
                TextSpan(text: exam),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.meta(context),
            ),
          ),
        ]),
        const SizedBox(height: AppSpace.xs),
        ExamRichText(question, style: AppType.tileTitle(context).copyWith(fontSize: 16, height: 1.75, fontWeight: FontWeight.w700)),
        if (yourAnswer != null || rightAnswer != null) ...[
          const SizedBox(height: AppSpace.sm),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            if ((yourAnswer ?? '').isNotEmpty) answer('sc_review_your_answer'.tr, yourAnswer!, c.kit.live),
            if ((rightAnswer ?? '').isNotEmpty) answer('sc_review_right_answer'.tr, rightAnswer!, c.kit.ok),
          ]),
        ],
        if (onGotIt != null || note != null) ...[
          const SizedBox(height: AppSpace.xs),
          // `.ex-rcf`: when it was saved, "Got it" at the end
          Row(children: [
            Expanded(child: note == null ? const SizedBox.shrink() : Text(note!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
            if (onGotIt != null)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppTile.wideTrailing),
                child: StuLink('sc_review_got_it'.tr, icon: Icons.check_rounded, ink: c.textDark, onTap: onGotIt),
              ),
          ]),
        ],
      ]);
    // Stu2Exams: a framed card with a tinted corner in the subject's colour
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile + AppSpace.hair),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      child: Stack(children: [
        PositionedDirectional(
          top: 0,
          end: 0,
          child: ExcludeSemantics(
            child: ClipPath(
              clipper: _CornerClip(Directionality.of(context)),
              child: SizedBox(width: AppDashSize.avatarSm, height: AppDashSize.avatarSm, child: ColoredBox(color: sub.tone.tint)),
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.all(AppSpace.md), child: body),
      ]),
    );
  }
}

/// The right-angled corner at the card's start edge (the triangle's square corner touches the top-start corner).
class _CornerClip extends CustomClipper<Path> {
  const _CornerClip(this.dir);
  final TextDirection dir;

  @override
  Path getClip(Size size) {
    final rtl = dir == TextDirection.rtl;
    final right = rtl ? 0.0 : size.width;
    final left = rtl ? size.width : 0.0;
    return Path()
      ..moveTo(right, 0)
      ..lineTo(left, 0)
      ..lineTo(right, size.height)
      ..close();
  }

  @override
  bool shouldReclip(_CornerClip old) => old.dir != dir;
}

// ── The run: one flash card at a time ───────────────────────────────────────────────────────────────────────────────

class ScReviewRunPage extends StatefulWidget {
  const ScReviewRunPage({super.key, required this.items, this.courseNames = const {}});

  final List<FlaggedQuestion> items;
  final Map<int, String> courseNames;

  @override
  State<ScReviewRunPage> createState() => _ScReviewRunPageState();
}

class _ScReviewRunPageState extends State<ScReviewRunPage> {
  int _i = 0;
  bool _flipped = false;

  void _go(int d) => setState(() {
        _i = (_i + d).clamp(0, widget.items.length - 1);
        _flipped = false;
      });

  @override
  Widget build(BuildContext context) {
    final q = widget.items[_i];
    final last = _i == widget.items.length - 1;
    Widget face(bool back) => AppCard(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppDashSize.courseTile),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(back ? 'sc_review_right_answer'.tr : q.examName,
                  textAlign: TextAlign.center, style: AppType.meta(context)),
              const SizedBox(height: AppSpace.sm),
              Text(
                back ? (q.correctAnswer ?? 'sc_review_answer_after_result'.tr) : q.title,
                textAlign: TextAlign.center,
                textDirection: Helpers.textDirOf(back ? (q.correctAnswer ?? '') : q.title),
                style: AppType.section(context),
              ),
              if (!back && q.options.isNotEmpty) ...[
                const SizedBox(height: AppSpace.md),
                for (final o in q.options)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.xs),
                    child: AppTile(title: o, dense: true),
                  ),
              ],
            ]),
          ),
        );
    return AppAreaScope(
      area: AppArea.exam,
      child: BasePage(
        appBar: AppHeader(
            title: 'sc_review_run_title'.tr
                .replaceAll('{n}', appDigits('${_i + 1}'))
                .replaceAll('{m}', appDigits('${widget.items.length}'))),
        width: AppWidth.form,
        child: ListView(padding: const EdgeInsets.all(AppSpace.md), children: [
          AppProgressBar(value: (_i + 1) * 100 / widget.items.length),
          const SizedBox(height: AppSpace.md),
          GestureDetector(
            onTap: () => setState(() => _flipped = !_flipped),
            child: AppFlip3D(flipped: _flipped, front: face(false), back: face(true)),
          ),
          const SizedBox(height: AppSpace.md),
          AppButton.primary(
            label: _flipped ? (last ? 'sc_review_done'.tr : 'sc_review_next'.tr) : 'sc_review_show_answer'.tr,
            expand: true,
            onPressed: () {
              if (!_flipped) {
                setState(() => _flipped = true);
              } else if (last) {
                Navigator.maybePop(context);
              } else {
                _go(1);
              }
            },
          ),
          if (_i > 0) ...[
            const SizedBox(height: AppSpace.xs),
            AppButton.ghost(label: 'sc_review_previous'.tr, expand: true, onPressed: () => _go(-1)),
          ],
        ]),
      ),
    );
  }
}
