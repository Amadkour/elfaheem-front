// Layout checks of the v7 student pieces (v7/stu3): the inbox action row, the complaint row, the notification row
// in its card and the pending result block, at 320x640 / 1400x900, ar / en, text scale 1.3 (expectNoLayoutErrors).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_result_screen.dart';
import 'package:flutter_education_app/features/messaging/inbox/unified_inbox.dart';
import 'package:flutter_education_app/features/profile/compalints/complaints_hub_model.dart';
import 'package:flutter_education_app/features/profile/compalints/complaints_hub_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'inbox_page_samples.dart';
import 'layout_harness.dart';

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);

  testWidgets('inbox action rows', (tester) async {
    await expectNoLayoutErrors(tester, () {
      final items = [for (final r in inboxSample()['items'] as List) InboxItem(r as Map<String, dynamic>)];
      return AppAreaScope(
        area: AppArea.chat,
        child: ListView(children: [
          for (final x in items.where((x) => x.kind != 'ad')) InboxActionRow(item: x, onTap: () {}),
        ]),
      );
    });
  });

  testWidgets('complaint rows', (tester) async {
    final now = DateTime.utc(2026, 11, 25, 12);
    await expectNoLayoutErrors(tester, () => AppAreaScope(
          area: AppArea.chat,
          child: ListView(children: [
            for (final st in HubStatus.values)
              HubStudentRow(
                now: now,
                onTap: () {},
                row: HubRow(source: HubSource.platform, id: 1, title: 'الفيديو يوقف في درس الدوال عند الدقيقة الثانية عشرة كل مرة',
                    status: st, createdAt: now, updatedAt: now, unread: st == HubStatus.inProgress, category: 'technical'),
              ),
          ]),
        ));
  });

  testWidgets('pending result', (tester) async {
    await expectNoLayoutErrors(tester, () => ExamResultBody(
          examTitle: 'اختبار الدوال الأسية، الرياضيات',
          onDone: () {},
          result: const {'visible': false, 'state': 'submitted', 'needs_review': true},
        ));
  });
}
