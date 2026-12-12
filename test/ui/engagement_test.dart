// V5 E4 / E5 / B3 / G9 / G10 (front): the next-lesson card after a game, the milestone share sheet and its coupon,
// the come-back opt-out, the admin engagement settings, AppNavigator's games target, the profile's course books
// shelf, the daily challenge card and the level wizard's course mode.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppButton, AppSwitch;
import 'package:flutter_education_app/features/admin/engagement/admin_engagement_page.dart';
import 'package:flutter_education_app/features/admin/modules/module_settings_api.dart';
import 'package:flutter_education_app/features/admin/rewards/admin_rewards_api.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/courses/course_space/course_bookmark_api.dart';
import 'package:flutter_education_app/features/engagement/engagement_api.dart';
import 'package:flutter_education_app/features/engagement/milestone_share.dart';
import 'package:flutter_education_app/features/engagement/next_lesson_card.dart';
import 'package:flutter_education_app/features/engagement/nudges_tile.dart';
import 'package:flutter_education_app/features/games/admin/v4/level_wizard.dart' show LevelDraft;
import 'package:flutter_education_app/features/games/games_models.dart' show gameBadgeIcon;
import 'package:flutter_education_app/features/games/learner/daily_challenge_card.dart';
import 'package:flutter_education_app/features/profile/course_book_shelf.dart';
import 'package:flutter_education_app/main.dart' show navigatorKey;
import 'package:flutter_education_app/utils/widget/app_navigator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import 'layout_harness.dart';

CourseShelfItem _item(int id, {String title = 'Algebra', String? next = 'Fractions', int progress = 40, String image = ''}) =>
    CourseShelfItem.fromJson({
      'course_id': id,
      'title': title,
      'name_ar': title,
      'name_en': title,
      'image': image,
      'state': 'continue',
      'progress': progress,
      'done': 4,
      'total': 10,
      'next': next == null ? null : {'session_id': 9, 'material_id': 3, 'kind': 'material', 'title': next},
    });

MilestoneShare _share({bool coupon = true, bool capped = false}) => MilestoneShare.fromJson({
      'share_url': 'https://alfheemacademy.com/s/ms/abc123',
      'milestone': 50,
      'token': 'abc123',
      'coupon': coupon ? {'code': 'MS-7Q2K', 'expires_at': '2026-12-04T10:00:00', 'kind': 'coupon_percent', 'value': 10} : null,
    }, capped: capped);

class _Nudges extends EngagementApi {
  _Nudges();
  final puts = <bool>[];
  @override
  Future<bool> nudges() async => true;
  @override
  Future<bool> setNudges(bool on) async {
    puts.add(on);
    return on;
  }
}

class _Admin extends EngagementApi {
  _Admin();
  final saves = <EngagementSettings>[];
  @override
  Future<EngagementSettings> adminSettings() async => EngagementSettings.fromJson({
        'inactive_days': 3,
        'quiet_from_min': 1260,
        'quiet_to_min': 540,
        'weekly_cap': 2,
        'channels': 'both',
        'copy_ar': 'اشتقنا إليك!',
        'copy_en': 'We miss you!',
        'milestones': '50,100',
        'share_reward_rule_id': 0,
      });
  @override
  Future<EngagementSettings> saveAdminSettings(EngagementSettings s) async {
    saves.add(s);
    return s;
  }
}

class _Rules extends AdminRewardsApi {
  @override
  Future<List<RewardRule>> rules() async => const [RewardRule(id: 5, trigger: 'milestone', value: 10, active: true)];
}

class _Modules extends ModuleSettingsApi {
  const _Modules();
  @override
  Future<ModuleResult<ModuleView>> load(String module, String scope, String? scopeKey) async => ModuleResult(ModuleView.from({
        'module': 'games',
        'scope': 'platform',
        'values': {'parent_summary': true},
        'effective': {'parent_summary': true},
        'defaults': {'parent_summary': true},
        'fields': [
          {'key': 'parent_summary', 'type': 'bool', 'default': true},
        ],
      }));
}

