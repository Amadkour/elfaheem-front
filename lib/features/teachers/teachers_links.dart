// lib/features/teachers/teachers_links.dart — where a teachers / packages notification opens (V5 T3, T5). AppNavigator
// loads this part on demand (a deferred import) and asks it first for these modules:
//
//   teacher_profile  {status}        my teacher card changed state → my teacher profile and packages (TeacherHubPage)
//   teacher_review   {teacher_id}    a card waits for review (admins, super admins) → the review queue
//   package_review   {id, status}    super admin → the package review queue on that package; the package's teacher →
//                                    that package (else my teacher profile and packages)
//
// The server's notification target answers no module for these types, so the app maps the notification's type.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/teachers/package_review_admin.dart' show PackageReviewQueuePage;
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart' show PackagePage;
import 'package:flutter_education_app/features/teachers/teacher_onboarding.dart' show TeacherHubPage;
import 'package:flutter_education_app/features/teachers/teacher_review_admin.dart' show TeacherReviewPage;

/// The teachers modules this part opens.
const Set<String> kTeachersLinkModules = {'teacher_profile', 'teacher_review', 'package_review'};

/// Opens [module] on [nav]; false when it is not one of [kTeachersLinkModules] (the caller routes it).
Future<bool> openTeachersModule(NavigatorState nav, String? module, {int? targetId, String? role}) async {
  final admin = const {'admin', 'super-admin', 'developer'}.contains(role);
  switch (module) {
    case 'teacher_profile':
      await nav.push(MaterialPageRoute<void>(settings: const RouteSettings(name: '/teacher/profile'), builder: (_) => const TeacherHubPage()));
      return true;
    case 'teacher_review':
      if (!admin) {
        await nav.pushNamed('/notifications');
        return true;
      }
      await nav.push(MaterialPageRoute<void>(settings: const RouteSettings(name: '/admin/teachers'), builder: (_) => const TeacherReviewPage()));
      return true;
    case 'package_review':
      if (role == 'super-admin') {
        await nav.push(MaterialPageRoute<void>(
            settings: const RouteSettings(name: '/admin/packages/review'), builder: (_) => PackageReviewQueuePage(openId: targetId)));
      } else if (targetId != null) {
        await nav.push(MaterialPageRoute<void>(
            settings: RouteSettings(name: '/packages/$targetId'), builder: (_) => PackagePage(packageId: targetId)));
      } else {
        await nav.push(MaterialPageRoute<void>(settings: const RouteSettings(name: '/teacher/profile'), builder: (_) => const TeacherHubPage()));
      }
      return true;
  }
  return false;
}
