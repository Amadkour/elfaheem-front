// T1 course page: the teacher's hero, the setup checklist and the captions panel at 320x640 and 1400x900, ar / en,
// textScaler 1.3, with worst-case text.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits;
import 'package:flutter_education_app/features/courses/course_profile/course_page_models.dart' show CourseSetupStep;
import 'package:flutter_education_app/features/courses/course_space/course_space.dart';
import 'package:flutter_education_app/features/courses/course_space/course_sessions.dart';
import 'package:flutter_education_app/features/courses/course_space/course_staff_book.dart';
import 'package:flutter_education_app/features/courses/course_space/course_teacher_hero.dart';
import 'package:flutter_education_app/features/courses/course_space/course_teacher_sessions.dart';
import 'package:flutter_education_app/features/courses/course_space/subject_space_parts.dart' show kSubjectBookWide;
import 'package:flutter_education_app/design/app_kit.dart' show AppBookBox, AppSpace;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_education_app/features/sessions/material/material_guest_links_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _long = 'الرياضيات ٣ ثانوي، مجموعة أ مع شرح موسّع وتدريب مكثف على أسئلة التحصيلي — Maths 3 secondary, group A, extended';

const _stats = [
  CourseBookStat(icon: Icons.groups_rounded, value: '12480', label: 'طلاب'),
  CourseBookStat(icon: Icons.payments_rounded, value: '8200 ريال', label: 'الأرباح', bars: [2, 5, 3, 8], barsCaption: 'آخر 4 أسابيع'),
  CourseBookStat(icon: Icons.video_camera_front_rounded, value: '36/148', label: 'حصة', footer: '24 محاضرة · 12 سكشن'),
  CourseBookStat(icon: Icons.schedule_rounded, value: '96', label: 'ساعة'),
  CourseBookStat(icon: Icons.sell_rounded, value: '450 ريال', label: 'السعر'),
  CourseBookStat(icon: Icons.star_rounded, value: '4.8', label: 'تقييم'),
];

CourseStaffBookData _book({bool draft = false}) =>
    CourseStaffBookData(title: _long, subject: 'math', grade: 'الصف الثالث الثانوي', teacher: 'أ. ماجد الشهري', stats: _stats, draft: draft);

CourseTeacherHeroData _data({bool draft = false, bool book = false}) => CourseTeacherHeroData(
      book: book ? _book(draft: draft) : null,
      previewLabel: book ? 'العرض الأولي' : null,
      onPreview: book ? () {} : null,
      title: _long,
      subtitle: _long,
      crumbRoot: 'دوراتي',
      badges: const [
        CourseSpaceBadge(label: 'منشورة'),
        CourseSpaceBadge(label: 'بث مباشر'),
        CourseSpaceBadge(label: 'خاصة بالكود'),
      ],
      teacherName: 'أ. ماجد الشهري',
      teacherLine: 'الصف الثالث الثانوي',
      pills: const [
        CourseTeacherPill(icon: Icons.groups_rounded, value: '12480', label: 'طلاب'),
        CourseTeacherPill(icon: Icons.payments_rounded, value: '8200', label: 'ريال أرباح'),
        CourseTeacherPill(icon: Icons.video_camera_front_rounded, value: '148', label: 'حصة'),
        CourseTeacherPill(icon: Icons.star_rounded, value: '4.8', label: 'تقييم'),
      ],
      primary: CourseSpaceButton(label: 'حصة جديدة', icon: Icons.add_rounded, onTap: () {}),
      secondary: CourseSpaceButton(label: 'تعديل الدورة', icon: Icons.edit_rounded, onTap: () {}),
      icons: [CourseSpaceTopAction(icon: Icons.ios_share_rounded, tooltip: 'مشاركة', onTap: () {})],
      menu: [CourseSpaceTopAction(icon: Icons.refresh_rounded, tooltip: 'تحديث', onTap: () {})],
      notice: draft ? 'الطلاب لا يرون الدورة حتى تنشرها' : null,
      onBack: () {},
    );

