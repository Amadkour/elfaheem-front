// The staff's course book (CP1): the teacher's header carries the student's book (SubjectBook) and it opens on the
// course's figures. A tap toggles it, a resting mouse opens it and leaving closes it, Enter toggles it, the screen
// reader hears the figures, no layout error closed or open at any size / language / text scale, and the student's
// book keeps its four facts. C2 (the course desk): the book draws its own figures page (footer, bars, a tappable
// students tile of a full touch size), a draft wears the cover ribbon, and the phone's book opens in place.

import 'package:flutter_education_app/design/app_kit.dart' show AppBookBox;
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
  // R2 B1: the overlay's cover starts its turn on the frame after the overlay appears
  await t.pump(const Duration(milliseconds: 50));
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

    for (final lang in const ['ar', 'en']) {
      testWidgets('R2 B1 at $width wide ($lang): the book at the end, open as an overlay over the text, nothing moves',
          (t) async {
        AppConfig.lang = lang;
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = Size(width, 900);
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        await t.pumpWidget(layoutHost(SingleChildScrollView(child: T2Scope(child: CourseTeacherHero(data: _hero()))), scale: 1));
        await t.pump();
        final titleKey = find.byKey(const ValueKey('course_hero.title'));
        final edit = find.text('تعديل الدورة');
        final text = t.getRect(find.byKey(const ValueKey('course_hero.text')));
        final book = t.getRect(find.byType(SubjectBookStage));
        // the end side: left in Arabic, right in English
        if (lang == 'ar') {
          expect(book.right, lessThanOrEqualTo(text.left), reason: 'book $book is not at the end of $text');
        } else {
          expect(book.left, greaterThanOrEqualTo(text.right), reason: 'book $book is not at the end of $text');
        }
        expect(book.width, AppBookBox.wideMax, reason: 'the wide book is the bigger course book');
        final title0 = t.getRect(titleKey), edit0 = t.getRect(edit);
        await t.tap(_stageLabel);
        await _settle(t);
        await _settle(t);
        expect(_isOpen(t), isTrue);
        expect(t.getRect(titleKey), title0, reason: 'the title moved when the book opened');
        expect(t.getRect(edit), edit0, reason: 'the action row moved when the book opened');
        final spread = t.getRect(find.byKey(const ValueKey('course_book.spread')));
        expect(spread.overlaps(text), isTrue, reason: 'the open spread $spread does not lie over the text $text');
        expect(spread.width, greaterThan(book.width * 2), reason: 'the open spread grows past the closed book');
        expect(t.takeException(), isNull);
      });
    }
  }

  Future<void> pumpOpenWide(WidgetTester t, {ScrollController? scroll}) async {
    AppConfig.lang = 'ar';
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1360, 900);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(layoutHost(
      SingleChildScrollView(
        controller: scroll,
        child: T2Scope(child: Column(children: [CourseTeacherHero(data: _hero()), const SizedBox(height: 2000)])),
      ),
      scale: 1,
    ));
    await t.pump();
    await t.tap(_stageLabel);
    await _settle(t);
    await _settle(t);
    expect(_isOpen(t), isTrue);
  }

  testWidgets('R2 B1: Esc closes the open spread', (t) async {
    await pumpOpenWide(t);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await _settle(t);
    expect(_isOpen(t), isFalse);
    expect(find.byKey(const ValueKey('course_book.spread')), findsNothing);
  });

  testWidgets('R2 B1: a tap outside closes the open spread; a tap on a figure does not', (t) async {
    await pumpOpenWide(t);
    _studentTaps = 0;
    await t.tap(find.byKey(const ValueKey('course_book.stat.0')));
    await t.pump();
    expect(_studentTaps, 1);
    expect(_isOpen(t), isTrue);
    await t.tapAt(const Offset(4, 880));
    await _settle(t);
    expect(_isOpen(t), isFalse);
  });

  testWidgets('R2 B1: the ✕ closes the open spread', (t) async {
    await pumpOpenWide(t);
    await t.tap(find.descendant(of: find.byKey(const ValueKey('course_book.spread')), matching: find.byIcon(Icons.close_rounded)));
    await _settle(t);
    expect(_isOpen(t), isFalse);
  });

  testWidgets('R2 B1: any scroll of the page closes the open spread', (t) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await pumpOpenWide(t, scroll: scroll);
    scroll.jumpTo(40);
    await t.pump();
    await _settle(t);
    expect(_isOpen(t), isFalse);
    expect(t.takeException(), isNull);
  });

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
    expect(find.byType(SubjectBookStage), findsOneWidget, reason: 'the closed phone cover is the same tilted stage');
    expect(find.byType(BottomSheet), findsNothing);
    final cover0 = t.getRect(find.byKey(const ValueKey('course_book.closed')));
    await t.tap(_coverButton);
    await _settle(t);
    expect(find.byKey(const ValueKey('course_book.open')), findsOneWidget);
    // R2 B1: the page is an overlay card; the closed cover stays where it was and nothing moves
    expect(find.byKey(const ValueKey('course_book.closed')), findsOneWidget);
    expect(t.getRect(find.byKey(const ValueKey('course_book.closed'))), cover0);
    final page = t.getRect(find.byKey(const ValueKey('course_book.open')));
    expect(page.width, greaterThanOrEqualTo(cover0.width), reason: 'the page grew from the cover');
    expect(page.width, lessThanOrEqualTo(320 - 16 * 2 + .5), reason: 'the page fits the screen');
    expect(page.height, lessThanOrEqualTo(640 + .5), reason: 'the page fits the screen');
    expect(find.byType(BottomSheet), findsNothing);
    for (var i = 0; i < 6; i++) {
      final s = t.getSize(find.byKey(ValueKey('course_book.stat.$i')));
      expect(s.height, greaterThanOrEqualTo(64), reason: 'tile $i is $s');
    }
    _studentTaps = 0;
    await t.tap(find.byKey(const ValueKey('course_book.stat.0')));
    await t.pump();
    expect(_studentTaps, 1);
    await t.tap(find.byIcon(Icons.close_rounded));
    await _settle(t);
    expect(find.byKey(const ValueKey('course_book.open')), findsNothing);
    // the scrim closes it too
    await t.tap(_coverButton);
    await _settle(t);
    expect(find.byKey(const ValueKey('course_book.open')), findsOneWidget);
    await t.tapAt(const Offset(4, 636));
    await _settle(t);
    expect(find.byKey(const ValueKey('course_book.open')), findsNothing);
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
    expect(find.byKey(const ValueKey('course_book.open')), findsNothing);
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
