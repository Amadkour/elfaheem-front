// W28 s-subject: the packages list on the subject page.
//   · the page books through «اختر باقة» (outside the list): its tick reads the list again, so the card shows my
//     request instead of «احجز» a second time;
//   · the cards are spaced between each other only (the page spaces what follows the list);
//   · the packages page keeps a reading column on a wide window, and holds at every size;
//   · the chooser sheet says «قيد الانتظار» on a package I already asked for;
//   · the phone's bottom bar keeps the whole «اختر باقة» at 320 px; notes with no price still sit in a card (they
//     ride over the hero's foot); no «اختر باقتك» heading over an empty list.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppCard;
import 'package:flutter_education_app/design/app_tokens.dart' show AppWidth;
import 'package:flutter_education_app/features/courses/course_space/course_packages_section.dart';
import 'package:flutter_education_app/features/courses/student/details/package_choice_sheet.dart';
import 'package:flutter_education_app/features/courses/student/details/subject_guest_space.dart';
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

Map<String, dynamic> _pkg(int id, String title, double price, {String state = 'open', Map<String, dynamic>? mine, bool approval = false}) => {
      'id': id, 'teacher_id': 2, 'teacher': {'user_id': 2, 'name': 'سلطان القحطاني'}, 'title': title, 'level': 'all',
      'delivery': 'online', 'sessions_count': 8, 'session_minutes': 60, 'schedule': null,
      'start_date': '2026-12-28', 'max_students': 10, 'overbook': 'none', 'price': price, 'currency': 'SAR',
      'final_price': price, 'status': 'published', 'full': state == 'full', 'seats_left': state == 'full' ? 0 : 3,
      'my_enrollment': mine, 'course_id': 41, 'mode': 'live', 'place': null, 'seats_total': 10, 'state': state,
      'is_open': state == 'open', 'course_closed': false, 'outline': const [], 'approved': true,
      'offer': {
        'group_type': 'group', 'place': null, 'place_address_hidden': true, 'time_mode': 'slots', 'weekly_sessions': 2,
        'time_slots': [
          {'day': 0, 'start': '17:00'},
          {'day': 2, 'start': '17:00'}
        ],
        'approval': approval ? 'teacher' : 'auto', 'tz': 'Asia/Riyadh'
      },
      'needs_contact': false, 'needs_approval': approval,
    };

Map<String, dynamic> _list(List<Map<String, dynamic>> items) =>
    {'items': items, 'course_closed': false, 'sells_by_package': true, 'booking_state': 'open'};

/// The list as the server answers it, one answer per read.
class _Api implements BkPackagesApi {
  _Api(this.answers);

  final List<Map<String, dynamic>> answers;
  int reads = 0;

