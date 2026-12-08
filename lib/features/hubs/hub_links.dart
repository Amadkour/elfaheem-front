// lib/features/hubs/hub_links.dart — where a hubs notification opens (AppNavigator loads this part on demand). The tabs
// (`quran`, `nahw`, `games`) are AppNavigator's own; here is only what opens a page.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/hubs/admin_content.dart' show contentManagerOff;

/// The content manager opened on one reported question ([id] = ReportedQuestion.id). U7 FILLS THIS IN with its page
/// (`ContentManagerPage(openReport: id)`); while it answers null the tap lands on the notifications list.
Widget? questionReportPage(int id) => null;

/// `question_report`: admins only, everyone else (and a link without its report) → the notifications list.
Future<void> openQuestionReport(NavigatorState nav, int? id, {String? role}) async {
  final admin = const {'admin', 'super-admin', 'developer'}.contains(role);
  final page = id == null || !admin || contentManagerOff() ? null : questionReportPage(id);
  if (page == null) {
    await nav.pushNamed('/notifications');
    return;
  }
  await nav.push(MaterialPageRoute<void>(settings: RouteSettings(name: '/admin/content/reports/$id'), builder: (_) => page));
}
