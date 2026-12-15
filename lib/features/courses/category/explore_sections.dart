// lib/features/courses/category/explore_sections.dart — what fits this student, at the top of Explore (D-2090).
//
// ONE call, GET /api/v1/me/explore (back features/courses/explore.py), answers up to three sections, each with
// courses (the GET /courses card) and store books (the store's browse card):
//
//   interests    the categories the student picked (else the ones of the courses they took)
//   grade        the study profile's grade
//   next_grade   the grade after it on the country's ladder (the catalog's order)
//
//   ExploreData          the answer: the sections, and whether the profile is complete (a grade and an interest)
//   ExploreApi           the call; null on any failure (the page then shows the catalogue alone)
//   ExploreSectionsView  plain values in: per section a heading, a sideways strip of course tiles and the books on
//                        the store's shelf (StoreBookShelf)
//   ExploreProfilePrompt the soft "complete your study profile" card (no grade or no interest yet)
//
// The page shows them only with no filter, no subject and no search, in the personal space, signed in.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/category/model.dart';
import 'package:flutter_education_app/features/courses/course_row.dart' show CourseCard;
import 'package:flutter_education_app/features/home/student/models.dart' show CourseModel;
import 'package:flutter_education_app/features/store/store_models.dart';
import 'package:flutter_education_app/features/store/store_shelf.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';

String _name(Object? m) {
  if (m is! Map) return '';
  final ar = '${m['name_ar'] ?? ''}', en = '${m['name_en'] ?? ''}';
  final first = AppConfig.lang == 'ar' ? ar : en;
  return first.isNotEmpty ? first : (AppConfig.lang == 'ar' ? en : ar);
}

/// One section of GET /me/explore.
class ExploreSection {
  const ExploreSection({required this.key, this.label = '', this.courses = const [], this.books = const []});

  factory ExploreSection.fromJson(Map<dynamic, dynamic> j) {
    final cats = j['categories'] is List ? (j['categories'] as List).map(_name).where((n) => n.isNotEmpty) : const <String>[];
    return ExploreSection(
      key: '${j['key'] ?? ''}',
      label: j['grade'] is Map ? _name(j['grade']) : cats.join(AppConfig.lang == 'ar' ? '، ' : ', '),
      courses: [
        if (j['courses'] is List)
          for (final c in j['courses'] as List)
            if (c is Map) CategoryCourseModel.fromJson(c).toCourseModel,
      ],
      books: [
        if (j['items'] is List)
          for (final b in j['items'] as List)
            if (b is Map) StoreItem.fromJson(Map<String, dynamic>.from(b)),
      ],
    );
  }

  /// interests | grade | next_grade.
  final String key;

  /// The grade's name, or the interests' names.
  final String label;
  final List<CourseModel> courses;
  final List<StoreItem> books;

  String get title => switch (key) {
        'interests' => 'p5x_sec_interests'.tr,
        'grade' => 'p5x_sec_grade'.tr,
        'next_grade' => 'p5x_sec_next'.tr,
        _ => label,
      };

  bool get isEmpty => courses.isEmpty && books.isEmpty;
}

/// GET /me/explore's answer.
class ExploreData {
  const ExploreData({this.sections = const [], this.complete = false});

  factory ExploreData.fromJson(Map<dynamic, dynamic> j) {
    final p = j['profile'] is Map ? j['profile'] as Map : const {};
    return ExploreData(
      sections: [
        if (j['sections'] is List)
          for (final s in (j['sections'] as List).whereType<Map>().map(ExploreSection.fromJson))
            if (!s.isEmpty) s,
      ],
      complete: p['complete'] == true,
    );
  }

  final List<ExploreSection> sections;

  /// A grade and at least one interest are known; else the page shows [ExploreProfilePrompt].
  final bool complete;
}

class ExploreApi {
  ExploreApi({ApiClient? api}) : _api = api ?? ApiClient();
  final ApiClient _api;

  /// The sections, or null when the call failed (the page shows the catalogue alone, never an error).
  Future<ExploreData?> load() async {
    try {
      final r = await _api.get('/api/v1/me/explore');
      return r is Map ? ExploreData.fromJson(r) : null;
    } catch (_) {
      return null;
    }
  }
}

