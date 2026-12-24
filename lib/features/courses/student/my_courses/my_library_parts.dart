// lib/features/courses/student/my_courses/my_library_parts.dart — the library parts of the student's "My courses"
// (the page is a bookcase, as the teacher's My courses and the home's "My library").
//
//   MyCoursesContinueCard   "Pick up where you stopped": the course as a small book, how far it is on a slim bar,
//                           and ONE forward button
//   MyLibraryHead           the row over the case: "My library", how many courses stand in it, the shelves / list
//                           switch and "Add"
//   myCourseBook()          a course of the list as a cover of the case (the progress at its foot)
//   LibraryAddSheetView     "Add to your library": the courses recommended for me, each with its reason, its price
//                           and "Add" (it saves the course to my library: LibrarySaves), "My interests" and the
//                           catalogue under them
//   showLibraryAddSheet()   the sheet over ONE GET /me/recommendations, asked when it opens; never opened for an
//                           account that has no recommendations (libraryAddAllowed)
//
// Plain values in, callbacks out (test/ui/my_library_layout_test.dart).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/home/me_home.dart' show MeHomeService;
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/courses/course_list_card.dart';
import 'package:flutter_education_app/features/courses/course_price_tag.dart' show coursePriceLabel;
import 'package:flutter_education_app/features/courses/roadmap/recommendations.dart' show showInterestsSheet;
import 'package:flutter_education_app/features/courses/roadmap/roadmap_api.dart';
import 'package:flutter_education_app/features/courses/student/student_course_facts.dart' show studentNextLessonOf;
import 'package:flutter_education_app/features/home/student/home_sections.dart' show StudentShelfBook;
import 'package:flutter_education_app/features/home/student/library_saves.dart';
import 'package:flutter_education_app/features/home/student/models.dart';
import 'package:flutter_education_app/utils/widget/app_navigator.dart' show AppNavigator;

String _titleOf(CourseModel c) =>
    (AppConfig.lang == 'ar' ? c.titleAr ?? c.titleEn : c.titleEn ?? c.titleAr) ?? '';

/// "الرياضيات ٢ ثانوي، الفصل الأول" → "الرياضيات" (the subject part of a course name).
String _subjectOf(String title) =>
    title.split(RegExp(r'[:،,]')).first.trim().split(RegExp(r'\s+[0-9٠-٩]')).first.trim();

/// The colour key a course wears everywhere in the library (the cover on the shelf, the small book of a row).
String _toneKeyOf(String title) => courseToneKeyOf(courseSubjectKeyOf(title), seed: title);

/// "٦ دورات" in words.
String myLibraryCount(int n) => countText(n,
        ar1: 'دورة واحدة', ar2: 'دورتان', arFew: '{n} دورات', arMany: '{n} دورة', en1: '1 course', en: '{n} courses')
    .replaceAll('{n}', appDigits('$n'));

/// A slim progress bar: [value] 0..1 of [color] on the hairline's colour.
class _Bar extends StatelessWidget {
  const _Bar({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(AppRadius.pill);
    return Container(
      height: AppSpace.xs - AppSpace.xxs / 2,
      decoration: BoxDecoration(color: context.colors.kit.line, borderRadius: r),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: value.clamp(0, 1).toDouble(),
          child: DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: r), child: const SizedBox.expand()),
        ),
      ),
    );
  }
}

/// A course as a small book: [CourseBookCover] in the course's colour with its subject's glyph on the face.
class _MiniBook extends StatelessWidget {
  const _MiniBook({required this.title, required this.width, required this.height});

  final String title;
  final double width, height;

  @override
  Widget build(BuildContext context) {
    final key = _toneKeyOf(title);
    final s = context.colors.kit.subject(key);
    return ExcludeSemantics(
      child: Stack(alignment: Alignment.center, children: [
        CourseBookCover(toneKey: key, label: '', width: width, height: height),
        Icon(courseSubjectIcon(courseSubjectKeyOf(title)), size: width * .44, color: s.fg.withValues(alpha: .92)),
      ]),
    );
  }
}

/// "Pick up where you stopped": the course as a small book leaning on the card, its name and the lesson I am on,
/// how far I am on a slim bar, and the forward button (beside them on a wide card, under them on a phone).
class MyCoursesContinueCard extends StatelessWidget {
  const MyCoursesContinueCard({super.key, required this.course, this.onContinue, this.onTap});

  /// From this width the card is one row (book · text · button).
  static const double _rowMin = 640;

  /// The small book and how far it leans (radians).
  static const double _bookW = AppDashSize.avatarSm, _bookH = AppDashSize.ring, _lean = .06;

