// lib/features/profile/course_book_shelf.dart — "My course books" on the student's own profile (V5 B3): the courses
// the student studies, in the home's full bookcase (home_sections.dart's StudentShelfWall: the same wood and spines,
// as many shelves as the books take; the owner, 2026-12-09: the whole library, not one plank),
// newest touched first. ONE request, GET /me/course-bookmarks (kept for the app's run, CourseBookmarksStore: the kept answer is drawn
// first and asked again each time the profile opens); nothing
// is drawn while loading, on a failure, with no course, or with `course.book` off. A book opens its course page.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/course_space/course_bookmark_api.dart' show courseBookOff;
import 'package:flutter_education_app/features/engagement/engagement_api.dart';
import 'package:flutter_education_app/features/home/student/home_sections.dart' show StudentShelfBook, StudentShelfWall;

/// How many books the shelf asks for.
const kProfileShelfLimit = 12;

class ProfileCourseBookShelf extends StatefulWidget {
  const ProfileCourseBookShelf({super.key, this.padding = EdgeInsets.zero, this.onOpen});

  final EdgeInsetsGeometry padding;

  /// Replaces opening the course page (tests).
  final void Function(BuildContext context, int courseId)? onOpen;

  @override
  State<ProfileCourseBookShelf> createState() => _ProfileCourseBookShelfState();
}

class _ProfileCourseBookShelfState extends State<ProfileCourseBookShelf> {
  List<CourseShelfItem> _items = const [];

  @override
  void initState() {
    super.initState();
    final store = CourseBookmarksStore.instance;
    // the answer in hand is drawn at once, then asked again: the profile opens after lessons that moved the bookmarks
    _items = store.cached(kProfileShelfLimit) ?? const [];
    store.load(limit: kProfileShelfLimit, force: true).then((v) {
      if (mounted) setState(() => _items = v);
    });
  }

  void _open(int id) => widget.onOpen != null
      ? widget.onOpen!(context, id)
      : Navigator.of(context).pushNamed('/course-profile', arguments: id);

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty || courseBookOff()) return const SizedBox.shrink();
    return Padding(padding: widget.padding, child: ProfileBookShelfCard(items: _items, onOpen: _open));
  }
}

/// The card (plain values): a head with the count and the shelf.
class ProfileBookShelfCard extends StatelessWidget {
  const ProfileBookShelfCard({super.key, required this.items, this.onOpen});

  final List<CourseShelfItem> items;
  final ValueChanged<int>? onOpen;

  @override
  Widget build(BuildContext context) {
    final n = items.length;
    return AppSectionCard(
      key: const ValueKey('v5.book.shelf'),
      title: 'v5_book_shelf_title'.tr,
      subtitle: countText(n,
          ar1: 'كتاب دورة واحد',
          ar2: 'كتابا دورتين',
          arFew: '$n كتب دورات',
          arMany: '$n كتاب دورة',
          en1: '1 course book',
          en: '$n course books'),
      child: StudentShelfWall(
        books: [
          for (final it in items)
            StudentShelfBook(title: it.title, percent: it.percent, course: true, onOpen: () => onOpen?.call(it.courseId)),
        ],
      ),
    );
  }
}