  @override
  Future<BkCoursePackages> coursePackages(int courseId) async {
    final a = answers[reads < answers.length ? reads : answers.length - 1];
    reads++;
    return BkCoursePackages.fromJson(a);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUp(() => AppConfig.lang = 'ar');

  testWidgets('the page ticks after «اختر باقة»: the list is read again and the card shows my request', (t) async {
    final api = _Api([
      _list([_pkg(1, 'باقة المجموعة', 300, approval: true)]),
      _list([_pkg(1, 'باقة المجموعة', 300, approval: true, mine: {'status': 'requested'})]),
    ]);
    final tick = ValueNotifier<int>(0);
    addTearDown(tick.dispose);
    BkCoursePackages? loaded;
    await t.pumpWidget(layoutHost(
        SingleChildScrollView(child: CoursePackagesSection(courseId: 41, api: api, reload: tick, onLoaded: (l) => loaded = l, onBook: (_) {})),
        scale: 1));
    await _settle(t);
    expect(api.reads, 1);
    expect(find.byKey(const ValueKey('course.package.ask.1')), findsOneWidget);
    expect(find.byKey(const ValueKey('course.package.pending.1')), findsNothing);

    tick.value++;
    await _settle(t);
    expect(api.reads, 2, reason: 'the tick reads the list again');
    expect(find.byKey(const ValueKey('course.package.pending.1')), findsOneWidget, reason: 'my request shows on its card');
    expect(find.byKey(const ValueKey('course.package.ask.1')), findsNothing, reason: 'never «اطلب الحجز» twice');
    expect(loaded?.list.items.single.myEnrollment?.status, 'requested', reason: 'the page learns the new list too');

    // the list watches a live request with a timer: off with the widget
    await t.pumpWidget(const SizedBox.shrink());
    tick.value++;
    await _settle(t);
    expect(api.reads, 2, reason: 'a disposed list never reads');
  });

  test('the chooser row of a package I already asked for says so', () {
    final l = BkCoursePackages.fromJson(_list([
      _pkg(1, 'باقة المجموعة', 300, approval: true, mine: {'status': 'requested'}),
      _pkg(2, 'باقة فردية', 450),
    ]));
    final rows = [for (final p in l.list.items) PackageChoiceRow.of(p, l.of(p))];
    expect(rows[0].chips, contains('pkr_waiting_badge'.tr));
    expect(rows[1].chips, isNot(contains('pkr_waiting_badge'.tr)));
    expect(rows[1].price, contains(RegExp('450|٤٥٠')), reason: 'the real price');
  });

  testWidgets('a 320 px phone: the bottom bar shows the whole «اختر باقة» beside the price', (t) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 640);
    addTearDown(t.view.reset);
    for (final scale in [1.0, 1.3]) {
      await t.pumpWidget(layoutHost(
          SubjectGuestSpace(title: 'رياضيات ثالث متوسط', teacher: 'سلطان القحطاني', price: 'من ٣٠٠ ر.س', primaryLabel: 'اختر باقة', onPrimary: () {}),
          scale: scale));
      await _settle(t);
      final label = find.descendant(of: find.byKey(const ValueKey('subject.guest.primary')), matching: find.text('اختر باقة'));
      expect(label, findsOneWidget);
      // the test font draws every letter a full square wide: the whole label is asserted at the plain size, and large
      // text only has to hold (no overflow)
      if (scale == 1.0) expect(t.renderObject<RenderParagraph>(label).didExceedMaxLines, isFalse, reason: 'the label is whole');
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('nothing to book: the note sits in a card, never bare over the hero', (t) async {
    await t.pumpWidget(layoutHost(
        SubjectGuestSpace(title: 'رياضيات', teacher: 'سلطان القحطاني', notes: const [Text('المعلم ما فتح الحجز إلى الآن')]),
        scale: 1));
    await _settle(t);
    expect(find.ancestor(of: find.text('المعلم ما فتح الحجز إلى الآن'), matching: find.byType(AppCard)), findsOneWidget);
    // the transfer status alone (it draws nothing most of the time) is no content: no empty card
    await t.pumpWidget(layoutHost(
        SubjectGuestSpace(title: 'رياضيات', teacher: '', status: const SizedBox(key: ValueKey('status'))), scale: 1));
    await _settle(t);
    expect(find.ancestor(of: find.byKey(const ValueKey('status')), matching: find.byType(AppCard)), findsNothing);
  });

  testWidgets('no package listed: the note alone, no «اختر باقتك» heading', (t) async {
    final none = BkCoursePackages.fromJson(_list([]));
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: CoursePackagesView(list: none.list, onBook: (_) {})), scale: 1));
    await t.pump();
    expect(find.byKey(const ValueKey('course.packages.note')), findsOneWidget);
    expect(find.text('pkr_packages_title'.tr), findsNothing);
    final some = BkCoursePackages.fromJson(_list([_pkg(1, 'باقة المجموعة', 300)]));
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: CoursePackagesView(list: some.list, offers: some.byId, onBook: (_) {})), scale: 1));
    await t.pump();
    expect(find.text('pkr_packages_title'.tr), findsOneWidget);
  });

  testWidgets('the cards: a gap between them only, nothing after the last one', (t) async {
    final l = BkCoursePackages.fromJson(_list([_pkg(1, 'باقة المجموعة', 300), _pkg(2, 'باقة فردية', 450)]));
    await t.pumpWidget(layoutHost(
        SingleChildScrollView(
            child: Column(children: [
          CoursePackagesView(list: l.list, offers: l.byId, onBook: (_) {}),
          const SizedBox(key: ValueKey('after'), height: 1),
        ])),
        scale: 1));
    await t.pump();
    final last = t.getRect(find.byKey(const ValueKey('course.package.2')));
    final first = t.getRect(find.byKey(const ValueKey('course.package.1')));
    final after = t.getRect(find.byKey(const ValueKey('after')));
    expect(last.top - first.bottom, greaterThan(0));
    expect(after.top - last.bottom, lessThan(last.top - first.bottom), reason: 'no trailing gap under the last card');
  });

  testWidgets('the packages page: a reading column on a wide window; no overflow at any size', (t) async {
    Map<String, dynamic> answer() => _list([
          _pkg(1, 'باقة المجموعة المسائية الطويلة جداً للمراجعة النهائية قبل الاختبار', 300),
          _pkg(2, 'باقة فردية', 450, approval: true),
          _pkg(3, 'باقة مكتملة', 380, state: 'full'),
        ]);
    await expectNoLayoutErrors(t, () => CoursePackagesPage(courseId: 41, title: 'رياضيات ثالث متوسط', api: _Api([answer()])), scaffold: false);
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1400, 900);
    addTearDown(t.view.reset);
    await t.pumpWidget(layoutHost(CoursePackagesPage(courseId: 41, title: 'رياضيات ثالث متوسط', api: _Api([answer()])), scale: 1, scaffold: false));
    await _settle(t);
    final card = t.getRect(find.byKey(const ValueKey('course.package.1')));
    expect(card.width, lessThanOrEqualTo(AppWidth.reading.max), reason: 'a card never stretches across a desktop window');
    expect((card.center.dx - 700).abs(), lessThan(1), reason: 'the column is centred');
  });
}