  /// The progress bar of a wide card.
  static const double _barW = AppDashSize.courseTile;

  final CourseModel course;
  final VoidCallback? onContinue;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final warm = c.kit.warmTone;
    final title = _titleOf(course);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // the lesson I am on ("Lesson 8 of 24") when the course counts its lessons, else how far I am
    final next = studentNextLessonOf(course);
    final total = course.materialsTotal > 0 ? course.materialsTotal : course.sessionsCount;
    final at = (course.materialsCompleted + 1).clamp(1, total < 1 ? 1 : total);
    final line = total > 0
        ? 'sa_my_lesson_of'.tr.replaceAll('{n}', appNumber(at)).replaceAll('{t}', appNumber(total))
        : 'sa_my_progress_line'.tr.replaceAll('{n}', appNumber(course.progress));
    final head = next == null || next.isEmpty ? title : '${_subjectOf(title)}: $next';
    final percent = course.progress.clamp(0, 100);
    final book = Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpace.xxs),
      child: Transform.rotate(
        angle: rtl ? _lean : -_lean,
        child: _MiniBook(title: title, width: _bookW, height: _bookH),
      ),
    );
    final lessonLine =
        Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium));
    final bar = Row(children: [
      Expanded(child: _Bar(value: percent / 100, color: c.primary)),
      const SizedBox(width: AppSpace.xs),
      Text(appPercent(percent),
          maxLines: 1, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
    ]);
    // [wide]: the bar stands apart, beside the button, and the lesson line closes the words
    Widget text({required bool wide}) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.bookmark_rounded, size: AppIconSize.sm, color: warm.color),
            const SizedBox(width: AppSpace.xxs),
            Flexible(
              child: Text('sa_home_cont_card'.tr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.label(context).copyWith(color: warm.ink, fontWeight: FontWeight.w700)),
            ),
          ]),
          const SizedBox(height: AppSpace.xxs),
          Text(head, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
          if (wide) ...[
            const SizedBox(height: AppSpace.xxs),
            lessonLine,
          ] else ...[
            const SizedBox(height: AppSpace.xs),
            bar,
            const SizedBox(height: AppSpace.xxs),
            lessonLine,
          ],
        ]);
    AppButton button({bool expand = false}) => AppButton.hot(
        expand: expand, label: 'sa_my_continue'.tr, icon: Icons.arrow_right_rounded, onPressed: onContinue);
    return AppCard(
      highlight: true,
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, box) => box.maxWidth >= _rowMin
            ? Row(children: [
                book,
                const SizedBox(width: AppSpace.md),
                Expanded(child: text(wide: true)),
                const SizedBox(width: AppSpace.lg),
                SizedBox(width: _barW, child: bar),
                if (onContinue != null) ...[const SizedBox(width: AppSpace.lg), button()],
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Row(children: [book, const SizedBox(width: AppSpace.md), Expanded(child: text(wide: false))]),
                if (onContinue != null) ...[const SizedBox(height: AppSpace.md), button(expand: true)],
              ]),
      ),
    );
  }
}

/// The row over the case: "My library" and what stands in it, the shelves / list switch, and "Add". [onAdd] null
/// draws no button; [onToggleView] null no switch.
class MyLibraryHead extends StatelessWidget {
  const MyLibraryHead({
    super.key,
    required this.count,
    this.saved = 0,
    this.shelves = true,
    this.onToggleView,
    this.onAdd,
    this.addLabel,
  });

  /// My courses, and the ones I only saved (a bookmark on their cover).
  final int count, saved;

  /// The page shows the bookcase (else the list of cards).
  final bool shelves;
  final VoidCallback? onToggleView;
  final VoidCallback? onAdd;

  /// The button's words in place of "Add to my library" (an organization: "Browse courses").
  final String? addLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sub = saved > 0
        ? '${myLibraryCount(count)} · ${'ms_lib_saved'.tr.replaceAll('{n}', appNumber(saved))}'
        : myLibraryCount(count);
    return LayoutBuilder(builder: (context, box) {
      final roomy = box.maxWidth >= Breakpoints.mobile;
      return Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Semantics(
              header: true,
              child: Text('sd_h_library'.tr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StuHomeType.cardTitle(context).copyWith(color: c.textDark)),
            ),
            Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
          ]),
        ),
        if (onToggleView != null)
          AppIconButton(
            key: const ValueKey('my_courses.view'),
            icon: shelves ? Icons.view_agenda_outlined : Icons.shelves,
            tooltip: (shelves ? 'ms_view_list' : 'ms_view_shelves').tr,
            onPressed: onToggleView,
          ),
        if (onAdd != null) ...[
          const SizedBox(width: AppSpace.xs),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth * .6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: AppButton.primary(
                key: const ValueKey('my_courses.add'),
                label: addLabel ?? (roomy ? 'hv2_lib_add' : 'ms_add').tr,
                icon: Icons.add_rounded,
                size: AppButtonSize.sm,
                onPressed: onAdd,
              ),
            ),
          ),
        ],
      ]);
    });
  }
}

