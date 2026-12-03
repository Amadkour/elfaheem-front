// D-1936: an idle page draws no frames. A decorative loop that repaints every frame keeps a phone's main thread busy
// and makes taps wait ("I press many times until it opens"). Each role's home (on a phone, over FakeApi; the teacher's
// also on a desktop for the shell's sidebar) and the course page are opened, given time to settle, and then must
// schedule no frame for 3 s. A loop that has to run on one of them goes in [_allowed] with the reason; a failure
// names where each running ticker was started.
import 'package:flutter/foundation.dart' show DiagnosticsStackTrace;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_education_app/features/admin/admin_dashboard_screen.dart';
import 'package:flutter_education_app/features/courses/course_space/course_space.dart';
import 'package:flutter_education_app/features/home/student/dashboard/dashboard_screen.dart';
import 'package:flutter_education_app/features/home/teacher/dashboard/teacher_dashboard_screen.dart';
import 'package:flutter_education_app/features/org/org_dashboard_screen.dart';
import 'package:flutter_education_app/features/org/org_member_dashboard.dart';
import 'package:flutter_education_app/features/parent/parent_dashboard_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'home_requests_harness.dart';

/// `<role>@<phone|desktop>` → why a frame may still be scheduled once it settled.
const Map<String, String> _allowed = {
  'org-admin@phone': "a data table's loading shimmer (DlShimmer): FakeApi's fallback `{}` leaves one of the org "
      'home lists loading for ever; a real answer ends it. Remove once the org-admin routes are faked in full.',
};

/// Where each transient frame callback (a running ticker) was registered: the app's own frames of each stack.
String _tickerOwners() {
  final stacks = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (d) {
    for (final n in d.informationCollector?.call() ?? const <DiagnosticsNode>[]) {
      if (n is! DiagnosticsStackTrace) continue;
      final lines = n.toStringDeep().split('\n').where((l) => l.trim().isNotEmpty).toList();
      final own = lines.where((l) => l.contains('package:flutter_education_app/')).take(4);
      stacks.add((own.isNotEmpty ? own : lines.take(12)).join('\n'));
    }
  };
  try {
    SchedulerBinding.instance.debugAssertNoTransientCallbacks('idle frames');
  } finally {
    FlutterError.onError = previous;
  }
  return stacks.isEmpty ? '(no running ticker: a timer or a listener keeps asking for frames)' : stacks.join('\n---\n');
}

/// Lets [tester]'s page settle (entrances, first loads), then fails when a frame is scheduled during 3 s.
Future<void> _expectIdle(WidgetTester tester, String name) async {
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  var busy = 0;
  String? owners;
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    final b = SchedulerBinding.instance;
    if (b.hasScheduledFrame || b.transientCallbackCount > 0) {
      busy++;
      owners ??= _tickerOwners();
    }
  }
  if (!_allowed.containsKey(name)) {
    expect(busy, 0, reason: '$name scheduled frames in $busy of 30 idle steps. Running tickers started at:\n$owners');
  }
  expect(tester.takeException(), isNull);
  // let the home's timers run out before the next test
  await tester.pumpWidget(const SizedBox());
  for (var i = 0; i < 70; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
}

void main() {
  final homes = <(String, Widget, bool)>[
    ('student', const DashboardScreen(), false),
    ('teacher', const TeacherDashboardScreen(), false),
    ('parent', const ParentDashboardScreen(), false),
    ('super-admin', const AdminDashboardScreen(), false),
    ('org-admin', const OrgDashboardScreen(), false),
    ('org-member', const OrgMemberDashboardScreen(), true),
  ];
  for (final (role, screen, member) in homes) {
    // every role on a phone; the desktop shell (its sidebar glow) once, through the teacher's home
    for (final (form, size) in [('phone', const Size(400, 900)), if (role == 'teacher') ('desktop', const Size(1400, 900))]) {
      testWidgets('$role home ($form) draws no frames once settled', (tester) async {
        await pumpHome(tester, role, screen, memberOfOrg: member, size: size);
        await _expectIdle(tester, '$role@$form');
      });
    }
  }

  testWidgets('the course page draws no frames once settled', (tester) async {
    await pumpHome(tester, 'student', _coursePage(), size: const Size(1400, 900));
    await _expectIdle(tester, 'course@desktop');
  });
}

/// The course page with plain values: a hero, the actions and a lessons tab (no live session: a live one keeps its
/// one dot breathing on purpose).
Widget _coursePage() => Scaffold(
      body: CourseSpace(
        hero: CourseSpaceHeroData(
          title: 'Course',
          subtitle: 'A course',
          category: 'Category',
          badges: const [CourseSpaceBadge(label: 'Certificate', icon: Icons.workspace_premium_rounded)],
          teacherName: 'Teacher',
          stats: const [CourseSpaceStat(icon: Icons.groups_rounded, value: '12', label: 'Students')],
          progress: .4,
        ),
        actions: [CourseSpaceAction(icon: Icons.dashboard_customize_rounded, label: 'Profile', onTap: () {})],
        tabs: [
          CourseSpaceTab(
            id: 'lessons',
            label: 'Lessons',
            icon: Icons.play_lesson_rounded,
            count: 3,
            builder: (_) => Column(children: [
              for (var i = 0; i < 3; i++) const SizedBox(height: 80, child: Card()),
            ]),
          ),
          CourseSpaceTab(id: 'about', label: 'About', icon: Icons.info_outline_rounded, builder: (_) => const SizedBox()),
        ],
        activeTab: 'lessons',
        onTab: (_) {},
      ),
    );
