// lib/features/teachers/teachers_links.dart — where a teachers / packages notification opens (V5 T3, T5). AppNavigator
// loads this part on demand (a deferred import) and asks it first for these modules:
//
//   teacher_profile  {status}        my teacher card changed state → my teacher profile and packages (TeacherHubPage)
//   teacher_review   {teacher_id}    a card waits for review (admins, super admins) → the review queue
//   package_review   {id, status}    an admin who reviews packages → the package review queue on that package; the package's teacher →
//                                    my packages dashboard with that package open in the editor (V5 T4: its review
//                                    banner, "Edit and resubmit")
//   teacher_center   a teacher and a centre (W32): an admin → the requests to join, the teacher → my centres
//
// The server's notification target answers no module for these types, so the app maps the notification's type.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/teachers/centers/center_links_admin.dart' show CenterLinksAdminPage;
import 'package:flutter_education_app/features/teachers/centers/centers_api.dart' show teachCentersOff;
import 'package:flutter_education_app/features/teachers/centers/centers_page.dart' show TeacherCentersPage;
import 'package:flutter_education_app/features/teachers/package_review_admin.dart' show PackageReviewQueuePage;
import 'package:flutter_education_app/features/teachers/teacher_dashboard.dart' show TeacherDashboardPage;
import 'package:flutter_education_app/features/teachers/teacher_onboarding.dart' show TeacherHubPage;
import 'package:flutter_education_app/features/teachers/teacher_review_admin.dart' show TeacherReviewPage;

/// The teachers modules this part opens.
const Set<String> kTeachersLinkModules = {'teacher_profile', 'teacher_review', 'package_review', 'teacher_center'};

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
      if (admin) {
        await nav.push(MaterialPageRoute<void>(
            settings: const RouteSettings(name: '/admin/packages/review'), builder: (_) => PackageReviewQueuePage(openId: targetId)));
      } else {
        await nav.push(MaterialPageRoute<void>(
            settings: const RouteSettings(name: '/teacher/dashboard'), builder: (_) => TeacherDashboardPage(openId: targetId)));
      }
      return true;
    case 'teacher_center':
      if (teachCentersOff() || (!admin && role != 'teacher')) {
        await nav.pushNamed('/notifications');
        return true;
      }
      await nav.push(MaterialPageRoute<void>(
          settings: RouteSettings(name: admin ? '/admin/teachers/center-links' : '/teacher/centers'),
          builder: (_) => admin ? const CenterLinksAdminPage() : const TeacherCentersPage()));
      return true;
  }
  return false;
}
