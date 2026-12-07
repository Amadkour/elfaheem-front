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
  testWidgets('schedule: hero, next card, day head, rows in every state, free day',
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
    Widget next(StuNextAction k, {bool live = false}) => StuNextCard(
          label: live ? 'On now' : 'Next up',
          live: live,
          icon: Icons.videocam_outlined,
          tone: tone,
          title: _long,
          line: _long,
          countdown: 'Starting now ' * 3,
          when: _long,
          actionLabel: _long,
          actionIcon: Icons.play_arrow_rounded,
          kind: k,
          onAction: () {},
          onTap: () {},
        );
    await expectNoLayoutErrors(
      tester,
      () => ListView(children: [
        StuSchHero(date: 'Tuesday 24 November', title: _long, onNew: () {}),
        StuSchHero(date: 'Tuesday 24 November', title: _long, onNew: () {}, bare: true),
        next(StuNextAction.join, live: true),
        next(StuNextAction.primary),
        next(StuNextAction.calm),
        StuDayHead(label: 'Tomorrow', date: _long, count: '12 appointments', today: true),
        for (final s in StuSchState.values) row(s),
        StuSchRow(
          time: '10:30 PM',
          length: '50 min',
          title: _long,
          kind: 'Class',
          kindTone: tone,
          bar: Colors.teal,
          icon: Icons.videocam_outlined,
          line: _long,
          action: _long,
          actionIcon: Icons.play_arrow_rounded,
          onAction: () {},
          onTap: () {},
        ),
        StuFreeDay(text: _long),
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
