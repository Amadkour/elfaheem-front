// The fields the server started to send for the redesigned screens, read from payloads shaped like its real answers
// (design-match need_*.md, "Server answer").
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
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
      await expectNoLayoutErrors(tester, () => GamesProgressView(report: report));
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(layoutHost(GamesProgressView(report: report)));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('آخر ٣٠ يومًا').first);
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(find.textContaining('٤٦'), findsWidgets);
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
}
