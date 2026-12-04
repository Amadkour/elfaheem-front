// The student pages of the v7 redesign pass (Stu2Schedule list, Stu1Comm chat): their plain-value pieces at 320x640
// and 1400x900, Arabic and English, text x1.3 (layout_harness.dart).
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/kit_palette.dart' show KitTone;
import 'package:flutter_education_app/features/calendar/student_schedule_parts.dart';
import 'package:flutter_education_app/features/messaging/chat/chat_page.dart' show ScChatHero;
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _long = 'مراجعة شاملة لمقرر هياكل البيانات والخوارزميات المتقدمة Full review of Advanced Data Structures';

void main() {
  testWidgets('schedule: hero (live and calm), week strip, day head, rows in every state, free day, invitation',
      (tester) async {
    const tone = KitTone(Colors.teal, Colors.white, Colors.black);
    Widget row(StuSchState s) => StuSchRow(
          time: '10:30 PM',
          length: '50 min',
          title: _long,
          kind: 'Class',
          kindTone: tone,
          bar: Colors.teal,
          icon: Icons.videocam_outlined,
          line: _long,
          state: s,
          onTap: () {},
          onJoin: () {},
        );
    final today = DateTime(2026, 11, 24);
    await expectNoLayoutErrors(
      tester,
      () => ListView(children: [
        StuSchHero(date: 'Tuesday 24 November', calendar: false, onTab: (_) {}, liveName: _long, afterLine: _long, onJoin: () {}, onNew: () {}),
        StuSchHero(date: 'Tuesday 24 November', calendar: true, onTab: (_) {}, nextTitle: _long, nextAt: 'Thu 9:00 PM', onNew: () {}),
        StuWeekStrip(
          days: [for (var i = 0; i < 7; i++) DateTime(2026, 11, 21 + i)],
          today: today,
          dotOf: (d) => d.day.isEven ? Colors.pink : null,
          onPick: (_) {},
        ),
        StuDayHead(label: 'Tomorrow', date: _long),
        for (final s in StuSchState.values) row(s),
        const StuFreeDay(),
        StuInviteCard(count: 12, title: _long, from: _long, when: _long, onOpen: () {}),
      ]),
    );
  });

  testWidgets('chat: the student hero, nothing new and three new', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => ListView(children: [
        ScChatHero(unread: 0, onNewChat: () {}),
        ScChatHero(unread: 3, onNewChat: () {}),
      ]),
    );
  });
}
