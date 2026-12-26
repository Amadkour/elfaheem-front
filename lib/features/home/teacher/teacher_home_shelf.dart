// lib/features/home/teacher/teacher_home_shelf.dart — "My library" on the teacher home (teacher home v2).
//
//   TeacherShelfSection    the student home's bookcase (StudentShelfCard) over the /me/home `shelf` block: the top
//                          shelf holds my courses and study subjects (the students at each spine's foot, a "Draft"
//                          ribbon on an unpublished one, "+" → the course form), the bottom shelf my store books (the
//                          sales at the foot, a ribbon while one is not published); the knob opens My courses
//                          (the library itself, D-2470) behind the cabinet's two doors, or TeacherLibraryPage when
//                          that tab is switched off; the head switches upright / lying books (ShelfLayout)
//   teacherShelfCourses()  the shelf's courses as spines (plain values, tested)
//   teacherShelfBooks()    the shelf's books as spines (plain values, tested)
//   TeacherNeedsPanel      the hero's "Needs you" glass panel: the to-do top 3, else the pending counts, else "all
//   TeacherTodayPanel      caught up"; "Today": today's sessions, the running one with "Enter the room" (long-press:
//                          the guest link)
//
// Plain values in, callbacks out: no provider and no request (the home stays ONE call to /me/home).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/home/student/home_hero_panels.dart';
import 'package:flutter_education_app/features/home/student/home_sections.dart' show StudentShelfBook, StudentShelfCard, StudentShelfTone;
import 'package:flutter_education_app/features/home/student/library_cabinet_page.dart' show libraryCabinetRoute, playCabinetDoors;
import 'package:flutter_education_app/features/home/teacher/teacher_home_extra.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_library_page.dart';
import 'package:flutter_education_app/features/courses/course_setup.dart' show courseKindLabel;
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart' show TeacherCourse;
import 'package:flutter_education_app/features/home/teacher/todo/teacher_todo_models.dart' show TodoItem, TodoList;
import 'package:flutter_education_app/features/home/teacher/todo/teacher_todo_widgets.dart' show todoHomeIcon;

/// The kill switch of the teacher's bookcase (off → the course tiles come back).
const kTeacherLibraryFeatureKey = 'teacher_home.library';

/// "١٢٠ طالبًا" in words (the spine's foot shows the short figure, a screen reader says this).
String teacherShelfStudents(int n) => countText(n,
        ar1: 'طالب واحد', ar2: 'طالبين', arFew: '{n} طلاب', arMany: '{n} طالب', en1: '1 student', en: '{n} students')
    .replaceAll('{n}', appDigits('$n'));

/// "٣٤ عملية بيع" in words.
String teacherShelfSales(int n) => countText(n,
        ar1: 'عملية بيع واحدة', ar2: 'عمليتين بيع', arFew: '{n} عمليات بيع', arMany: '{n} عملية بيع', en1: '1 sale', en: '{n} sales')
    .replaceAll('{n}', appDigits('$n'));

String _pick(String ar, String en) => AppConfig.lang == 'ar' ? (ar.isEmpty ? en : ar) : (en.isEmpty ? ar : en);

/// The ribbon of a book that is not on sale yet: draft · in review · hidden; null once published.
String? teacherBookRibbon(String status) => switch (status) {
      'published' => null,
      'draft' => 'status_draft'.tr,
      'pending' => 'th_c1_book_pending'.tr,
      'hidden' => 'th_c1_book_hidden'.tr,
      _ => null,
    };

/// The glyph beside a book's status: a pencil for a draft, an hourglass in review, a closed eye when hidden.
IconData teacherBookStatusIcon(String status) => switch (status) {
      'pending' => Icons.hourglass_top_rounded,
      'hidden' => Icons.visibility_off_rounded,
      _ => Icons.edit_rounded,
    };

/// The type band of a course ([courseKindLabel], the rule My courses uses too). The shelf's rows say only the program
/// kind; [full] = the same course in the home's own course list, when it is there, says how it is taught.
String teacherCourseKind(TeacherShelfCourse x, [TeacherCourse? full]) => full == null
    ? courseKindLabel(programKind: x.programKind, type: x.type)
    : courseKindLabel(
        programKind: x.programKind, type: full.type, deliveryMode: full.setup.deliveryMode, byPackage: full.sellsByPackage);

/// My courses and study subjects as spines: the students at the foot, "Draft" across an unpublished one. Pure but
/// for the language.
List<StudentShelfBook> teacherShelfCourses(TeacherShelf shelf, {required ValueChanged<int> onOpen, List<TeacherCourse> known = const []}) => [
      for (final x in shelf.courses)
        StudentShelfBook(
          title: _pick(x.nameAr, x.nameEn),
          course: true,
          subject: x.isSubject,
          foot: appCompactNumber(x.students),
          footIcon: Icons.people_alt_rounded,
          footLabel: teacherShelfStudents(x.students),
          ribbon: x.published ? null : 'status_draft'.tr,
          kindAtFoot: true,
          kindLabel: teacherCourseKind(x, known.where((c) => c.id == x.id).firstOrNull),
          imageUrl: x.imageUrl.isEmpty ? null : x.imageUrl,
          onOpen: () => onOpen(x.id),
        ),
    ];

