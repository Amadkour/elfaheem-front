// The staff's course book (CP1): the teacher's header carries the student's book (SubjectBook) and it opens on the
// course's figures. A tap toggles it, a resting mouse opens it and leaving closes it, Enter toggles it, the screen
// reader hears the figures, no layout error closed or open at any size / language / text scale, and the student's
// book keeps its four facts.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits;
import 'package:flutter_education_app/design/app_kit.dart' show AppAccent;
import 'package:flutter_education_app/features/courses/course_space/course_space.dart';
import 'package:flutter_education_app/features/courses/course_space/course_staff_book.dart';
import 'package:flutter_education_app/features/courses/course_space/course_teacher_hero.dart';
import 'package:flutter_education_app/features/courses/course_space/subject_space_parts.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _long = 'الرياضيات ٣ ثانوي، مجموعة أ مع شرح موسّع وتدريب مكثف — Maths 3 secondary, group A, extended';

const _stats = [
  CourseBookStat(icon: Icons.groups_outlined, value: '12480', label: 'طلاب', accent: AppAccent.mint),
  CourseBookStat(icon: Icons.account_balance_wallet_outlined, value: 'EGP 120,500', label: 'الأرباح'),
  CourseBookStat(icon: Icons.videocam_outlined, value: '36/148', label: 'حصة', accent: AppAccent.pink),
  CourseBookStat(icon: Icons.schedule_rounded, value: '96', label: 'ساعة', accent: AppAccent.sky),
  CourseBookStat(icon: Icons.sell_outlined, value: '450 ج.م', label: 'السعر', accent: AppAccent.lime),
  CourseBookStat(icon: Icons.star_outline_rounded, value: '4.8', label: '1,204 تقييم'),
];

const _book = CourseStaffBookData(
  title: _long,
  subject: 'math',
  grade: 'الصف الثالث الثانوي',
  teacher: 'أ. ماجد الشهري',
  stats: _stats,
  progress: .25,
  progressLabel: 'الحصص المنجزة: 36 من 148',
);

CourseTeacherHeroData _hero() => CourseTeacherHeroData(
      title: _long,
      subtitle: _long,
      crumbRoot: 'دوراتي',
      badges: const [CourseSpaceBadge(label: 'منشورة'), CourseSpaceBadge(label: 'بث مباشر')],
      teacherName: 'أ. ماجد الشهري',
      teacherLine: 'الصف الثالث الثانوي',
      pills: const [CourseTeacherPill(icon: Icons.groups_rounded, value: '12480', label: 'طلاب')],
      primary: CourseSpaceButton(label: 'حصة جديدة', icon: Icons.add_rounded, onTap: () {}),
      secondary: CourseSpaceButton(label: 'تعديل الدورة', icon: Icons.edit_rounded, onTap: () {}),
      previewLabel: 'العرض الأولي',
      onPreview: () {},
      onBack: () {},
      book: _book,
    );

Finder get _stageLabel => find.descendant(
    of: find.byType(SubjectBookStage),
    matching: find.byWidgetPredicate((w) => w is Semantics && (w.properties.label ?? '').contains('group A')));

bool _isOpen(WidgetTester t) => t.widget<Semantics>(_stageLabel).properties.expanded ?? false;

Future<void> _pumpWide(WidgetTester t, Widget child) async {
  AppConfig.lang = 'ar';
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(1360, 900);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(layoutHost(Center(child: child), scale: 1));
  await t.pump();
}

Future<void> _settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 700));
}

