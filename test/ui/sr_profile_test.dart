// The student round's profile pieces (D-2865): the audience card, the classmates strip and its card, the enrolled
// card, the copy helper, and the staff-only student tap — at 320x640 and 1400x900, ar + en, textScaler 1.3.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/design/app_copyable.dart';
import 'package:flutter_education_app/design/app_switch.dart' show AppSwitch;
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/profile/classmates_strip.dart';
import 'package:flutter_education_app/features/profile/public_profile/profile_audience.dart';
import 'package:flutter_education_app/features/profile/public_profile/public_profile.dart';
import 'package:flutter_education_app/features/profile/public_profile/public_profile_view.dart';
import '../auth/profile_link_test.dart' show teacherJson;
import 'package:flutter_education_app/features/profile/student_open.dart';
import 'package:flutter_education_app/features/sessions/teacher/students/course_enrolled_card.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const longName = 'عبد الرحمن محمد عبد العزيز الشريف Abdulrahman Mohammed Abdulaziz Alsharif';

void main() {
  _barClearanceTest();
  testWidgets('audience card: off, and all on', (tester) async {
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: ProfileAudienceView(value: const ProfileAudience(), onChanged: (_) {})));
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: ProfileAudienceView(
          value: const ProfileAudience(
              otherCourses: true, phone: true, teacherBio: true, achievements: true, visible: true, classmateCourses: true, classmateBio: true),
          onChanged: (_) {},
        ),
      ),
    );
  });

  test('audience parses tolerantly and round-trips whole', () {
    expect(ProfileAudience.fromJson(null), const ProfileAudience());
    expect(ProfileAudience.fromJson({'teachers': 'x'}), const ProfileAudience());
    final a = ProfileAudience.fromJson({
      'teachers': {'phone': true},
      'classmates': {'visible': true, 'bio': true}
    });
    expect(a.phone, isTrue);
    expect(a.otherCourses, isFalse);
    expect(a.classmateBio, isTrue);
    expect(a.toJson()['teachers'], containsPair('bio', false));
    expect(ProfileAudience.fromJson(a.toJson()), a);
  });

  testWidgets('audience view: a switch reports the whole object', (tester) async {
    ProfileAudience? got;
    await tester.pumpWidget(layoutHost(SingleChildScrollView(child: ProfileAudienceView(value: const ProfileAudience(), onChanged: (v) => got = v))));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byType(AppSwitch).first, warnIfMissed: false);
    await tester.pump();
    // the first switch is «my other courses» for teachers
    expect(got?.otherCourses, isTrue);
    expect(got?.phone, isFalse);
  });

  testWidgets('classmates strip view', (tester) async {
    final list = [
      for (var i = 1; i <= 8; i++) Classmate(id: i, name: i == 1 ? longName : 'Student $i'),
    ];
    await expectNoLayoutErrors(tester, () => ClassmatesStripView(classmates: list, meVisible: false, onOpen: (_) {}, onInvite: () {}));
    await expectNoLayoutErrors(tester, () => ClassmatesStripView(classmates: list, meVisible: true, onOpen: (_) {}));
    await expectNoLayoutErrors(tester, () => ClassmatesStripView(classmates: const [], meVisible: false, onInvite: () {}));
  });

  testWidgets('classmates strip view draws nothing when empty and visible', (tester) async {
    await tester.pumpWidget(layoutHost(const ClassmatesStripView(classmates: [], meVisible: true)));
    expect(find.byKey(const ValueKey('sr.classmates')), findsNothing);
  });

  test('classmate card parses tolerantly', () {
    final c = Classmate.fromJson({'id': '7', 'name': ' Sara ', 'image_url': '', 'courses': ['A', {'name': 'B'}, 3]});
    expect(c?.id, 7);
    expect(c?.name, 'Sara');
    expect(c?.imageUrl, isNull);
    expect(c?.courses, ['A', 'B']);
    expect(Classmate.fromJson({'name': 'x'}), isNull);
  });

  testWidgets('classmate card sheet', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: ClassmateCardSheet(card: Classmate(id: 1, name: longName, username: 'sara.x', bio: List.filled(8, 'نبذة طويلة long bio').join(' '), courses: const ['Physics', 'الرياضيات المتقدمة للصف الثالث الثانوي'])),
      ),
    );
  });

  testWidgets('enrolled card', (tester) async {
    final people = [for (var i = 1; i <= 5; i++) (id: i, name: i == 1 ? longName : 'S$i', imageUrl: null)];
    await expectNoLayoutErrors(tester, () => CourseEnrolledCardView(count: 120, people: people, onShowAll: () {}));
    await expectNoLayoutErrors(tester, () => CourseEnrolledCardView(count: 0, people: const [], onShowAll: () {}));
  });

  testWidgets('copyable copies on tap of the mark', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(layoutHost(const AppCopyable(value: ' a@b.c ', child: Text('mail'))));
    await tester.tap(find.byKey(const ValueKey('sr.copy')));
    await tester.pump();
    expect(copied, 'a@b.c');
    await expectNoLayoutErrors(tester, () => const AppCopyable(value: 'x', child: Text(longName, maxLines: 1, overflow: TextOverflow.ellipsis)));
  });

  testWidgets('StudentTap is inert for students and without an id', (tester) async {
    expect(roleOpensStudentProfile('student'), isFalse);
    expect(roleOpensStudentProfile('parent'), isFalse);
    expect(roleOpensStudentProfile(null), isFalse);
    expect(roleOpensStudentProfile('teacher'), isTrue);
    expect(roleOpensStudentProfile('super-admin'), isTrue);
    await tester.pumpWidget(layoutHost(const Column(children: [
      StudentTap(id: 5, name: 'A', enabled: false, child: Text('a')),
      StudentTap(id: null, name: 'B', enabled: true, child: Text('b')),
      StudentTap(id: 5, name: 'C', enabled: true, child: Text('c')),
    ])));
    expect(find.byKey(const ValueKey('sr.student.5')), findsOneWidget);
    expect(find.byType(InkWell), findsOneWidget);
  });
}

// The student's own profile page runs under the phone's floating nav bar: its last switch must scroll clear of it.
void _barClearanceTest() {
  testWidgets('profile page 390x844: the last audience switch scrolls clear of the nav bar and can be tapped', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    ProfileAudience? got;
    const bar = 90.0;
    await tester.pumpWidget(layoutHost(
      MediaQuery(
        data: MediaQueryData(size: const Size(390, 844), padding: const EdgeInsets.only(bottom: bar)),
        child: PublicProfileView(
          result: PublicProfileResult(PublicProfileStatus.found, profile: PublicProfile.fromJson(teacherJson())),
          onOpenCourse: (_) {},
          ownerPanel: Column(children: [
            const SizedBox(height: 1200),
            ProfileAudienceView(value: const ProfileAudience(visible: true), onChanged: (v) => got = v),
          ]),
        ),
      ),
      scale: 1,
      scaffold: false,
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -5000));
    await tester.pump(const Duration(milliseconds: 300));
    final last = find.byType(AppSwitch).last;
    final content = find.byWidgetPredicate((w) => w is ConstrainedBox && w.constraints.maxWidth == Breakpoints.contentMax).first;
    expect(tester.getRect(content).bottom, lessThanOrEqualTo(844 - bar));
    await tester.tap(last);
    await tester.pump();
    expect(got, isNotNull);
  });
}
