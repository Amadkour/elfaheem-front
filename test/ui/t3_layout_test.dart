// Redesign group T3 (teacher: schedule on a phone, public profile, the live room's pieces) on a phone and a wide
// window, ar / en, text 1.3: the day's cards under the week strip, the public page's hero panel and links card.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/calendar/calendar_models.dart';
import 'package:flutter_education_app/features/calendar/teacher_schedule_parts.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_education_app/features/profile/teacher/t3_public_panel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _long = 'عبدالرحمن محمد إبراهيم عبدالعزيز السيد Abdelrahman Mohamed Ibrahim';

void main() {
  setUp(() => AppConfig.lang = 'ar');

  testWidgets('the day as cards: live, coming, ended, a free day', (t) async {
    final now = DateTime.utc(2026, 11, 24, 17);
    CalEvent e(String id, String source, int fromMin, int minutes) => CalEvent(
          id: id,
          source: source,
          title: '$_long $id',
          subtitle: _long,
          start: now.add(Duration(minutes: fromMin)),
          end: now.add(Duration(minutes: fromMin + minutes)),
        );
    for (final events in [
      [e('session:1', 'course_session', -10, 60), e('meeting:2', 'meeting', 60, 45), e('exam:3', 'exam', -120, 30)],
      <CalEvent>[],
    ]) {
      await expectNoLayoutErrors(
        t,
        () => SizedBox(
          height: 600,
          child: T3DayLessons(events: events, nowUtc: now, liveKeys: const {'session:1'}, today: true),
        ),
      );
    }
  });

  testWidgets('coming up: a day head and rows on the time rail', (t) async {
    final now = DateTime.utc(2026, 11, 24, 17);
    CalEvent e(String id, String source, int fromMin, {bool cancelled = false}) => CalEvent(
          id: id,
          source: source,
          title: '$_long $id',
          subtitle: _long,
          start: now.add(Duration(minutes: fromMin)),
          end: now.add(Duration(minutes: fromMin + 60)),
          cancelled: cancelled,
        );
    await expectNoLayoutErrors(
      t,
      () => T2Scope(
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const T3DayHead(label: _long, count: 12, today: true),
            T3RailRow(event: e('meeting:2', 'meeting', 5), joinable: true, onTap: () {}, onJoin: () {}, onCopyLink: () {}),
            T3RailRow(event: e('exam:3', 'exam', 120), onTap: () {}),
            T3RailRow(event: e('slot:4', 'timetable', 240, cancelled: true)),
          ]),
        ),
      ),
    );
  });

  testWidgets('public page: the hero panel and the links card', (t) async {
    await expectNoLayoutErrors(
      t,
      () => T2Scope(
        child: SingleChildScrollView(
          child: Column(children: [
            T3PublicHeroPanel(
              isPublic: true,
              status: _long,
              sections: [for (final k in ['bio', 'stats', 'courses', 'growth', 'reviews']) (k, t3SectionChipLabel(k), k != 'growth')],
              onPublic: (_) {},
              onSection: (_, _) {},
              onEdit: () {},
              onShare: () {},
            ),
            T3PublicLinksCard(link: 'https://alfheemacademy.com/@a.very.long.username.indeed', onDocuments: () {}, onAccount: () {}),
          ]),
        ),
      ),
    );
  });
}