/// My store books as spines: the sales at the foot, a ribbon while one is not on sale. Pure but for the language.
List<StudentShelfBook> teacherShelfBooks(TeacherShelf shelf, {required ValueChanged<int> onOpen}) => [
      for (final x in shelf.books)
        StudentShelfBook(
          title: _pick(x.titleAr, x.titleEn),
          foot: appCompactNumber(x.sales),
          footIcon: Icons.shopping_bag_outlined,
          footLabel: teacherShelfSales(x.sales),
          ribbon: teacherBookRibbon(x.status),
          statusTone: x.status == 'hidden' ? StudentShelfTone.muted : StudentShelfTone.warning,
          statusIcon: teacherBookStatusIcon(x.status),
          kindAtFoot: true,
          kindLabel: 'hv2_kind_book'.tr,
          imageUrl: x.coverUrl.isEmpty ? null : x.coverUrl,
          onOpen: () => onOpen(x.id),
        ),
    ];

/// "My library" on the teacher home: the bookcase over the `shelf` block. [onStore] null (the store off, or the
/// store pages switched off) hides the books' "New book" place; [onNewCourse] null hides the "+" place. There is
/// no link to the store here (X5): the book store is a More page.
class TeacherShelfSection extends StatelessWidget {
  const TeacherShelfSection({
    super.key,
    required this.shelf,
    required this.onOpenCourse,
    this.onOpenBook,
    this.onNewCourse,
    this.onNewBook,
    this.onAllCourses,
    this.known = const [],
  });

  final TeacherShelf shelf;

  /// The home's own course list: how each course is taught, for its label.
  final List<TeacherCourse> known;
  final ValueChanged<int> onOpenCourse;
  final ValueChanged<int>? onOpenBook;
  final VoidCallback? onNewCourse, onNewBook;

  /// The knob: My courses, which is the library (D-2470); null (the tab switched off) opens the cabinet instead.
  final VoidCallback? onAllCourses;

  @override
  Widget build(BuildContext context) {
    final courses = teacherShelfCourses(shelf, onOpen: onOpenCourse, known: known);
    final books = teacherShelfBooks(shelf, onOpen: onOpenBook ?? (_) {});
    final newBook = shelf.storeEnabled ? onNewBook : null;
    return StudentShelfCard(
      key: const ValueKey('teacher_home.library'),
      large: true,
      courses: courses,
      books: books,
      total: shelf.coursesTotal + shelf.booksTotal,
      onAdd: onNewCourse,
      onAddBook: newBook,
      addBookLabel: 'th_c1_add_book'.tr,
      addBookHint: 'th_c1_add_book_hint'.tr,
      addLabel: 'th_c1_add_course'.tr,
      addHint: 'th_c1_add_hint'.tr,
      emptyLine: 'th_c1_empty'.tr,
      legend: ['th_c1_legend_courses'.tr, if (shelf.storeEnabled) 'th_c1_legend_books'.tr],
      // the knob opens My courses behind the cabinet's two doors (the doors of the cabinet page it replaced)
      onAll: onAllCourses != null
          ? () {
              playCabinetDoors(context);
              onAllCourses!();
            }
          : () => Navigator.of(context).push(libraryCabinetRoute(
        builder: (_) => TeacherLibraryPage(
          courses: courses,
          books: books,
          coursesTotal: shelf.coursesTotal,
          booksTotal: shelf.booksTotal,
          onNewCourse: onNewCourse,
          onNewBook: newBook,
        ),
      )),
    );
  }
}

/// One of the hero's "Needs you" counts when the automatic to-do list is off (an older server): attendance not
/// taken · grading · material missing · enrollment requests · the payout on its way.
class TeacherNeed {
  const TeacherNeed({required this.icon, required this.label, required this.count, this.value, this.onTap});
  final IconData icon;
  final String label;
  final int count;

  /// Drawn in place of [count] (the payout's sum).
  final String? value;
  final VoidCallback? onTap;
}

/// "Needs you" on the teacher hero: the to-do list's top [max] items (each opens its action), else the pending
/// counts, else "You're all caught up" with what comes next. Every count is drawn here once.
class TeacherNeedsPanel extends StatelessWidget {
  const TeacherNeedsPanel({
    super.key,
    this.todo,
    this.needs = const [],
    this.onOpenTodo,
    this.onSeeAll,
    this.caughtUpLine,
    this.max = 3,
  });

