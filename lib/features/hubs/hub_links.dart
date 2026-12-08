// lib/features/hubs/hub_links.dart — where a hubs notification opens (AppNavigator loads this part on demand). The tabs
// (`quran`, `nahw`, `games`) are AppNavigator's own; here is only what opens a page.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/admin/content/question_reports_page.dart';
import 'package:flutter_education_app/features/hubs/admin_content.dart' show contentManagerOff;

/// The hidden-question queue opened on one reported question ([id] = ReportedQuestion.id).
Widget? questionReportPage(int id) => QuestionReportsPage(openId: id);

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