/// [c] as a cover of the case: its progress at the foot; in a list that mixes sides the band names where the
/// course lives ([orgName]).
StudentShelfBook myCourseBook(CourseModel c, {required VoidCallback onOpen, String? orgName}) => StudentShelfBook(
      title: _titleOf(c),
      course: true,
      percent: c.progress.clamp(0, 100),
      kindLabel: orgName == null || orgName.isEmpty ? null : orgName,
      imageUrl: c.imageUrl.isEmpty ? null : c.imageUrl,
      onOpen: onOpen,
    );

/// A recommendations sheet makes sense here: a personal student account with the feature on (D-120).
bool libraryAddAllowed(String? role) => role == 'student' && !roadmapOrgAccount(role) && !roadmapOff(kRoadmapRecsKey);

/// The saved courses' ids the home already holds (no request).
Set<int> _homeSavedCourses() => {
      for (final x in HomeSavedItem.listOf(MeHomeService.instance.home?.librarySaved ?? const []))
        if (x.isCourse) x.id,
    };

/// "Add to your library" over the recommendations; [onBrowse] is the catalogue.
Future<void> showLibraryAddSheet(BuildContext context, {RoadmapApi api = const RoadmapApi(), VoidCallback? onBrowse}) =>
    showAppSheet<void>(context, (_) => _LibraryAddSheet(api: api, onBrowse: onBrowse));

class _LibraryAddSheet extends StatefulWidget {
  const _LibraryAddSheet({required this.api, this.onBrowse});

  final RoadmapApi api;
  final VoidCallback? onBrowse;

  @override
  State<_LibraryAddSheet> createState() => _LibraryAddSheetState();
}

class _LibraryAddSheetState extends State<_LibraryAddSheet> {
  /// How many courses the sheet offers.
  static const int _limit = 12;

  RecPage? _page;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final p = await widget.api.recommendations(limit: _limit);
      // what already stands on my shelf with a bookmark is not offered again
      final mine = _homeSavedCourses();
      final items = [for (final x in p.items) if (!mine.contains(x.course.id)) x];
      if (!mounted) return;
      setState(() => _page = RecPage(items: items, total: p.total, hidden: p.hidden));
      RecEventLog.instance.shown(items.map((x) => x.course.id));
    } catch (e) {
      if (!mounted) return;
      // an account the server gives no recommendations: the sheet says so and keeps the catalogue
      setState(() => roadmapHiddenError(e) ? _page = const RecPage() : _failed = true);
    }
  }

  Future<void> _interests() async {
    final changed = await showInterestsSheet(context, api: widget.api);
    if (changed == true && mounted) {
      setState(() => _page = null);
      await _load();
    }
  }

  void _open(RmCourse c) {
    RecEventLog.instance.opened(c.id);
    AppNavigator.openCourse(c.id);
  }

  @override
  Widget build(BuildContext context) {
    final store = LibrarySaves.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => LibraryAddSheetView(
        page: _page,
        failed: _failed,
        onRetry: _load,
        isSaved: (id) => store.isSaved('course', id),
        isBusy: (id) => store.isBusy('course', id),
        onToggle: (item) => store.toggle('course', item.course.id),
        onOpen: (item) => _open(item.course),
        onInterests: _interests,
        onBrowse: widget.onBrowse == null
            ? null
            : () {
                Navigator.of(context).maybePop();
                widget.onBrowse!();
              },
      ),
    );
  }
}

/// The sheet from plain values: [page] null = loading.
class LibraryAddSheetView extends StatelessWidget {
  const LibraryAddSheetView({
    super.key,
    required this.page,
    required this.isSaved,
    required this.onToggle,
    required this.onOpen,
    this.isBusy,
    this.failed = false,
    this.onRetry,
    this.onInterests,
    this.onBrowse,
  });

  final RecPage? page;
  final bool failed;
  final bool Function(int courseId) isSaved;
  final bool Function(int courseId)? isBusy;
  final ValueChanged<RecItem> onToggle, onOpen;
  final VoidCallback? onRetry, onInterests, onBrowse;