  final TodoList? todo;
  final List<TeacherNeed> needs;
  final ValueChanged<TodoItem>? onOpenTodo;
  final VoidCallback? onSeeAll;
  final String? caughtUpLine;
  final int max;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final items = todo?.items.take(max).toList() ?? const <TodoItem>[];
    final shown = needs.where((x) => x.count > 0).toList();
    final count = todo != null ? todo!.totalCount : shown.fold<int>(0, (a, x) => a + (x.value == null ? x.count : 0));
    Widget glyph(IconData icon) => HeroGlassGlyph(child: Icon(icon, size: StuHome.todoGlyphIcon, color: c.onHero));
    final high = todo?.highCount ?? 0;
    return HeroGlassPanel(
      key: const ValueKey('teacher_home.needs'),
      title: 'home_tasks'.tr,
      count: count,
      linkLabel: count > 0 && onSeeAll != null ? 'show_all'.tr : null,
      onLink: onSeeAll,
      children: [
        if (items.isNotEmpty)
          for (final x in items)
            HeroGlassRow(
              leading: glyph(todoHomeIcon(x.kind)),
              title: x.title,
              sub: [x.courseName ?? '', x.why].map((v) => v.trim()).where((v) => v.isNotEmpty).join(' · '),
              trailing: x.isHigh ? HeroGlassTag(label: 'th_c1_urgent'.tr) : null,
              onTap: onOpenTodo == null ? null : () => onOpenTodo!(x),
            )
        else if (shown.isNotEmpty)
          for (final x in shown)
            HeroGlassRow(
              leading: glyph(x.icon),
              title: x.label,
              trailing: HeroGlassTag(label: x.value ?? appNumber(x.count)),
              trailingMax: AppTouch.min * 3,
              onTap: x.onTap,
            )
        else
          HeroGlassRow(
            leading: glyph(Icons.check_rounded),
            title: 'home_caught_up'.tr,
            sub: caughtUpLine ?? 'home_caught_up_hint'.tr,
          ),
        if (items.isNotEmpty && high > 0 && (todo?.totalCount ?? 0) > items.length)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
            child: Text(
              'th_c1_more_waiting'.tr.replaceAll('{n}', appDigits('${todo!.totalCount - items.length}')),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: StuHomeType.meta(context).copyWith(color: c.onHeroMuted),
            ),
          ),
      ],
    );
  }
}

/// One session of today on the hero's panel (plain values).
class TeacherTodaySlot {
  const TeacherTodaySlot({required this.time, required this.title, this.sub, this.live = false, this.onTap, this.onEnter, this.onGuestLink});
  final String time, title;
  final String? sub;
  final bool live;
  final VoidCallback? onTap, onEnter, onGuestLink;
}

/// "Today" on the teacher hero: one row per session by the clock (the running one tagged Live), then, under it,
/// "Enter the room" as the panel's one strong button (long-press: the guest link). A free day is one line.
class TeacherTodayPanel extends StatelessWidget {
  const TeacherTodayPanel({super.key, required this.slots, this.freeLine, this.onSchedule, this.max = 4});

  final List<TeacherTodaySlot> slots;
  final String? freeLine;
  final VoidCallback? onSchedule;
  final int max;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final live = slots.where((x) => x.live && x.onEnter != null).firstOrNull;
    // the running one first, then the rest by the clock, as many as fit
    final rows = [?live, ...slots.where((x) => x != live)].take(max).toList();
    return HeroGlassPanel(
      key: const ValueKey('teacher_home.today'),
      title: 'home_today'.tr,
      count: slots.length,
      linkLabel: onSchedule == null ? null : 'home_schedule_link'.tr,
      onLink: onSchedule,
      children: [
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
            child: Text(freeLine ?? 'home_no_sessions_today'.tr,
                maxLines: 3, overflow: TextOverflow.ellipsis, style: StuHomeType.meta(context).copyWith(color: c.onHeroMuted)),
          )
        else
          for (final x in rows)
            HeroGlassRow(
              leading: SizedBox(
                width: StuHome.agendaTimeW,
                child: Text(x.time, maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.agendaTime(context).copyWith(color: c.onHero)),
              ),
              title: x.title,
              sub: x.sub,
              trailing: x.live ? HeroGlassTag(label: 'sa_home_tag_live'.tr, live: true) : null,
              onTap: x.onTap,
            ),
        if (live != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs, bottom: AppSpace.xxs),
            child: GestureDetector(
              onLongPress: live.onGuestLink,
              child: AppButton.live(
                key: const ValueKey('teacher_home.enter_room'),
                label: 'home_t_enter_room'.tr,
                icon: Icons.videocam_rounded,
                expand: true,
                onPressed: live.onEnter,
              ),
            ),
          ),
      ],
    );
  }
}