Future<MyAuthProvider> _student() async {
  final storage = await StorageService.getInstance();
  await storage.saveUser({'id': 7, 'name': 'Sara Ahmed', 'gmail': 's@example.com', 'role': 'student'});
  return MyAuthProvider(storage: storage);
}

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);

  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    CourseBookmarksStore.instance
      ..clear()
      ..loader = null
      ..userOf = null;
    milestoneShareCall = null;
    resetMilestoneList();
  });

  // a student signed in, a page whose context offers the share; returns that context
  Future<BuildContext> offerHost(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 2400); // the whole sheet built (its body is a lazy list)
    addTearDown(tester.view.reset);
    final auth = await _student();
    late BuildContext ctx;
    await tester.pumpWidget(ChangeNotifierProvider<MyAuthProvider>.value(
      value: auth,
      child: layoutHost(Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      })),
    ));
    return ctx;
  }

  Widget coupon(Map<String, dynamic> j) => SingleChildScrollView(child: MilestoneCouponView(coupon: MilestoneCoupon.maybe(j)!));

  group('next lesson after a game (E4a)', () {
    testWidgets('opens the course of the latest bookmark', (tester) async {
      CourseBookmarksStore.instance.loader = (limit) async => [_item(42)];
      int? opened;
      await tester.pumpWidget(layoutHost(GameNextLessonCard(onOpen: (_, id) => opened = id)));
      await tester.pump();
      expect(find.text('Ready for the next lesson: Fractions?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('v5.engage.next_lesson.open')));
      expect(opened, 42);
    });

    testWidgets('nothing without a next step, or with course.book off', (tester) async {
      CourseBookmarksStore.instance.loader = (limit) async => [_item(42, next: null)];
      await tester.pumpWidget(layoutHost(const GameNextLessonCard()));
      await tester.pump();
      expect(find.byKey(const ValueKey('v5.engage.next_lesson')), findsNothing);

      CourseBookmarksStore.instance
        ..clear()
        ..loader = (limit) async => [_item(42)];
      AppConfig.disableList = [kCourseBookFeature];
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(layoutHost(const GameNextLessonCard()));
      await tester.pump();
      expect(find.byKey(const ValueKey('v5.engage.next_lesson')), findsNothing);
    });

    testWidgets('layout', (tester) async {
      await expectNoLayoutErrors(
          tester, () => const NextLessonCardView(lesson: 'Adding fractions with different denominators', course: 'Mathematics, grade 5', percent: 40));
    });
  });

  group('milestone share (E4b)', () {
    test('the share text carries the deep link; the highest milestone not offered', () {
      final s = milestoneShareText(course: 'Algebra', milestone: 50, url: 'https://alfheemacademy.com/s/ms/abc123');
      expect(s, contains('https://alfheemacademy.com/s/ms/abc123'));
      expect(s, contains('Algebra'));
      expect(milestoneToOffer(55, {}), 50);
      expect(milestoneToOffer(100, {50}), 100);
      expect(milestoneToOffer(100, {100, 50}), isNull);
      expect(milestoneToOffer(40, {}), isNull);
      // a refused (remembered) milestone never blocks a lower one
      expect(milestoneToOffer(100, {100}), 50);
      // the server's own list
      expect(milestoneToOffer(80, {}, [25, 75]), 75);
      expect(milestoneToOffer(80, {75}, [25, 75]), 25);
      expect(milestoneToOffer(20, {}, [25, 75]), isNull);
      expect(milestoneShareFileName(50), endsWith('-50.png'));
      expect(milestoneShareFileName(50), isNot(contains(' ')));
    });

    testWidgets('404 milestone_unknown names the list: the next one is asked at once', (tester) async {
      final ctx = await offerHost(tester);
      final asked = <int>[];
      milestoneShareCall = (cid, m) async {
        asked.add(m);
        if (m == 50) {
          throw ApiException(message: 'x', statusCode: 404, code: 'milestone_unknown', body: {
            'detail': {'code': 'milestone_unknown', 'milestones': [25, 75]},
          });
        }
        return MilestoneShare.fromJson({'share_url': 'https://alfheemacademy.com/s/ms/q', 'milestone': m, 'created': true});
      };
      offerMilestoneShare(ctx, 7, 0.8, courseTitle: 'Algebra');
      await tester.pumpAndSettle();
      expect(asked, [50, 75]);
      expect(milestoneList, [25, 75]);
      expect(find.byKey(const ValueKey('v5.engage.ms.card')), findsOneWidget);
    });

    testWidgets('created == false: remembered, no sheet', (tester) async {
      final ctx = await offerHost(tester);
      var calls = 0;
      milestoneShareCall = (cid, m) async {
        calls++;
        return MilestoneShare.fromJson({'share_url': 'https://alfheemacademy.com/s/ms/q', 'milestone': m, 'created': false});
      };
      offerMilestoneShare(ctx, 7, 0.55, courseTitle: 'Algebra');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('v5.engage.ms.card')), findsNothing);
      expect(await MilestoneMemory.offered(7, 7), contains(50));
      offerMilestoneShare(ctx, 7, 0.55, courseTitle: 'Algebra');
      await tester.pumpAndSettle();
      expect(calls, 1);
    });

    testWidgets('409 reward_cap: the sheet opens once, then ONE quiet coupon retry', (tester) async {
      final ctx = await offerHost(tester);
      var calls = 0;
      milestoneShareCall = (cid, m) async {
        calls++;
        return _share(coupon: false, capped: true);
      };
      offerMilestoneShare(ctx, 7, 0.55, courseTitle: 'Algebra');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('v5.engage.ms.card')), findsOneWidget);
      expect(await MilestoneMemory.offered(7, 7), contains(50));
      expect(await MilestoneMemory.couponRetry(7, 7), contains(50));
      await tester.tap(find.byKey(const ValueKey('v5.engage.ms.close')));
      await tester.pumpAndSettle();
      offerMilestoneShare(ctx, 7, 0.55, courseTitle: 'Algebra');
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(find.byKey(const ValueKey('v5.engage.ms.card')), findsNothing);
    });

    testWidgets('no coupon: remembered, ONE quiet retry later with no sheet', (tester) async {
      final ctx = await offerHost(tester);
      var calls = 0;
      milestoneShareCall = (cid, m) async {
        calls++;
        return _share(coupon: false);
      };
      offerMilestoneShare(ctx, 7, 0.55, courseTitle: 'Algebra');
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(await MilestoneMemory.couponRetry(7, 7), {50});
      await tester.tap(find.byKey(const ValueKey('v5.engage.ms.close')));
      await tester.pumpAndSettle();
      offerMilestoneShare(ctx, 7, 0.55, courseTitle: 'Algebra'); // the retry: no sheet
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(find.byKey(const ValueKey('v5.engage.ms.card')), findsNothing);
      offerMilestoneShare(ctx, 7, 0.55, courseTitle: 'Algebra'); // only once
      await tester.pumpAndSettle();
      expect(calls, 2);
    });

    testWidgets('the page is covered: no sheet, nothing remembered', (tester) async {
      final ctx = await offerHost(tester);
      Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('lesson'))));
      await tester.pumpAndSettle();
      milestoneShareCall = (cid, m) async => _share();
      offerMilestoneShare(ctx, 7, 0.55, courseTitle: 'Algebra');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('v5.engage.ms.card')), findsNothing);
      expect(await MilestoneMemory.offered(7, 7), isEmpty);
    });

    test('coupon kinds: an unknown kind is no coupon', () {
      expect(MilestoneCoupon.maybe({'code': 'X', 'kind': 'voucher', 'value': 5}), isNull);
      expect(MilestoneCoupon.maybe(null), isNull);
      final c = MilestoneCoupon.maybe({'code': 'X', 'kind': 'coupon_fixed', 'value': 30, 'currency': 'EGP'})!;
      expect(c.kind, 'fixed');
      expect(c.copyable, isFalse); // no end date: never a code to copy
    });

    testWidgets('coupon kinds: percent with its cap, fixed in its currency, points, locked, no expiry', (tester) async {
      await tester.pumpWidget(layoutHost(coupon({
        'code': 'MS-1', 'expires_at': '2026-12-04T10:00:00', 'kind': 'coupon_percent', 'value': 10, 'max_discount': 100,
        'currency': 'EGP', 'status': 'active',
      })));
      expect(find.text('10% off your next course, up to 100 EGP'), findsOneWidget);
      expect(find.text('MS-1'), findsOneWidget);

      await tester.pumpWidget(layoutHost(coupon({
        'code': 'MS-2', 'expires_at': '2026-12-04T10:00:00', 'kind': 'coupon_fixed', 'value': 30, 'currency': 'EGP',
      })));
      expect(find.text('30 EGP off your next course'), findsOneWidget);
      expect(find.byKey(const ValueKey('v5.engage.ms.copy')), findsOneWidget);

      await tester.pumpWidget(layoutHost(coupon({'kind': 'points', 'value': 50})));
      expect(find.text('50 points added to your balance'), findsOneWidget);
      expect(find.byKey(const ValueKey('v5.engage.ms.code')), findsNothing);

      await tester.pumpWidget(layoutHost(coupon({
        'code': 'MS-3', 'expires_at': '2026-12-04T10:00:00', 'kind': 'coupon_percent', 'value': 10, 'status': 'locked',
        'unlock': {'need': 3, 'have': 1},
      })));
      expect(find.text('Your coupon unlocks after 3 friends join through your link'), findsOneWidget);
      expect(find.byKey(const ValueKey('v5.engage.ms.code')), findsNothing);

      await tester.pumpWidget(layoutHost(coupon({'code': 'MS-4', 'kind': 'coupon_percent', 'value': 10})));
      expect(find.byKey(const ValueKey('v5.engage.ms.code')), findsNothing);
      expect(find.byKey(const ValueKey('v5.engage.ms.ends')), findsNothing);
    });

    testWidgets('the coupon is shown once, with its expiry', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1400, 2400); // the whole sheet built (its body is a lazy list)
      addTearDown(tester.view.reset);
      final auth = await _student();
      var calls = 0;
      (int, int)? asked;
      milestoneShareCall = (cid, m) async {
        calls++;
        asked = (cid, m);
        return _share();
      };
      late BuildContext ctx;
      await tester.pumpWidget(ChangeNotifierProvider<MyAuthProvider>.value(
        value: auth,
        child: layoutHost(Builder(builder: (c) {
          ctx = c;
          return const SizedBox();
        })),
      ));
      // the first visit past 50 %
      offerMilestoneShare(ctx, 7, 0.55, courseTitle: 'Algebra');
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(asked, (7, 50));
      expect(find.byKey(const ValueKey('v5.engage.ms.coupon')), findsOneWidget);
      expect(find.text('MS-7Q2K'), findsOneWidget);
      expect(find.byKey(const ValueKey('v5.engage.ms.ends')), findsOneWidget);
      expect(find.textContaining('10% off'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('v5.engage.ms.close')));
      await tester.pumpAndSettle();
      // the next visit: remembered, the server is not asked again and nothing opens
      offerMilestoneShare(ctx, 7, 0.6, courseTitle: 'Algebra');
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(find.byKey(const ValueKey('v5.engage.ms.coupon')), findsNothing);
    });

    test('409 reward_cap answers the share without a coupon', () async {
      final fake = FakeApi({
        'POST /api/v1/courses/7/milestones/50/share': (_) => const FakeResponse(409, {
              'detail': {'code': 'reward_cap', 'message': 'x', 'share_url': 'https://alfheemacademy.com/s/ms/zz', 'milestone': 50},
            }),
      }, latency: Duration.zero)
        ..install();
      addTearDown(fake.uninstall);
      await ApiClient.instance.saveTokens(access: 'a', refresh: 'r');
      final s = await const EngagementApi().shareMilestone(7, 50);
      expect(s.capped, isTrue);
      expect(s.coupon, isNull);
      expect(s.shareUrl, 'https://alfheemacademy.com/s/ms/zz');
    });

    testWidgets('reward_cap: the share still works, a note instead of the coupon', (tester) async {
      await tester.pumpWidget(layoutHost(MilestoneShareSheet(share: _share(coupon: false, capped: true), course: 'Algebra', student: 'Sara')));
      await tester.pump();
      expect(find.byKey(const ValueKey('v5.engage.ms.coupon')), findsNothing);
      expect(find.byKey(const ValueKey('v5.engage.ms.share')), findsOneWidget);
      expect(find.text('This month\'s rewards are used up. Your share still counts.'), findsOneWidget);
    });

    testWidgets('layout: every coupon kind', (tester) async {
      for (final j in [
        {'kind': 'points', 'value': 1500},
        {'kind': 'coupon_percent', 'value': 10, 'status': 'locked', 'unlock': {'need': 12}},
        {'code': 'MS-7Q2K', 'kind': 'coupon_fixed', 'value': 1250.5, 'currency': 'EGP', 'expires_at': '2026-12-04T10:00:00'},
      ]) {
        await expectNoLayoutErrors(tester, () => coupon(j));
      }
    });

    testWidgets('layout: sheet with a coupon, and the card', (tester) async {
      await expectNoLayoutErrors(tester,
          () => SingleChildScrollView(child: MilestoneShareSheet(share: _share(), course: 'Mathematics for the fifth grade, second term', student: 'Sara')));
      await expectNoLayoutErrors(tester,
          () => const MilestoneShareCard(course: 'Algebra', milestone: 100, student: 'Sara', url: 'https://alfheemacademy.com/s/ms/abc123', logoUrl: ''));
    });
  });

  group('come-back opt-out (E4c)', () {
    testWidgets('the switch sends PUT /me/engagement', (tester) async {
      final api = _Nudges();
      await tester.pumpWidget(layoutHost(EngagementNudgesTile(api: api)));
      await tester.pump();
      await tester.tap(find.descendant(of: find.byKey(const ValueKey('v5.engage.nudges')), matching: find.byType(AppSwitch)));
      await tester.pump();
      expect(api.puts, [false]);
    });

    testWidgets('hidden by engage.nudges; layout', (tester) async {
      AppConfig.disableList = [kEngageNudgesKey];
      await tester.pumpWidget(layoutHost(EngagementNudgesTile(api: _Nudges())));
      await tester.pump();
      expect(find.text('Reminders to come back and play'), findsNothing);
      // neutral words: the cap and the quiet hours are the super admin's to set, the row promises neither
      expect('v5_engage_nudges_sub'.tr, isNot(contains('twice')));
      expect('v5_engage_nudges_sub'.tr, isNot(contains('night')));
      AppConfig.disableList = [];
      await expectNoLayoutErrors(tester, () => EngagementNudgesTile(api: _Nudges()));
    });
  });

  group('admin engagement settings (E5)', () {
    test('validation follows the server ranges', () {
      const ok = EngagementSettings(copyAr: 'أ', copyEn: 'a');
      expect(ok.problems(), isEmpty);
      expect(ok.copyWith(inactiveDays: 0).problems(), {'inactive_days'});
      expect(ok.copyWith(weeklyCap: 8).problems(), {'weekly_cap'});
      expect(ok.copyWith(quietFromMin: 1440).problems(), {'quiet_from_min'});
      expect(ok.copyWith(copyEn: ' ').problems(), {'copy_en'});
      expect(ok.copyWith(copyAr: 'x' * 301).problems(), {'copy_ar'});
      expect(ok.copyWith(milestones: '10,20').problems(), {'milestones'});
      expect(EngagementSettings.fromJson({'milestones': [50, 100]}).milestones, '50,100');
    });

    testWidgets('a refused value is named and nothing is sent', (tester) async {
      final api = _Admin();
      await tester.pumpWidget(layoutHost(AdminEngagementPage(api: api, rewards: _Rules(), modules: const _Modules())));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('v5.engage.admin.preview')), findsOneWidget);
      expect(find.text('We miss you!'), findsWidgets);
      await tester.enterText(find.descendant(of: find.byKey(const ValueKey('v5.engage.admin.copy_en')), matching: find.byType(EditableText)), '');
      await tester.pump();
      tester.widget<AppButton>(find.byKey(const ValueKey('v5.engage.admin.save'))).onPressed!();
      await tester.pump();
      expect(api.saves, isEmpty);
      expect(find.byKey(const ValueKey('v5.engage.admin.err.copy_en')), findsOneWidget);
      // fixed → saved
      await tester.enterText(find.descendant(of: find.byKey(const ValueKey('v5.engage.admin.copy_en')), matching: find.byType(EditableText)), 'Come back!');
      await tester.pump();
      tester.widget<AppButton>(find.byKey(const ValueKey('v5.engage.admin.save'))).onPressed!();
      await tester.pumpAndSettle();
      expect(api.saves.single.copyEn, 'Come back!');
      await tester.pump(const Duration(seconds: 5));
    });

    test('the reward picker lists only the rules the server accepts', () {
      expect(engageRuleEligible(const RewardRule(id: 1, trigger: 'milestone', rewardKind: 'coupon_percent')), isTrue);
      expect(engageRuleEligible(const RewardRule(id: 2, trigger: 'milestone', rewardKind: 'coupon_fixed')), isTrue);
      expect(engageRuleEligible(const RewardRule(id: 3, trigger: 'milestone', rewardKind: 'points')), isFalse);
      expect(engageRuleEligible(const RewardRule(id: 4, trigger: 'champion_weekly')), isFalse);
      expect(engageRuleEligible(const RewardRule(id: 5, trigger: 'milestone', unlockReferrals: 3)), isFalse);
    });

    testWidgets('layout', (tester) async {
      await expectNoLayoutErrors(tester, () => AdminEngagementPage(api: _Admin(), rewards: _Rules(), modules: const _Modules()), scaffold: false);
    });
  });

  group('AppNavigator games target (E4d)', () {
    testWidgets('module games and an engagement_nudge push switch to the Games tab', (tester) async {
      final auth = await _student();
      await ApiClient.instance.saveTokens(access: 'a', refresh: 'r');
      await tester.pumpWidget(ChangeNotifierProvider<MyAuthProvider>.value(
        value: auth,
        child: MaterialApp(navigatorKey: navigatorKey, home: const SizedBox()),
      ));
      // run each open up to its tab switch (the deferred parts it may await never load in a test)
      Future<void> run(FutureOr<void> Function() open) async {
        AppNavigator.requestedTab.value = null;
        unawaited(Future.sync(open));
        for (var i = 0; i < 10; i++) {
          await tester.idle();
        }
      }

      await run(() => AppNavigator.openModule('games'));
      expect(AppNavigator.requestedTab.value, 'games');
      await run(() => AppNavigator.openFromPush({'type': 'engagement_nudge'}));
      expect(AppNavigator.requestedTab.value, 'games');
      AppNavigator.requestedTab.value = null;
    });
  });

  group('course books shelf (B3)', () {
    test('kept for one account: another user never reads it, a sign-out clears it', () async {
      var user = 1;
      CourseBookmarksStore.instance
        ..userOf = (() => user)
        ..loader = (limit) async => [_item(3)];
      await CourseBookmarksStore.instance.load(limit: 12);
      expect(CourseBookmarksStore.instance.cached(12), isNotNull);
      user = 2;
      expect(CourseBookmarksStore.instance.cached(12), isNull);
      await CourseBookmarksStore.instance.load(limit: 12);
      CourseBookmarksStore.instance.clear(); // ProfileProvider.logout / deleteAccount
      expect(CourseBookmarksStore.instance.cached(12), isNull);
      final src = File('lib/features/profile/profile_provider.dart').readAsStringSync();
      expect('CourseBookmarksStore.instance.clear()'.allMatches(src).length, 2);
    });

    testWidgets('draws the kept answer, then asks again', (tester) async {
      var calls = 0;
      CourseBookmarksStore.instance.loader = (limit) async {
        calls++;
        return [_item(3, title: calls == 1 ? 'Physics' : 'Chemistry')];
      };
      await CourseBookmarksStore.instance.load(limit: kProfileShelfLimit);
      await tester.pumpWidget(layoutHost(SingleChildScrollView(child: ProfileCourseBookShelf(onOpen: (_, _) {}))));
      expect(find.byKey(const ValueKey('v5.book.shelf')), findsOneWidget); // the first frame, from the cache
      await tester.pump();
      await tester.pump();
      expect(calls, 2);
    });

    testWidgets('one book per course, opens it; empty hides the shelf', (tester) async {
      CourseBookmarksStore.instance.loader = (limit) async => [_item(3, title: 'Physics'), _item(4, title: 'Arabic grammar', progress: 100)];
      int? opened;
      await tester.pumpWidget(layoutHost(SingleChildScrollView(child: ProfileCourseBookShelf(onOpen: (_, id) => opened = id))));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('v5.book.shelf')), findsOneWidget);
      await tester.tap(find.textContaining('Arabic grammar').first); // a spine of the bookcase
      expect(opened, 4);

      CourseBookmarksStore.instance
        ..clear()
        ..loader = (limit) async => const [];
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(layoutHost(const ProfileCourseBookShelf()));
      await tester.pump();
      expect(find.byKey(const ValueKey('v5.book.shelf')), findsNothing);
    });

    testWidgets('layout', (tester) async {
      await expectNoLayoutErrors(
          tester,
          () => SingleChildScrollView(
              child: ProfileBookShelfCard(items: [
                for (var i = 1; i <= 6; i++) _item(i, title: 'Course number $i with a long name', progress: i * 15),
              ])));
    });
  });

  group('daily challenge (G10)', () {
    Map<String, dynamic> game() => {'id': 11, 'engine': 'quiz', 'title_ar': 'تحدي الكسور', 'title_en': 'Fractions challenge'};

    testWidgets('to play: Play opens the level; done: a check, no button; no level: nothing', (tester) async {
      Map<String, dynamic>? played;
      await tester.pumpWidget(layoutHost(GamesDailyCard(
        loader: () async => GamesDaily.fromJson({'date': '2026-12-01', 'game': game(), 'done': false, 'coins': 10}),
        onPlay: (_, g) => played = g,
      )));
      await tester.pump();
      expect(find.text('Fractions challenge'), findsOneWidget);
      expect(find.text('Win 10 coins'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('v5.games.daily.play')));
      expect(played?['id'], 11);

      await tester.pumpWidget(layoutHost(GamesDailyCard(
        key: const ValueKey('done'),
        loader: () async => GamesDaily.fromJson({'game': game(), 'done': true, 'coins': 10}),
      )));
      await tester.pump();
      expect(find.byKey(const ValueKey('v5.games.daily.play')), findsNothing);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

      await tester.pumpWidget(layoutHost(GamesDailyCard(key: const ValueKey('none'), loader: () async => GamesDaily.fromJson({'game': null}))));
      await tester.pump();
      expect(find.byKey(const ValueKey('v5.games.daily')), findsNothing);
    });

    testWidgets('layout', (tester) async {
      await expectNoLayoutErrors(tester, () => const DailyChallengeView(title: 'A very long daily challenge name for the fractions unit', coins: 10));
      await expectNoLayoutErrors(tester, () => const DailyChallengeView(title: 'Fractions', coins: 10, done: true));
    });

    test('the Islamic badge icons', () {
      expect(gameBadgeIcon('book'), Icons.menu_book_rounded);
      expect(gameBadgeIcon('school'), Icons.school_rounded);
      expect(gameBadgeIcon('flame'), Icons.local_fire_department_rounded);
    });
  });

  test('level wizard: a course level draws from the course (G9)', () {
    final d = LevelDraft(template: 'rocket_shooter', subjectId: 2, mode: 'course', courseId: 31);
    expect(d.itemSource(), {'mode': 'course', 'course_id': 31, 'count': 8});
    expect(d.stepProblem(1), isNull);
    d.courseId = null;
    expect(d.stepProblem(1), isNotNull);
    d.dispose();
  });
}
