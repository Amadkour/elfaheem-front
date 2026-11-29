// Review renders of the folding head (D-1900) on the student home: open, half folded and folded, 390x844 and
// 1360x900. Not a CI suite.
//
//   flutter test test/visual/redesign/fold/fold_head_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/design/app_fold_head.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/chrome_button.dart' show ChromeIconButton;
import 'package:flutter_education_app/features/home/student/home_hero.dart';
import 'package:flutter_education_app/features/home/student/home_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import '../kit_golden_harness.dart';

late StorageService _storage;
final _now = DateTime.utc(2026, 11, 25, 16, 42);

bool get _ar => AppConfig.lang == 'ar';

MeHome _home() => MeHome.fromJson({
      'courses_progress': [
        {
          'course_id': 1,
          'name_ar': 'الرياضيات',
          'name_en': 'Mathematics',
          'progress': 38,
          'next_lecture': {'id': 11, 'name': _ar ? 'الدوال الأسية' : 'Exponential functions'},
        },
        {
          'course_id': 2,
          'name_ar': 'الفيزياء',
          'name_en': 'Physics',
          'progress': 64,
          'next_lecture': {'id': 21, 'name': _ar ? 'قوانين نيوتن' : "Newton's laws"},
        },
        {
          'course_id': 3,
          'name_ar': 'الإنجليزي من الصفر',
          'name_en': 'English from zero',
          'progress': 81,
          'next_lecture': {'id': 31, 'name': 'Unit 4: Daily routines'},
        },
        {'course_id': 4, 'name_ar': 'القدرات: القسم الكمي', 'name_en': 'Qudurat: quantitative', 'progress': 100},
      ],
    });

List<MeLiveRoom> _live() => [
      MeLiveRoom.fromJson({
        'id': 7,
        'kind': 'session',
        'title': _ar ? 'الرياضيات: الدوال الأسية' : 'Maths: exponential functions',
        'course_id': 1,
        'host': {'id': 9, 'name': _ar ? 'أ. ماجد الشهري' : 'Mr. Majed Al-Shehri'},
        'live_started_at': '2026-11-25T16:30:00',
      })!,
    ];

Widget _icon(IconData i, [int badge = 0]) => ChromeIconButton(icon: i, label: 'x', badge: badge, onTap: () {});

// the shell around the page: a sidebar at the start (wide) or the phone bar under it, both the same green field
Widget _page() => Builder(builder: (context) {
      final phone = MediaQuery.sizeOf(context).width < 700;
      final c = context.colors;
      Widget navIcon(IconData i, String label, {bool on = false}) => Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(i, color: on ? c.onHero : c.onHeroMuted),
              Text(label, style: AppType.meta(context).copyWith(color: on ? c.onHero : c.onHeroMuted)),
            ]),
          );
      if (phone) {
        return AppFieldScope(
          child: Column(children: [
            Expanded(child: Stack(children: [Positioned.fill(child: _head(joinStart: false)), const Positioned(left: 0, right: 0, bottom: 0, child: AppFieldEars())])),
            AppFieldPaint(
              child: SizedBox(
                height: 72,
                child: Row(children: [
                  navIcon(Icons.home_rounded, 'الرئيسية', on: true),
                  navIcon(Icons.menu_book_rounded, 'دوراتي'),
                  navIcon(Icons.calendar_month_rounded, 'جدولي'),
                  navIcon(Icons.sports_esports_rounded, 'العب'),
                  navIcon(Icons.person_rounded, 'حسابي'),
                ]),
              ),
            ),
          ]),
        );
      }
      return AppFieldScope(
        child: Row(children: [
          AppFieldPaint(
            child: SizedBox(
              width: 248,
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.md),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('NextBrain', style: AppType.section(context).copyWith(color: c.onHero)),
                  const SizedBox(height: AppSpace.lg),
                  for (final t in ['الرئيسية', 'كورساتي', 'جدولي', 'المتجر', 'الألعاب', 'حسابي'])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                      child: Text(t, style: AppType.label(context).copyWith(color: c.onHero)),
                    ),
                ]),
              ),
            ),
          ),
          Expanded(child: _head(joinStart: true)),
        ]),
      );
    });

Widget _head({required bool joinStart}) {
  final h = _home();
  final name = _ar ? 'فيصل' : 'Faisal';
  return AppAreaScope(
    area: AppArea.home,
    child: AppFoldHead(
      joinStart: joinStart,
      maxWidth: 1440,
      bottomGap: 900,
      hero: StudentHomeHero(
        name: name,
        home: h,
        now: _now,
        surface: false,
        line: studentHeroLine(live: _live(), featured: h.coursesProgress.first),
        daySummary: _ar ? 'بعدها اختبار الدوال، يقفل ٩ المساء' : 'Then the functions quiz, it closes at 9 pm',
      ),
      body: StudentHomeBody(data: StudentHomeData(home: h, now: _now, liveNow: _live()), onTab: (_) {}),
      toolbar: (context, fold) {
        final kicker = studentGreetingKicker(name, _now);
        if (MediaQuery.sizeOf(context).width < 700) {
          return Padding(
            padding: const EdgeInsetsDirectional.only(start: AppSpace.md, end: AppSpace.xs),
            child: Row(children: [
              Image.asset('assets/images/logo_mark_on_dark.png', width: AppIconSize.xl, height: AppIconSize.xl),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: AppFoldTitle(open: _ar ? 'الرئيسية' : 'Home', folded: kicker, fold: fold)),
              _icon(Icons.chat_bubble_outline_rounded, 2),
              _icon(Icons.notifications_none_rounded, 5),
            ]),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
          child: Row(children: [
            Expanded(flex: 3, child: AppFoldTitle(open: _ar ? 'الرئيسية' : 'Home', folded: kicker, fold: fold)),
            const Spacer(flex: 2),
            _icon(Icons.refresh_rounded),
            _icon(Icons.calendar_today_rounded),
            _icon(Icons.forum_outlined, 2),
            _icon(Icons.auto_awesome_rounded),
            _icon(Icons.notifications_none_rounded, 5),
            _icon(Icons.fullscreen_rounded),
          ]),
        );
      },
    ),
  );
}

Future<void> Function(WidgetTester) _scrollTo(double y) => (tester) async {
      final s = tester.state<ScrollableState>(find.byType(Scrollable).first);
      s.position.jumpTo(y);
    };

void main() {
  setUpAll(() async => _storage = await kitGoldenSetUp());

  for (final (tag, y) in [('open', 0.0), ('half', 110.0), ('folded', 360.0)]) {
    testWidgets('fold head $tag', (tester) async {
      await kitRender(tester, 'fold_$tag', _page,
          storage: _storage, modes: const [false], langs: const ['ar'], grow: false, act: _scrollTo(y));
    });
  }
}
