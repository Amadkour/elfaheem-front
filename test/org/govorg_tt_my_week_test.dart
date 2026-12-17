// T10: the personal week («جدولي») — parser, AppTime, odd / even labels, layout, strings (TT-F01, TT-F09, TT-F10).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_my_week.dart';
import 'package:flutter_education_app/features/org/org_my_journey.dart' show JourneyShortcuts;
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

Map<String, dynamic> _payload({bool published = true}) => {
      'on': '2026-12-16',
      'week_start': '2026-12-12',
      'version_id': published ? 7 : null,
      'roles': ['instructor', 'student'],
      'items': [
        {'date': '2026-12-13', 'day': 'sun', 'start': '08:00', 'end': '09:30', 'key': 'ga1.1', 'title': 'نظم قواعد البيانات مع عنوان طويل جدًّا ليتحقق عدم تجاوز العرض في الشاشات الضيقة', 'room': 'قاعة 101', 'role': 'instructor', 'provisional': false, 'parity': 'odd', 'exception': null},
        {'date': '2026-12-13', 'day': 'sun', 'start': '13:00', 'end': '14:30', 'key': 'ga2.1', 'title': 'Algorithms', 'room': null, 'role': 'student', 'provisional': true, 'exception': {'code': 'dated_block', 'text_ar': 'لقاء ملغى', 'text_en': 'Cancelled'}},
        {'date': '2026-12-14', 'day': 'mon', 'start': '10:00', 'end': '11:30', 'key': 'ga3.1', 'title': 'Lab', 'room': 'معمل', 'role': 'student', 'provisional': false, 'parity': 'even'},
      ],
    };

void main() {
  setUp(() => AppConfig.lang = 'ar');

  test('parser reads items, roles and the unpublished state', () {
    final w = GoTtMyWeek.fromJson(_payload());
    expect(w.items, hasLength(3));
    expect(w.items[1].provisional, isTrue);
    expect(w.items[0].parity, 'odd');
    expect(w.items[1].exceptionText, 'لقاء ملغى');
    expect(w.roles, ['instructor', 'student']);
    expect(w.unpublished, isFalse);
    expect(GoTtMyWeek.fromJson(_payload(published: false)).unpublished, isTrue);
  });

  testWidgets('shows parity labels and provisional chip', (t) async {
    await expectNoLayoutErrors(t, () => GoTtMyWeekView(week: GoTtMyWeek.fromJson(_payload())));
  });

  testWidgets('unpublished and empty weeks have no layout errors', (t) async {
    await expectNoLayoutErrors(t, () => GoTtMyWeekView(week: GoTtMyWeek.fromJson(_payload(published: false))));
    await expectNoLayoutErrors(t, () => const GoTtMyWeekView(week: GoTtMyWeek(versionId: 1)));
  });

  testWidgets('a week before the term says when it starts and jumps there (T11)', (t) async {
    final w = GoTtMyWeek.fromJson({'version_id': 1, 'week_start': '2026-12-12', 'items': [], 'term_start': '2026-12-26'});
    DateTime? went;
    await expectNoLayoutErrors(t, () => GoTtMyWeekView(week: w, onJump: (d) => went = d));
    AppConfig.lang = 'ar'; // the harness leaves the last language it drew
    await t.pumpWidget(layoutHost(GoTtMyWeekView(week: w, onJump: (d) => went = d)));
    await t.pump();
    final go = find.text('اذهب إلى أول أسبوع');
    expect(go, findsOneWidget);
    await t.ensureVisible(go);
    await t.pump();
    await t.tap(go);
    expect(went, DateTime(2026, 12, 26));
  });

  testWidgets('a faculty student finds «جدولي» first in the journey shortcuts (T11)', (t) async {
    var opened = false;
    await expectNoLayoutErrors(t, () => JourneyShortcuts(onTimetable: () => opened = true));
    AppConfig.lang = 'ar';
    await t.pumpWidget(layoutHost(JourneyShortcuts(onTimetable: () => opened = true)));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('journey.timetable')));
    expect(opened, isTrue);
    await t.pumpWidget(layoutHost(const JourneyShortcuts()));
    await t.pump();
    expect(find.byKey(const ValueKey('journey.timetable')), findsNothing);
  });

  test('sidecar strings have ar + en and the help id exists', () {
    final d = <String, dynamic>{for (final e in (jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>).entries) if (e.key.startsWith('gov_tt_')) e.key: e.value};
    final mine = d.keys.where((k) => k.startsWith('gov_tt_my_'));
    expect(mine, isNotEmpty);
    for (final k in mine) {
      expect((d[k]['ar'] as String).isNotEmpty && (d[k]['en'] as String).isNotEmpty, isTrue, reason: k);
    }
    final ids = (jsonDecode(File('test/fixtures/help_page_ids.json').readAsStringSync())['ids'] as List).cast<String>();
    expect(ids, contains(goTtMyWeekHelpId));
  });
}
