// The fields the server started to send for the redesigned screens, read from payloads shaped like its real answers
// (design-match need_*.md, "Server answer").
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/notify_me.dart';
import 'package:flutter_education_app/features/admin/landing/landing_content.dart';
import 'package:flutter_education_app/features/attendance/analysis/teacher/attendance_model.dart';
import 'package:flutter_education_app/features/attendance/student_ui/student_attend_view.dart';
import 'package:flutter_education_app/features/calendar/calendar_api.dart';
import 'package:flutter_education_app/features/calendar/calendar_meeting.dart';
import 'package:flutter_education_app/features/certificates/cert_auto_card.dart';
import 'package:flutter_education_app/features/exams/exam_authoring.dart';
import 'package:flutter_education_app/features/home/teacher/t1_home_cards.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_home_extra.dart';
import 'package:flutter_education_app/features/live/live_room.dart';
import 'package:flutter_education_app/features/live/meeting_links.dart';
import 'package:flutter_education_app/features/nahw/nahw_api.dart';
import 'package:flutter_education_app/features/parent/pa_child_activity.dart';
import 'package:flutter_education_app/features/parent/pay/pa_book_page.dart';
import 'package:flutter_education_app/features/parent/pay/pa_payments_page.dart';
import 'package:flutter_education_app/features/payments/enrollment_request/teacher_transfers_screen.dart';
import 'package:flutter_education_app/features/profile/compalints/complaint_model.dart';
import 'package:flutter_education_app/features/quran/quran_models.dart';
import 'package:flutter_education_app/features/self_learning/sl_models.dart';
import 'package:flutter_education_app/features/teachers/anon_reviews.dart';
import 'package:flutter_education_app/features/games/champions/champions_models.dart';
import 'package:flutter_education_app/features/games/content/games_v4_api.dart';
import 'package:flutter_education_app/features/games/games_models.dart';
import 'package:flutter_education_app/features/games/games_progress.dart';
import 'package:flutter_education_app/features/home/student/record/student_record_pages.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_screen.dart';
import 'package:flutter_education_app/features/payments/subscription/subscription_provider.dart';
import 'package:flutter_education_app/features/rewards/rewards_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'layout_harness.dart';

