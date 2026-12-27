// lib/features/calendar/timetable/teacher_timetable_open.dart — from a block of the timetable to its package: the
// package's page on the teacher's desk, or its form. Both are heavy, so they are loaded on the tap.
library;

import 'package:flutter/widgets.dart';

import 'package:flutter_education_app/core/routing/deferred_screens.dart' show loadDeferredShown;
import 'package:flutter_education_app/features/calendar/timetable/teacher_timetable_models.dart';
import 'package:flutter_education_app/features/courses/packages_desk/package_bookings_page.dart' deferred as package_bookings;
import 'package:flutter_education_app/features/teachers/package_wizard.dart' deferred as package_wizard;
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show TeachersApi;

/// Edits [item]'s package (its times are in the form). True when something was saved.
Future<bool> ttbEditPackage(BuildContext context, TtbItem item) async {
  final id = item.packageId;
  if (id == null) return false;
  final package = await TeachersApi().package(id);
  if (!await loadDeferredShown('package_wizard', package_wizard.loadLibrary) || !context.mounted) return false;
  return await package_wizard.openPackageForm(context, package: package) != null;
}

/// A new package: the form asks which course it is for. True when one was saved.
Future<bool> ttbAddPackage(BuildContext context) async {
  if (!await loadDeferredShown('package_wizard', package_wizard.loadLibrary) || !context.mounted) return false;
  return await package_wizard.openPackageForm(context) != null;
}

/// The package on the teacher's desk: its bookings and its students. An older package with no course has its form only.
Future<bool> ttbOpenPackage(BuildContext context, TtbItem item) async {
  if (item.courseId == null) return ttbEditPackage(context, item);
  if (!await loadDeferredShown('package_bookings', package_bookings.loadLibrary) || !context.mounted) return false;
  await package_bookings.openPackageBookings(context, item.courseId!, packageId: item.packageId, packageTitle: item.packageTitle);
  return true;
}