  @override
  Widget build(BuildContext context) {
    final p = page;
    final List<Widget> body;
    if (failed) {
      body = [
        AppEmpty(icon: Icons.cloud_off_rounded, title: 'ms_add_failed'.tr, actionLabel: 'retry'.tr, onAction: onRetry),
      ];
    } else if (p == null) {
      body = const [AppListSkeleton(items: 4, withAvatar: true)];
    } else if (p.items.isEmpty) {
      body = [
        AppEmpty(
          icon: Icons.auto_stories_rounded,
          title: (p.hidden ? 'ms_add_off' : 'ms_add_empty').tr,
          message: 'ms_add_empty_hint'.tr,
          actionLabel: onInterests == null ? null : 'ms_interests'.tr,
          onAction: onInterests,
        ),
      ];
    } else {
      body = [
        for (final item in p.items)
          LibraryAddRow(
            key: ValueKey('my_courses.add.${item.course.id}'),
            item: item,
            saved: isSaved(item.course.id),
            busy: isBusy?.call(item.course.id) ?? false,
            onToggle: () => onToggle(item),
            onOpen: () => onOpen(item),
          ),
      ];
    }
    final interests = onInterests == null || (p != null && p.items.isEmpty && !failed)
        ? null
        : AppButton.secondary(label: 'ms_interests'.tr, icon: Icons.tune_rounded, onPressed: onInterests);
    final browse = onBrowse == null
        ? null
        : AppButton.primary(label: 'sv_course_list_browse'.tr, icon: Icons.search_rounded, onPressed: onBrowse);
    return AppSheetContent(
      title: 'ms_add_title'.tr,
      subtitle: 'ms_add_sub'.tr,
      icon: Icons.auto_stories_rounded,
      footer: browse != null
          ? AppButtonRow(primary: browse, secondary: [?interests])
          : interests,
      children: body,
    );
  }
}

/// One course to add: a small book in its colour, the name, why it is suggested, who teaches it and what it
/// costs, and "Add" (once added: "In your library", which takes it back out). The row opens the course.
class LibraryAddRow extends StatelessWidget {
  const LibraryAddRow({
    super.key,
    required this.item,
    required this.saved,
    required this.onToggle,
    required this.onOpen,
    this.busy = false,
  });

  /// The small book.
  static const double _bookW = AppDashSize.ringSm, _bookH = AppDashSize.avatarSm + AppSpace.xxs;

  /// Under this width (at text scale 1) the button sits under the words.
  static const double _rowMin = 290;

  final RecItem item;
  final bool saved, busy;
  final VoidCallback onToggle, onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final co = item.course;
    final price = co.isFree ? 'free'.tr : coursePriceLabel(co.currency, co.finalPrice);
    final teacher = (co.teacherName ?? '').trim();
    final facts = [if (teacher.isNotEmpty) teacher, price].join(' · ');
    final button = saved
        ? AppButton.tonal(
            key: const ValueKey('library.add.on'),
            label: 'hv2_lib_in'.tr,
            icon: Icons.check_rounded,
            size: AppButtonSize.sm,
            onPressed: busy ? null : onToggle,
          )
        : AppButton.primary(
            key: const ValueKey('library.add.off'),
            label: 'ms_add'.tr,
            icon: Icons.add_rounded,
            size: AppButtonSize.sm,
            onPressed: busy ? null : onToggle,
          );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: Material(
        color: c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          side: BorderSide(color: c.kit.line, width: AppBorder.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.sm),
            child: LayoutBuilder(builder: (context, box) {
              // a narrow sheet (a small phone, large text): the button goes under the words
              final under = box.maxWidth < _rowMin * MediaQuery.textScalerOf(context).scale(1);
              final toggle = Semantics(toggled: saved, child: button);
              return Row(crossAxisAlignment: under ? CrossAxisAlignment.start : CrossAxisAlignment.center, children: [
                _MiniBook(title: co.name, width: _bookW, height: _bookH),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(co.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
                    const SizedBox(height: AppSpace.xxs),
                    Text(item.reasonText,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.meta(context).copyWith(color: c.kit.warmTone.ink)),
                    const SizedBox(height: AppSpace.xxs),
                    Text(facts, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
                    if (under) ...[
                      const SizedBox(height: AppSpace.xs),
                      Align(alignment: AlignmentDirectional.centerEnd, child: FittedBox(fit: BoxFit.scaleDown, child: toggle)),
                    ],
                  ]),
                ),
                if (!under) ...[const SizedBox(width: AppSpace.xs), toggle],
              ]);
            }),
          ),
        ),
      ),
    );
  }
}