/// The sections (plain values). [onCourse] opens a course; a book opens the store's way (openStoreShelfBook).
class ExploreSectionsView extends StatelessWidget {
  const ExploreSectionsView({super.key, required this.sections, required this.onCourse, this.side = AppSpace.md});

  final List<ExploreSection> sections;
  final ValueChanged<CourseModel> onCourse;

  /// The page's side margin (the strips run to the edge, their first card starts at it).
  final double side;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < sections.length; i++)
          Padding(
            key: ValueKey('explore.section.${sections[i].key}'),
            padding: EdgeInsets.only(top: i == 0 ? 0 : AppSpace.sectionHead.top),
            child: _Section(section: sections[i], side: side, onCourse: onCourse),
          ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.section, required this.side, required this.onCourse});

  final ExploreSection section;
  final double side;
  final ValueChanged<CourseModel> onCourse;

  /// From this width the courses and the books share one row.
  static const double sideBySideFrom = AppDashSize.courseTile * 4;

  Widget _books(BuildContext context) => ParentComponent(
        featureKey: 'student_tab_store',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: side),
            child: Text('p5x_books'.tr, style: AppType.label(context).copyWith(color: context.colors.textMedium)),
          ),
          const SizedBox(height: AppSpace.xs),
          StoreBookShelf(
            books: [for (final b in section.books) StoreShelfBook.fromItem(b)],
            onOpen: (b) => openStoreShelfBook(context, b),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final s = section;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Padding(
        padding: EdgeInsets.symmetric(horizontal: side),
        child: AppSection(
          title: s.title,
          subtitle: s.label.isEmpty ? null : s.label,
          spaceAbove: false,
          child: const SizedBox.shrink(),
        ),
      ),
      LayoutBuilder(builder: (context, box) {
        final strip = s.courses.isEmpty ? null : _CourseStrip(courses: s.courses, side: side, onCourse: onCourse);
        final shelf = s.books.isEmpty ? null : _books(context);
        // a wide page: the courses on the start, the books beside them (no half-empty rows); a phone stacks them
        if (box.maxWidth >= sideBySideFrom && strip != null && shelf != null) {
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 3, child: strip),
            Expanded(flex: 2, child: shelf),
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          ?strip,
          if (strip != null && shelf != null) const SizedBox(height: AppSpace.md),
          ?shelf,
        ]);
      }),
    ]);
  }
}

/// The section's courses as tiles in one sideways row (a second tile always peeks in on a phone).
class _CourseStrip extends StatelessWidget {
  const _CourseStrip({required this.courses, required this.side, required this.onCourse});

  final List<CourseModel> courses;
  final double side;
  final ValueChanged<CourseModel> onCourse;

  @override
  Widget build(BuildContext context) {
    const w = AppDashSize.courseTile;
    final h = CourseCard.cellHeight(context, w);
    return SizedBox(
      height: h,
      child: AppHScroll(
        padding: EdgeInsets.zero,
        thumbVisibility: false,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: side),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < courses.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpace.md),
              SizedBox(
                width: w,
                height: h,
                child: CourseCard(
                  key: ValueKey('explore.course.${courses[i].id}'),
                  course: courses[i],
                  pageName: 'explore-recommended',
                  isTeacher: false,
                  onTap: onCourse,
                ),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

/// The soft prompt for a student whose grade or interests are not known yet: one line and a button to the study
/// profile; never a wall (the catalogue stays under it).
class ExploreProfilePrompt extends StatelessWidget {
  const ExploreProfilePrompt({super.key, required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      key: const ValueKey('explore.prompt'),
      padding: const EdgeInsets.all(AppSpace.md),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.auto_awesome_rounded, size: AppIconSize.md, color: c.primary),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('p5x_prompt_title'.tr, style: AppType.row(context).copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: AppSpace.xxs),
            Text('p5x_prompt_body'.tr, style: AppType.meta(context)),
            const SizedBox(height: AppSpace.sm),
            AppButton(
              key: const ValueKey('explore.prompt.open'),
              label: 'p5x_prompt_action'.tr,
              icon: Icons.school_rounded,
              variant: AppButtonVariant.tonal,
              size: AppButtonSize.sm,
              onPressed: onOpen,
            ),
          ]),
        ),
      ]),
    );
  }
}
