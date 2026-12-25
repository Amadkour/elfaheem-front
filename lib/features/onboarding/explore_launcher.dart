// "Show courses": guest mode, the guest home, and the course explorer on top of it (Back leads to the home).
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/features/courses/category/categories_screen.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_profile_hub.dart' show CoursePageLoader;
import 'package:flutter_education_app/features/courses/student/details/course_detail_screen.dart';
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show CourseModel;

/// Starts guest mode, lands on `/dashboard` and pushes the explorer for [categoryId] (a level, else a subject; null =
/// every course) filtered by [mode] ('any' | 'online' | 'center') and the join flow's [filters] (CONTRACT §4).
void openGuestExplore(NavigatorState nav, {int? categoryId, String mode = 'any', Map<String, dynamic>? filters}) {
  GuestState.instance.start();
  nav.pushNamedAndRemoveUntil('/dashboard', (r) => false);
  openExplorer(nav, categoryId: categoryId, mode: mode, filters: filters);
}

/// The explorer over whatever is on screen (a signed-in person's home too).
void openExplorer(NavigatorState nav, {int? categoryId, String mode = 'any', Map<String, dynamic>? filters}) {
  nav.push(MaterialPageRoute<void>(
    settings: const RouteSettings(name: '/explore-result'),
    builder: (_) => CategoriesScreen(selectedId: categoryId?.toString(), mode: mode, filters: filters),
  ));
}

/// One course from the landing website (`/explore?course=`), always as a student sees it: a guest gets guest mode and
/// the course's student page (booking asks for a sign-in and comes back to this course's checkout, D-1324); a signed-in
/// student their course page; anyone else (a teacher, an admin) the same student page, never the course's settings.
void openLandingCourse(NavigatorState nav, int courseId, {required bool signedIn, required bool student, String? home}) {
  if (!signedIn) GuestState.instance.start();
  nav.pushNamedAndRemoveUntil(signedIn ? (home ?? '/dashboard') : '/dashboard', (r) => false);
  nav.push(MaterialPageRoute<void>(
    settings: RouteSettings(name: '/courses/$courseId'),
    builder: (_) => student
        ? CoursePageLoader(courseId: courseId)
        : CourseDetailScreen(course: CourseModel.fromJson({'id': courseId})),
  ));
}
