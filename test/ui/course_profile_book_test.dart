// The staff's course book (CP1): the teacher's header carries the student's book (SubjectBook) and it opens on the
// course's figures. A tap toggles it, a resting mouse opens it and leaving closes it, Enter toggles it, the screen
// reader hears the figures, no layout error closed or open at any size / language / text scale, and the student's
// book keeps its four facts. C2 (the course desk): the book draws its own figures page (footer, bars, a tappable
// students tile of a full touch size), a draft wears the cover ribbon, and the phone's book opens in place.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits;
import 'package:flutter_education_app/features/courses/course_space/course_space.dart';
import 'package:flutter_education_app/features/courses/course_space/course_staff_book.dart';
import 'package:flutter_education_app/features/courses/course_space/course_teacher_hero.dart';
import 'package:flutter_education_app/features/courses/course_space/subject_space_parts.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _long = 'الرياضيات ٣ ثانوي، مجموعة أ مع شرح موسّع وتدريب مكثف — Maths 3 secondary, group A, extended';

var _studentTaps = 0;
void _openStudents() => _studentTaps++;

const _stats = [
  CourseBookStat(icon: Icons.groups_outlined, value: '12480', label: 'طلاب', tone: CourseBookTone.petrol, onTap: _openStudents),
  CourseBookStat(
    icon: Icons.account_balance_wallet_outlined,
    value: 'EGP 120,500',
    label: 'الأرباح',
    bars: [120, 300, 80, 900, 450, 600, 1200, 980],
    barsCaption: 'آخر 8 أسابيع',
  ),
  CourseBookStat(
    icon: Icons.videocam_outlined,
    value: '36/148',
    label: 'حصة',
    tone: CourseBookTone.neutral,
    footer: '24 محاضرة · 12 سكشن، مع مراجعات أسبوعية طويلة',
    warn: true,
  ),
  CourseBookStat(icon: Icons.schedule_rounded, value: '96', label: 'ساعة', tone: CourseBookTone.neutral),
  CourseBookStat(icon: Icons.sell_outlined, value: '1,234,567 ج.م', label: 'السعر', tone: CourseBookTone.petrol),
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

const _draftBook = CourseStaffBookData(
  title: _long,
  subject: 'math',
  grade: 'الصف الثالث الثانوي',
  teacher: 'أ. ماجد الشهري',
  stats: _stats,
  progress: .25,
  progressLabel: 'الحصص المنجزة: 36 من 148',
  draft: true,
);

Widget _phone({bool open = false}) => SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: CourseStaffBook(data: _draftBook, width: 180, inPlace: true, startOpen: open),
      ),
    );

Finder get _coverButton => find.byWidgetPredicate(
    (w) => w is Semantics && w.properties.expanded == false && (w.properties.label ?? '').contains('group A'));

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
        // the phone's book opens in place from its closed cover (C2), the wide one from its stage
        final closed = find.byKey(const ValueKey('course_book.closed'));
        await t.tap(closed.evaluate().isNotEmpty ? closed : _stageLabel, warnIfMissed: false);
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

  testWidgets('the footer is heard with its figure', (t) async {
    expect(_book.spoken, contains(appDigits('24 محاضرة')));
    expect(_draftBook.spoken, contains(appDigits('a2_bk_st_draft'.tr)));
  });

  testWidgets('a draft wears the ribbon on its cover; a published book does not', (t) async {
    await _pumpWide(t, const CourseStaffBook(data: _draftBook, width: 290));
    expect(find.text('a2_bk_st_draft'.tr), findsOneWidget);
    await _pumpWide(t, const CourseStaffBook(data: _book, width: 290));
    expect(find.text('a2_bk_st_draft'.tr), findsNothing);
  });

  testWidgets('the wide open book: its own figures page, the students tile a full target that opens the list', (t) async {
    await _pumpWide(t, const CourseStaffBook(data: _book, width: 290, startOpen: true));
    await _settle(t);
    expect(find.byType(CourseFiguresPage), findsOneWidget);
    for (var i = 0; i < 6; i++) {
      expect(find.byKey(ValueKey('course_book.stat.$i')), findsOneWidget);
    }
    final tile = t.getSize(find.byKey(const ValueKey('course_book.stat.0')));
    expect(tile.height, greaterThanOrEqualTo(48));
    expect(tile.width, greaterThanOrEqualTo(48));
    _studentTaps = 0;
    await t.tap(find.byKey(const ValueKey('course_book.stat.0')));
    await t.pump();
    expect(_studentTaps, 1);
    expect(_isOpen(t), isTrue, reason: 'a tap on the tile must not close the book');
  });

  testWidgets('the phone book, closed and open in place, every size', (t) async {
    await expectNoLayoutErrors(t, () => _phone());
    await expectNoLayoutErrors(t, () => _phone(open: true));
  });

  testWidgets('the phone book opens in place by a tap and closes from its strip', (t) async {
    AppConfig.lang = 'ar';
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 640);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(layoutHost(_phone()));
    await t.pump();
    expect(find.byKey(const ValueKey('course_book.closed')), findsOneWidget);
    expect(find.byType(SubjectBookStage), findsNothing, reason: 'the phone book never opens in a sheet');
    await t.tap(_coverButton);
    await _settle(t);
    expect(find.byKey(const ValueKey('course_book.open')), findsOneWidget);
    expect(find.byKey(const ValueKey('course_book.closed')), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
    for (var i = 0; i < 6; i++) {
      final s = t.getSize(find.byKey(ValueKey('course_book.stat.$i')));
      expect(s.height, greaterThanOrEqualTo(48), reason: 'tile $i is $s');
    }
    _studentTaps = 0;
    await t.tap(find.byKey(const ValueKey('course_book.stat.0')));
    await t.pump();
    expect(_studentTaps, 1);
    await t.tap(find.byIcon(Icons.close_rounded));
    await _settle(t);
    expect(find.byKey(const ValueKey('course_book.closed')), findsOneWidget);
  });

  testWidgets('the phone book: Enter and Space toggle it', (t) async {
    AppConfig.lang = 'ar';
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 640);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(layoutHost(_phone(), scale: 1));
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await _settle(t);
    expect(find.byKey(const ValueKey('course_book.open')), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.space);
    await _settle(t);
    expect(find.byKey(const ValueKey('course_book.closed')), findsOneWidget);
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