void main() {
  setUpAll(() => initializeDateFormatting());
  setUp(() => AppConfig.lang = 'ar');

  group('games', () {
    final report = GamesReport.fromJson({
      'games': const [],
      'badges': const [],
      'totals': {'plays': 46, 'stars': 84, 'games': 12, 'perfect': 9},
      'daily': [
        for (var i = 0; i < 30; i++)
          {'date': DateTime.utc(2026, 11, 9 + i).toIso8601String().substring(0, 10), 'minutes': i % 4 * 9, 'seconds': i % 4 * 540, 'finished': i % 4},
      ],
      'summary': {'minutes_7d': 110, 'finished_7d': 14, 'minutes_30d': 386, 'finished_30d': 46},
    });

    test('progress: daily and summary', () {
      expect(report.minutes, hasLength(30));
      expect(report.minutes.last.$1, DateTime(2026, 12, 8));
      expect((report.minutes7d, report.minutes30d, report.finished7d, report.finished30d), (110, 386, 14, 46));
      expect(GamesReport.fromJson(const {'totals': {'plays': 1}}).minutes7d, isNull);
    });

    testWidgets('the 30 days fit a small phone', (tester) async {
      await expectNoLayoutErrors(tester, () => GamesProgressView(report: report), act: (tester) async {
        final days = find.text(AppConfig.lang == 'ar' ? 'آخر ٣٠ يومًا' : 'Last 30 days').first;
        await tester.ensureVisible(days); // the tabs scroll sideways on 320 px with large text
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(days);
        await tester.pump(const Duration(seconds: 1));
        expect(find.textContaining(AppConfig.lang == 'ar' ? '٤٦' : '46'), findsWidgets);
      });
    });

    test('home and board', () {
      const h = V4Home({'profile': {'leaderboard_visible': false}, 'streak_days': 6});
      expect((h.streakDays, h.profile.boardVisible), (6, false));
      final s = ChampionStandings.fromJson(const {
        'scope': 'platform', 'period': 'daily', 'items': [],
        'prize': {'type': 'coupon_percent', 'value': 20.0, 'currency': null, 'title': 'خصم 20%', 'title_en': '20% off', 'rank_to': 3},
      });
      expect((s.prize!.type, s.prize!.value, s.prize!.rankTo), ('coupon_percent', 20.0, 3));
      expect(ChampionStandings.fromJson(const {'prize': null}).prize, isNull);
    });
  });

  group('money', () {
    test('price options: how the course is taught, never a seat number', () {
      final f = ClassFacts.fromJson(const {
        'delivery_mode': 'both', 'class_type': 'group', 'class_minutes': 60, 'recorded_lessons': 48, 'is_full': true,
        'schedule': [
          {'day': 'sunday', 'start_time': '17:00', 'end_time': '18:00', 'track': 'lecture', 'group_no': null},
          {'day': 'tuesday', 'start_time': '17:00', 'end_time': '18:00', 'track': 'section', 'group_no': 2},
        ],
      });
      expect((f.isFull, f.recordedLessons, f.minutes), (true, 48, 60));
      final rows = classFactRows(f);
      expect(rows, hasLength(4));
      expect(rows[2].$2, contains('الأحد والثلاثاء'));
      expect(classFactRows(ClassFacts.fromJson(const {})), isEmpty);
    });

    test('the first class and the path discount', () {
      final f = FirstClass.maybe({'start': '2026-12-10T15:00:00', 'end': null, 'group': null, 'minutes': null});
      expect(f!.start, DateTime.utc(2026, 12, 10, 15));
      expect(FirstClass.maybe(null), isNull);
      final q = RoadmapQuote.fromJson(const {
        'items': [{'course_id': 2, 'name': 'B', 'state': 'payable', 'price': 179, 'list_price': 199, 'teacher_name': null}],
        'payable_count': 1, 'discount_amount': 20.0, 'discount_percent': 10.0,
      });
      expect((q.discountAmount, q.discountPercent, q.items.single.listPrice, q.items.single.teacherName), (20.0, 10.0, 199.0, null));
    });

    test('plans, rewards and the history', () {
      final p = SubPlan({'code': 'q', 'price': 129, 'duration_days': 90, 'saving_percent': 12, 'most_chosen': true});
      expect((p.savingPercent, p.mostChosen), (12, true));
      expect(MyRewards.fromJson(const {'saved_amount': 120.0, 'saved_currency': 'EGP', 'saved': []}).savedAmount, 120);
      final stats = paymentStats(const {
        'paid': [{'currency': 'EGP', 'amount': 398.0}, {'currency': 'SAR', 'amount': 50.0}],
        'paid_total': null, 'currency': null, 'active_subscriptions': 2, 'pending_count': 0, 'left_count': 1,
      });
      expect(stats, hasLength(3));
      expect(stats.first.value, contains('٣٩٨'));
      expect(paymentStats(const {}), isEmpty);
      expect(payCovers(const {'plan': 'monthly', 'covers_from': '2026-12-01T10:00:00', 'covers_to': '2026-12-31T10:00:00'}), contains('ديسمبر'));
      expect(payCovers(const {'plan': null, 'covers_from': null, 'covers_to': null}), isNull);
    });
  });

  group('learning', () {
    test('tell me when it opens', () {
      const open = {'items': [{'id': 4, 'kind': 'course_seat', 'target_id': 12, 'created_at': '2026-12-01T10:00:00'}]};
      expect(notifyMeWaiting(open, NotifyMeKind.courseSeat, 12), isTrue);
      expect(notifyMeWaiting(open, NotifyMeKind.courseSeat, 13), isFalse);
      expect(notifyMeWaiting(open, NotifyMeKind.quranTeachers), isFalse);
    });

    testWidgets('a review never shows its writer', (tester) async {
      final r = AnonReview.listFrom(const [
        {'rating': 5, 'text': 'شرح واضح', 'created_at': '2026-11-20T10:00:00', 'student_name': 'منى'},
        {'rating': 4, 'text': ' ', 'created_at': '2026-11-20T10:00:00'},
      ]);
      expect(r, hasLength(1));
      await tester.pumpWidget(layoutHost(AnonReviewList(r)));
      expect(find.text('شرح واضح'), findsOneWidget);
      expect(find.textContaining('منى'), findsNothing);
    });

    test('a complaint, a daily lesson, a grammar lesson', () {
      final c = ComplaintModel.fromJson(const {
        'id': 3, 'user_id': 8, 'title': 'الصوت', 'description': 'ضعيف', 'created_at': '2026-12-01T10:00:00', 'updated_at': '2026-12-02T10:00:00',
        'received_at': '2026-12-01T12:00:00', 'can_close': true, 'last_reply': 'تم الإصلاح',
      });
      expect((c.canClose, c.lastReply, c.receivedAt), (true, 'تم الإصلاح', DateTime.utc(2026, 12, 1, 12)));
      expect(SlProgress.from(const {'learned': 9, 'done_today': 2}).doneToday, 2);
      final a = NahwStageAnswer.from(const {
        'stage': 'exam', 'passed': true, 'next_lesson': {'id': 7, 'name': 'الفاعل', 'name_en': 'The subject'},
        'badge': {'key': 'nahw_level_1', 'title_ar': 'أول مستوى', 'title_en': 'First level'},
      });
      expect((a.next!.id, a.next!.name), (7, 'الفاعل'));
      expect(a.badge, isNotNull);
      expect(NahwStageAnswer.from(const {'next_lesson': null, 'badge': null}).next, isNull);
    });

    test('fill in the blank keeps its word bank', () {
      final d = QuestionDraft.fromJson(const {
        'type': 'fill_blank',
        'body': {'text': 'عاصمة مصر {{1}}', 'bank': ['القاهرة', 'الجيزة', 'أسوان']},
        'answer': {'blanks': [{'accept': ['القاهرة']}]},
      });
      expect(d.bankOn, isTrue);
      expect(d.wordBank.toSet(), containsAll(['القاهرة', 'الجيزة', 'أسوان']));
    });

    test('late is the server measure', () {
      final s = AttendanceStudent.fromJson(const {'student_id': 1, 'student_name': 'س', 'is_attended': true, 'late_minutes': 14});
      expect(s.lateMinutes, 14);
      expect(studentLateLabel(14), 'متأخر ١٤ دقيقة');
      expect(AttendanceStudent.fromJson(const {'student_id': 1, 'student_name': 'س', 'late_minutes': null}).lateMinutes, isNull);
    });
  });

  group('parent', () {
    test('booking cards', () {
      final m = PaBookSubject.listOf(const {
        'grade_id': 9, 'price_period': 'month',
        'items': [{'subject_id': 2, 'taken': true, 'teachers': 3, 'from_price': 450.0, 'currency': 'EGP'}, {'subject_id': 5, 'taken': false, 'teachers': 1, 'from_price': null, 'currency': null}],
      })!;
      expect((m[2]!.taken, m[2]!.teachers, m[2]!.fromPrice, m[5]!.fromPrice), (true, 3, 450.0, null));
      expect(PaBookSubject.listOf(null), isNull);
    });

    test('payments, the journey and the recitation days', () {
      final p = PaPayment.tryParse(const {
        'id': 1, 'amount': 450, 'status': 'completed', 'plan': 'monthly', 'covers_from': '2026-12-01T10:00:00', 'covers_to': '2026-12-31T10:00:00',
      })!;
      expect(p.covers, contains('ديسمبر'));
      final a = PaActivity.fromReport(const {
        'monthly': {
          'attendance_log': [{'session': 'الدوال', 'course_id': 4, 'at': '2026-12-01T17:12:00', 'minutes': 48, 'late_minutes': 12}],
          'assignments': [{'title': 'تمارين', 'course_id': 4, 'on_time': false, 'at': '2026-12-02T17:00:00', 'marks': 8, 'total': 10}],
        },
      });
      expect(a.of(4), hasLength(2));
      expect((a.events.first.onTime, a.events.last.late), (false, 12));
      expect(QuranProgress.fromJson(const {'recitation_days': 24, 'recitation_days_30d': 9}).recitationDays, 24);
    });
  });

  group('teacher', () {
    test('the home: transfers and the profile review', () {
      final h = TeacherHomeExtra.fromJson(const {
        'pending_transfers': {'count': 3, 'sum': 983.0, 'currency': 'EGP', 'names': ['منى', 'سارة', 'علي']},
        'profile_review': {'status': 'pending', 'submitted_at': '2026-12-01T10:00:00', 'progress': 70, 'documents': 10, 'documents_reviewed': 7},
      });
      expect((h.transfers!.count, h.transfers!.sum, h.review!.progress, h.review!.rejected), (3, 983.0, 70, false));
      expect(h.transfers!.names, hasLength(3));
      final none = TeacherHomeExtra.fromJson(const {'pending_transfers': null, 'profile_review': null});
      expect((none.transfers, none.review), (null, null));
      expect((reviewTimeText(240), reviewTimeText(25)), ('٤ ساعات', '٢٥ دقيقة'));
    });

    test('a busy time gives the free ones', () {
      const e = ApiException(statusCode: 409, message: '', body: {
        'detail': {
          'code': 'attendees_busy',
          'busy': [{'user': {'id': 2, 'name': 'علي'}, 'items': [{'title': 'حصة', 'starts_at': '2026-12-09T17:00:00', 'ends_at': '2026-12-09T18:00:00'}]}],
          'free_slots': [{'starts_at': '2026-12-09T19:00:00', 'ends_at': '2026-12-09T20:00:00'}],
        },
      });
      expect(calBusyOf(e), hasLength(1));
      expect(calFreeSlotsOf(e).single.$1, DateTime.utc(2026, 12, 9, 19));
      expect(calFreeSlotsOf(const ApiException(statusCode: 409, message: '')), isEmpty);
    });

    test('links count their use', () {
      final l = LiveLink.fromJson(const {'url': 'https://alfheemacademy.com/live/x', 'token': 'x', 'uses': 8, 'last_used_at': '2026-12-07T10:00:00'});
      expect(liveLinkUsesText(l.uses, l.lastUsedAt), startsWith('استُخدم ٨ مرات'));
      expect(liveLinkUsesText(0, null), 'لم يُستخدم بعد');
      expect(liveLinkUsesText(null, null), isNull);
      expect(MeetingGuestLink.fromJson(const {'url': 'https://x', 'uses': 2, 'last_used_at': null})!.uses, 2);
    });

    testWidgets('the new cards fit every size', (tester) async {
      final items = CertAutoItem.listOf(const {
        'items': [
          {'course_id': 4, 'course_name': 'الرياضيات للصف الثالث الثانوي', 'course_name_en': 'Maths', 'certificate_id': 9, 'title': 'إتمام', 'template_id': null, 'on': true, 'scope': 'both'},
        ],
      });
      expect((items.single.on, items.single.scope), (true, 'both'));
      await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
          child: Column(children: [
            CertAutoView(items: items, onChanged: (_, _) {}),
            T1ProfileReviewCard(rejected: false, progress: 70, onOpen: () {}),
            T1ProfileReviewCard(rejected: true, onOpen: () {}),
            T1MoneyCard(rows: [
              T1MoneyRow(icon: Icons.receipt_long_outlined, tone: Colors.orange, title: '٣ طلبات دفع بالتحويل', subtitle: 'إيصالات تنتظر تأكيدك، ٩٨٣ جنيه', names: const ['منى', 'سارة', 'علي'], onTap: () {}),
            ]),
            T2bProposalCard(name: 'علي حسن', when: 'الأربعاء ٩:٠٠ م', onAccept: () {}, onIgnore: () {}),
          ]),
        ),
      );
    });
  });

  test('the landing editor keeps the hero first and the footer last', () {
    final c = LandingContent.fromJson(const {
      'hero': {'title_ar': '', 'title_en': '', 'line_ar': '', 'line_en': '', 'button_ar': '', 'button_en': '', 'target': 'signup'},
      'sections': [{'key': 'hero', 'visible': true}, {'key': 'faq', 'visible': false}, {'key': 'footer', 'visible': true}],
    })!;
    expect(c.shown, 2);
    expect((landingPinned('hero'), landingPinned('footer'), landingPinned('faq')), (true, true, false));
  });
}