void main() {
  testWidgets('teacher hero', (t) async {
    await expectNoLayoutErrors(t, () => SingleChildScrollView(child: T2Scope(child: CourseTeacherHero(data: _data()))), );
  });

  testWidgets('teacher hero, draft with a notice', (t) async {
    await expectNoLayoutErrors(t, () => SingleChildScrollView(child: T2Scope(child: CourseTeacherHero(data: _data(draft: true)))), );
  });

  // C5: the masthead and the book box
  for (final draft in const [false, true]) {
    testWidgets('the desk header with the book, ${draft ? 'draft' : 'published'}', (t) async {
      await expectNoLayoutErrors(t, () => SingleChildScrollView(child: T2Scope(child: CourseTeacherHero(data: _data(draft: draft, book: true)))));
    });
  }

  testWidgets('the masthead alone over the book box alone (CourseSpace.masthead)', (t) async {
    await expectNoLayoutErrors(
      t,
      () => SingleChildScrollView(
        child: T2Scope(
          child: Column(children: [
            CourseTeacherMasthead(data: _data(book: true)),
            CourseTeacherHero(data: _data(draft: true, book: true), withMasthead: false),
          ]),
        ),
      ),
    );
  });

  testWidgets('the desk header, the phone book opened in place', (t) async {
    await expectNoLayoutErrors(
      t,
      () => SingleChildScrollView(child: T2Scope(child: CourseTeacherHero(data: _data(draft: true, book: true)))),
      act: (t) async {
        final closed = find.byKey(const ValueKey('course_book.closed'));
        if (closed.evaluate().isNotEmpty) await t.tap(closed.first, warnIfMissed: false);
      },
    );
  });

  for (final size in const [Size(390, 844), Size(1360, 900)]) {
    testWidgets('at ${size.width.toInt()} every figure is in the book only, the title is drawn once', (t) async {
      AppConfig.lang = 'ar';
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: T2Scope(child: CourseTeacherHero(data: _data(book: true)))), scale: 1));
      await t.pump(const Duration(milliseconds: 300));
      final book = find.byType(CourseStaffBook);
      expect(book, findsOneWidget);
      bool inBook(Element e) {
        var found = false;
        e.visitAncestorElements((a) => !(found = a.widget is CourseStaffBook));
        return found;
      }

      for (final s in _stats) {
        final all = find.textContaining(appDigits(s.value)).evaluate().toList();
        expect(all.where((e) => !inBook(e)), isEmpty, reason: '${s.value} is drawn outside the book');
      }
      // the pills are the bookless fallback only
      expect(find.text(appDigits('12480')), findsNothing);
      final titles = find.text(_long).evaluate().where((e) => !inBook(e)).toList();
      expect(titles, hasLength(1), reason: 'the title is drawn once as text outside the cover');
      // the old subtitle and ghost buttons are gone; the ⋮ stays
      expect(find.byTooltip('المزيد'), findsOneWidget);
    });
  }

  testWidgets('R2 B1: the phone cover is the bigger box share, the wide book the full reference book', (t) async {
    AppConfig.lang = 'ar';
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: T2Scope(child: CourseTeacherHero(data: _data(book: true)))), scale: 1));
    await t.pump();
    final box = t.getRect(find.byKey(const ValueKey('course_hero.book_box')));
    final cover = t.getRect(find.descendant(of: find.byKey(const ValueKey('course_book.closed')), matching: find.byType(GestureDetector)).first);
    expect(cover.width, moreOrLessEquals(AppBookBox.phoneCover(box.width - AppSpace.card.horizontal)));
    expect(cover.width, greaterThanOrEqualTo(AppBookBox.phoneMin));
    expect(cover.center.dx, moreOrLessEquals(box.center.dx), reason: 'the phone cover stands centred');
    t.view.physicalSize = const Size(1400, 900);
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: T2Scope(child: CourseTeacherHero(data: _data(book: true)))), scale: 1));
    await t.pump();
    expect(t.getSize(find.byType(CourseStaffBook)).width, kSubjectBookWide.width);
  });

  testWidgets('without a book the figures are the pills (the fallback)', (t) async {
    AppConfig.lang = 'ar';
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: T2Scope(child: CourseTeacherHero(data: _data()))), scale: 1));
    await t.pump();
    expect(find.text(appDigits('12480')), findsOneWidget);
    expect(find.byType(CourseStaffBook), findsNothing);
  });

  for (final width in const [720.0, 900.0, 1000.0, 1400.0]) {
    testWidgets('at $width wide «تعديل الدورة» is drawn whole', (t) async {
      AppConfig.lang = 'ar';
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width, 900);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: T2Scope(child: CourseTeacherHero(data: _data(book: true)))), scale: 1.3));
      await t.pump();
      final label = t.renderObject<RenderParagraph>(find.text('تعديل الدورة'));
      expect(label.didExceedMaxLines, isFalse, reason: 'the edit button label is cut at $width wide');
    });
  }

  testWidgets('setup checklist', (t) async {
    await expectNoLayoutErrors(
      t,
      () => SingleChildScrollView(
        child: CourseSetupBar(
          badge: 'مسودة',
          steps: const [
            CourseSetupStep('cover', true),
            CourseSetupStep('description', true),
            CourseSetupStep('schedule', false),
            CourseSetupStep('rules', false),
            CourseSetupStep('first_exam', false),
          ],
          onStep: (_) {},
        ),
      ),
    );
  });

  for (final st in MaterialCaptionsState.values) {
    testWidgets('captions panel $st', (t) async {
      await expectNoLayoutErrors(
        t,
        () => SingleChildScrollView(child: MaterialCaptionsPanel(
              state: st,
              cues: const [(from: Duration(hours: 1, minutes: 12), to: Duration(hours: 1, minutes: 13), text: _long)],
              onUpload: () {}, onGenerate: () {}, onRemove: () {})),
      );
    });
  }

  testWidgets('a session row, closed and open, live and recorded', (t) async {
    CourseSessionView row(CourseSessionState st, CourseSessionKind kind) =>
        CourseSessionView(number: 148, title: _long, state: st, kind: kind, when: DateTime.utc(2026, 11, 24, 17, 30), durationMinutes: 50);
    await expectNoLayoutErrors(
      t,
      () => SingleChildScrollView(
        child: T2Scope(
          child: Column(children: [
            for (final st in CourseSessionState.values)
              for (final k in CourseSessionKind.values)
                CtSessionRow(data: row(st, k), onTap: () {}, menu: CtIconButton(tooltip: 'more', onTap: () {}, child: const Icon(Icons.more_vert_rounded))),
            CtSessionRow(
              data: row(CourseSessionState.values.first, CourseSessionKind.values.first),
              open: true,
              onTap: () {},
              panel: CtSessionPanel(child: CtMaterialGrid(children: [for (var i = 0; i < 5; i++) const SizedBox(height: 80)])),
            ),
          ]),
        ),
      ),
    );
  });
}
