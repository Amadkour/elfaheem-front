// The cabinet behind the teacher bookcase's knob (teacher home v2): every course and book the home carried in ONE
// case (StudentShelfWall), the courses first. It draws what the home already holds (no request); "All my courses"
// and "My store items" lead to the full lists when the shelf carried only the first 30. Opened through
// libraryCabinetRoute (the two wooden doors; under Reduce motion the page just appears).
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/home/student/home_sections.dart' show StudentShelfBook, StudentShelfWall;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

class TeacherLibraryPage extends StatelessWidget {
  const TeacherLibraryPage({
    super.key,
    required this.courses,
    required this.books,
    this.coursesTotal,
    this.booksTotal,
    this.onNewCourse,
    this.onAllCourses,
    this.onStore,
  });

  final List<StudentShelfBook> courses, books;
  final int? coursesTotal, booksTotal;
  final VoidCallback? onNewCourse, onAllCourses, onStore;

  @override
  Widget build(BuildContext context) => BasePage(
        key: const ValueKey('teacher_home.library.cabinet'),
        appBar: ScreenAppBar(title: 'sd_h_library'.tr),
        child: TeacherLibraryView(
          courses: courses,
          books: books,
          coursesTotal: coursesTotal,
          booksTotal: booksTotal,
          onNewCourse: onNewCourse,
          onAllCourses: onAllCourses,
          onStore: onStore,
        ),
      );
}

/// The page's body as plain values (what the layout harness tests).
class TeacherLibraryView extends StatelessWidget {
  const TeacherLibraryView({
    super.key,
    required this.courses,
    required this.books,
    this.coursesTotal,
    this.booksTotal,
    this.onNewCourse,
    this.onAllCourses,
    this.onStore,
  });

  final List<StudentShelfBook> courses, books;

  /// How many there are in all (the shelf carries at most 30 of each); null = the lists' length.
  final int? coursesTotal, booksTotal;
  final VoidCallback? onNewCourse, onAllCourses, onStore;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final nc = coursesTotal ?? courses.length, nb = booksTotal ?? books.length;
    final sep = AppConfig.lang == 'ar' ? '،' : ',';
    final more = nc > courses.length || nb > books.length;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpace.md),
      child: AppWidthBox(
        width: AppWidth.wide,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          AppCard(
            key: const ValueKey('teacher_home.cabinet.header'),
            child: LayoutBuilder(builder: (context, box) {
              final heading = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(
                  '${'t1_hm_my_courses'.tr} (${appDigits('$nc')})$sep ${'th_c1_my_books'.tr} (${appDigits('$nb')})',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: StuHomeType.cardTitle(context).copyWith(color: c.textDark),
                ),
                if (more) ...[
                  const SizedBox(height: AppSpace.xxs),
                  Text('th_c1_cab_latest'.tr, style: AppType.meta(context).copyWith(color: c.textMedium)),
                ],
              ]);
              final actions = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                if (onNewCourse != null)
                  AppButton.primary(
                    key: const ValueKey('teacher_home.cabinet.add'),
                    label: 'th_c1_add_course'.tr,
                    icon: Icons.add_rounded,
                    size: AppButtonSize.sm,
                    onPressed: onNewCourse,
                  ),
                if (onAllCourses != null)
                  AppButton.secondary(
                    key: const ValueKey('teacher_home.cabinet.courses'),
                    label: 'th_c1_all_courses'.tr,
                    icon: Icons.menu_book_outlined,
                    size: AppButtonSize.sm,
                    onPressed: onAllCourses,
                  ),
                if (onStore != null)
                  AppButton.secondary(
                    key: const ValueKey('teacher_home.cabinet.store'),
                    label: 'th_c1_my_store'.tr,
                    icon: Icons.storefront_rounded,
                    size: AppButtonSize.sm,
                    onPressed: onStore,
                  ),
              ]);
              if (box.maxWidth < 700) {
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                  heading,
                  const SizedBox(height: AppSpace.sm),
                  actions,
                ]);
              }
              return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                Expanded(child: heading),
                const SizedBox(width: AppSpace.md),
                Flexible(child: actions),
              ]);
            }),
          ),
          const SizedBox(height: AppSpace.md),
          // ONE case: the courses first, then the books; the band on each spine says which it is
          StudentShelfWall(grand: true, books: [...courses, ...books]),
          const SizedBox(height: AppSpace.lg),
        ]),
      ),
    );
  }
}
