// lib/features/parent/parent_home_shelf.dart — «مكتبة أبنائي», the parent home's bookcase (parent-shelf).
//
//   ParentHomeShelf     ONE bookcase, one shelf per child: a brass plaque with the child's avatar and name, the
//                       child's active courses as books with their progress (upright or lying, the same switch as the
//                       student and teacher homes: ShelfLayout). At most [ParentHomeShelf.max] shelves on the home;
//                       the knob ("Show all") plays the cabinet doors and opens ParentLibraryPage. A child with no
//                       course: an empty shelf with one calm line.
//   ParentLibraryPage   every child's shelf, each as many rows as its books take
//   parentOpenCourse    a book → the child's page, which opens that course's page once it read the child's profile
//                       (ParentChildPage.openCourseId); a course it does not list leaves the child's page open
// Data: the overview's `children[].books` (GET /parent/overview, no request of its own). Plain values in, callbacks
// out (test/ui/parent_home_shelf_test.dart).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show AppWidthBox;
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/home/student/home_sections.dart';
import 'package:flutter_education_app/features/home/student/library_cabinet_page.dart' show libraryCabinetRoute;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'pa_child_pages.dart' show ParentChildPage;
import 'pa_kit.dart';
import 'parent_overview.dart';

/// How many children's shelves the home shows before the knob.
const int parentShelfMax = 3;

/// The child's page with [courseId]'s page opened on top of it.
void parentOpenCourse(BuildContext context, ParentChildOverview child, int courseId) =>
    paPush<void>(context, ParentChildPage(childId: child.id, openCourseId: courseId));

/// The whole bookcase behind the knob, through the cabinet's doors (nothing under Reduce motion).
void parentOpenLibrary(BuildContext context, List<ParentChildOverview> children) {
  final page = paCarry(context, ParentLibraryPage(children: children));
  Navigator.of(context).push(libraryCabinetRoute(builder: (_) => page));
}

/// The parent home's bookcase (see the file header).
class ParentHomeShelf extends StatelessWidget {
  const ParentHomeShelf({
    super.key,
    required this.children,
    required this.onOpenCourse,
    this.onAll,
    this.max = parentShelfMax,
    this.wrap = false,
    this.horizontal,
  });

  final List<ParentChildOverview> children;
  final void Function(ParentChildOverview child, int courseId) onOpenCourse;

  /// The knob; null = none (the full page).
  final VoidCallback? onAll;

  /// At most this many shelves; null = every child.
  final int? max;
  final bool wrap;

  /// Lying covers; null = the person's choice.
  final bool? horizontal;

  @override
  Widget build(BuildContext context) => StudentLabelledCase(
        key: const ValueKey('pa.shelf'),
        title: 'pa_shelf_title'.tr,
        emptyLine: 'pa_shelf_empty'.tr,
        max: max,
        wrap: wrap,
        onAll: onAll,
        horizontal: horizontal,
        shelves: [
          for (final c in children)
            StudentLabelledShelf(
              id: c.id,
              label: c.name,
              leading: PaKidAvatar(id: c.id, name: c.name, size: StuHome.plaqueAvatar),
              total: c.booksTotal > c.books.length ? c.booksTotal : c.books.length,
              books: [
                for (final b in c.books)
                  StudentShelfBook(
                    title: b.title,
                    percent: b.progress.round(),
                    course: true,
                    imageUrl: b.imageUrl,
                    onOpen: () => onOpenCourse(c, b.courseId),
                  ),
              ],
            ),
        ],
      );
}

/// Every child's shelf (the knob's page), each as many rows as its books take.
class ParentLibraryPage extends StatelessWidget {
  const ParentLibraryPage({super.key, required this.children});

  final List<ParentChildOverview> children;

  @override
  Widget build(BuildContext context) => BasePage(
        key: const ValueKey('pa.library'),
        appBar: ScreenAppBar(title: 'pa_shelf_title'.tr),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.md),
          child: AppWidthBox(
            width: AppWidth.content,
            child: ParentHomeShelf(
              children: children,
              max: null,
              wrap: true,
              onOpenCourse: (c, id) => parentOpenCourse(context, c, id),
            ),
          ),
        ),
      );
}