void main() {
  setUp(() => AppConfig.disableList = []);

  testWidgets('the header with the book, closed', (t) async {
    await expectNoLayoutErrors(t, () => SingleChildScrollView(child: T2Scope(child: CourseTeacherHero(data: _hero()))));
  });

  testWidgets('the header with the book, opened by a tap', (t) async {
    await expectNoLayoutErrors(
      t,
      () => SingleChildScrollView(child: T2Scope(child: CourseTeacherHero(data: _hero()))),
      act: (t) async {
        await t.tap(_stageLabel, warnIfMissed: false);
        // the phone's book opens in a sheet, the wide one in place
        await t.pump(const Duration(milliseconds: 700));
      },
    );
  });

  testWidgets('the open book alone, every size', (t) async {
    await expectNoLayoutErrors(t, () => const Center(child: CourseStaffBook(data: _book, width: 160, startOpen: true)));
  });

  testWidgets('a tap opens it and a second tap closes it', (t) async {
    await _pumpWide(t, const CourseStaffBook(data: _book, width: 180));
    expect(_isOpen(t), isFalse);
    await t.tap(_stageLabel);
    await _settle(t);
    expect(_isOpen(t), isTrue);
    expect(find.textContaining('EGP'), findsOneWidget);
    await t.tap(_stageLabel);
    await _settle(t);
    expect(_isOpen(t), isFalse);
  });

  testWidgets('a resting mouse opens it, leaving closes it', (t) async {
    await _pumpWide(t, const CourseStaffBook(data: _book, width: 180));
    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await t.pump();
    await mouse.moveTo(t.getCenter(_stageLabel));
    await t.pump(const Duration(milliseconds: 200));
    await _settle(t);
    expect(_isOpen(t), isTrue);
    await mouse.moveTo(Offset.zero);
    await _settle(t);
    expect(_isOpen(t), isFalse);
  });

  testWidgets('Enter toggles it', (t) async {
    await _pumpWide(t, const CourseStaffBook(data: _book, width: 180));
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await _settle(t);
    expect(_isOpen(t), isTrue);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await _settle(t);
    expect(_isOpen(t), isFalse);
  });

  for (final width in const [900.0, 1100.0, 1360.0]) {
    testWidgets('at $width wide «تعديل الدورة» is drawn whole', (t) async {
      AppConfig.lang = 'ar';
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width, 900);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: T2Scope(child: CourseTeacherHero(data: _hero()))), scale: 1));
      await t.pump();
      final label = t.renderObject<RenderParagraph>(find.text('تعديل الدورة'));
      expect(label.didExceedMaxLines, isFalse, reason: 'the edit button label is cut at $width wide');
    });

    testWidgets('open at $width wide, the spread never lies over the title', (t) async {
      AppConfig.lang = 'ar';
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width, 900);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: T2Scope(child: CourseTeacherHero(data: _hero()))), scale: 1));
      await t.pump();
      await t.tap(_stageLabel);
      await _settle(t);
      await _settle(t);
      expect(_isOpen(t), isTrue);
      final spread = t.getRect(find.textContaining('EGP')).expandToInclude(t.getRect(find.textContaining('ج.م')));
      for (final e in find.text(_long).evaluate()) {
        final title = t.getRect(find.byWidget(e.widget));
        expect(title.overlaps(spread), isFalse, reason: 'title $title under the open book $spread');
      }
    });
  }

  testWidgets('the screen reader hears the title and every figure', (t) async {
    await _pumpWide(t, const CourseStaffBook(data: _book, width: 180));
    final label = t.widget<Semantics>(_stageLabel).properties.label!;
    for (final s in _stats) {
      expect(label, contains(appDigits('${s.value} ${s.label}')));
    }
    expect(label, contains(appDigits(_long)));
  });

  testWidgets("the student's book keeps four facts", (t) async {
    final facts = [
      for (var i = 1; i <= 6; i++) SubjectFact(icon: Icons.star_rounded, value: '$i', label: 'f$i'),
    ];
    await _pumpWide(t, SubjectBook(title: _long, subject: 'math', facts: facts, face: SubjectBookFace.inside));
    expect(find.text('f4'), findsOneWidget);
    expect(find.text('f5'), findsNothing);
    await _pumpWide(t, SubjectBook(title: _long, subject: 'math', facts: facts, face: SubjectBookFace.inside, maxFacts: 6));
    expect(find.text('f6'), findsOneWidget);
  });
}
