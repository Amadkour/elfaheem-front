// lib/features/engagement/engagement_api.dart — the student's side of V5 engagement (E4, B3, G10) and the super
// admin's settings (E5), over the server's E2 / E3 / B1 / G10 routes.
//
//   GET  /api/v1/me/course-bookmarks?limit=          {items: [{course_id, title, name_ar, name_en, image, subject,
//                                                      state, progress, done, total, last, next, streak_days, …}]}
//   POST /api/v1/courses/{id}/milestones/{m}/share   {share_url, milestone, token, coupon {code, expires_at, kind,
//                                                      value} | null}; 404 milestone_unknown · 403 not_enrolled /
//                                                      milestone_not_reached · 409 reward_cap {share_url, milestone}
//   GET|PUT /api/v1/me/engagement                    {nudges}
//   GET|PUT /api/v1/admin/engagement/settings        {inactive_days, quiet_from_min, quiet_to_min, weekly_cap,
//                                                      channels, copy_ar, copy_en, milestones "50,100",
//                                                      share_reward_rule_id, defaults}; 400 engagement_bad_value {key}
//   GET  /api/v1/games/daily                         {date, band, game | null, done, coins}
//
// The course bookmarks are asked ONCE per app run and limit (the next-lesson card after a game asks limit=1, the
// profile shelf a page of them); a play refreshes the next-lesson answer. Kill switches: engage.nudges,
// engage.share_reward, admin.engagement, games.daily, course.book.
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/courses/course_space/course_bookmark_api.dart';

const kEngageNudgesKey = 'engage.nudges';
const kEngageShareRewardKey = 'engage.share_reward';
const kAdminEngagementKey = 'admin.engagement';
const kGamesDailyKey = 'games.daily';

bool engageOff(String key) => AppConfig.disableList.contains(key);

Map<String, dynamic> _m(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
int _i(Object? v, [int d = 0]) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? d;
String _s(Object? v) => v == null ? '' : '$v';

DateTime? _utc(Object? v) {
  final d = DateTime.tryParse(_s(v));
  if (d == null) return null;
  return d.isUtc ? d : DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second);
}

// ── course bookmarks ────────────────────────────────────────────────────────

/// One course of `GET /me/course-bookmarks`: the course and its bookmark.
class CourseShelfItem {
  const CourseShelfItem({required this.mark, this.titleAr = '', this.titleEn = '', this.image = '', this.subject = ''});

  factory CourseShelfItem.fromJson(Map<String, dynamic> j) => CourseShelfItem(
        mark: CourseBookmark.fromJson(j),
        titleAr: _s(j['name_ar']).isNotEmpty ? _s(j['name_ar']) : _s(j['title']),
        titleEn: _s(j['name_en']).isNotEmpty ? _s(j['name_en']) : _s(j['title']),
        image: _s(j['image']),
        subject: _s(j['subject']),
      );

  final CourseBookmark mark;
  final String titleAr, titleEn, image, subject;

  int get courseId => mark.courseId;

  /// The course's name in the app language (the other one when it is empty).
  String get title {
    final en = AppConfig.lang == 'en';
    final a = en ? titleEn : titleAr;
    return a.isNotEmpty ? a : (en ? titleAr : titleEn);
  }

  /// 0..100, rounded.
  int get percent => (mark.progress * 100).round();
}

/// The answers of `GET /me/course-bookmarks`, kept for the app's run (one entry per limit).
class CourseBookmarksStore {
  CourseBookmarksStore._();

  static final CourseBookmarksStore instance = CourseBookmarksStore._();

  /// Replaces the request (tests, renders).
  Future<List<CourseShelfItem>> Function(int limit)? loader;

  final Map<int, List<CourseShelfItem>> _cache = {};
  final Map<int, Future<List<CourseShelfItem>>> _flight = {};

  /// The answer already in hand for [limit] (null: not asked yet).
  List<CourseShelfItem>? cached(int limit) => _cache[limit];

  /// The student's courses, most recently touched first. Never throws: a failure (or `course.book` off) answers [].
  Future<List<CourseShelfItem>> load({int limit = 1, bool force = false}) {
    if (courseBookOff()) return Future.value(const []);
    final have = _cache[limit];
    if (have != null && !force) return Future.value(have);
    return _flight[limit] ??= _fetch(limit).whenComplete(() {
      _flight.remove(limit); // a block: returning the removed future would make whenComplete wait on itself
    });
  }

  Future<List<CourseShelfItem>> _fetch(int limit) async {
    try {
      final items = await (loader ?? const EngagementApi().courseBookmarks)(limit);
      _cache[limit] = items;
      return items;
    } catch (_) {
      return _cache[limit] ?? const [];
    }
  }

  /// Forgets every answer (a sign-out, tests).
  void clear() {
    _cache.clear();
    _flight.clear();
  }
}

// ── milestone share ─────────────────────────────────────────────────────────

class MilestoneCoupon {
  const MilestoneCoupon({required this.code, this.expiresAt, this.kind = 'coupon_percent', this.value = 0});

  static MilestoneCoupon? maybe(Object? v) {
    final j = _m(v);
    final code = _s(j['code']);
    if (code.isEmpty) return null;
    return MilestoneCoupon(code: code, expiresAt: _utc(j['expires_at']), kind: _s(j['kind']), value: (j['value'] as num?)?.toDouble() ?? 0);
  }

  final String code;
  final DateTime? expiresAt;

  /// `coupon_percent` | `coupon_fixed` (or the server's own kind name).
  final String kind;
  final double value;

  bool get percent => kind.contains('percent');

  /// "10" for 10.0, "12.5" otherwise.
  String get valueText => value == value.roundToDouble() ? value.toInt().toString() : value.toString();
}

class MilestoneShare {
  const MilestoneShare({required this.shareUrl, required this.milestone, this.token = '', this.coupon, this.capped = false});

  factory MilestoneShare.fromJson(Map<String, dynamic> j, {bool capped = false}) => MilestoneShare(
        shareUrl: _s(j['share_url']),
        milestone: _i(j['milestone']),
        token: _s(j['token']),
        coupon: capped ? null : MilestoneCoupon.maybe(j['coupon']),
        capped: capped,
      );

  final String shareUrl;
  final int milestone;
  final String token;
  final MilestoneCoupon? coupon;

  /// 409 reward_cap: the month's rewards are used up; the share still works, with no coupon.
  final bool capped;
}

// ── admin settings ──────────────────────────────────────────────────────────

/// The milestone sets the server accepts (features/engagement/settings_milestones.py MILESTONE_CHOICES).
const kMilestoneChoices = ['50,100', '25,50,75,100', '25,50,100', '50,75,100', '25,100', '75,100', '50', '100'];
const kEngageChannels = ['both', 'push', 'in_app'];
const kCopyMax = 300;

/// The ranges of the number settings (features/engagement/settings.py).
const kEngageRanges = <String, (int, int)>{
  'inactive_days': (1, 30),
  'quiet_from_min': (0, 1439),
  'quiet_to_min': (0, 1439),
  'weekly_cap': (1, 7),
};

class EngagementSettings {
  const EngagementSettings({
    this.inactiveDays = 3,
    this.quietFromMin = 21 * 60,
    this.quietToMin = 9 * 60,
    this.weeklyCap = 2,
    this.channels = 'both',
    this.copyAr = '',
    this.copyEn = '',
    this.milestones = '50,100',
    this.shareRewardRuleId = 0,
    this.defaults = const {},
  });

  factory EngagementSettings.fromJson(Map<String, dynamic> j) {
    final ms = j['milestones'];
    return EngagementSettings(
      inactiveDays: _i(j['inactive_days'], 3),
      quietFromMin: _i(j['quiet_from_min'], 21 * 60),
      quietToMin: _i(j['quiet_to_min'], 9 * 60),
      weeklyCap: _i(j['weekly_cap'], 2),
      channels: kEngageChannels.contains(j['channels']) ? '${j['channels']}' : 'both',
      copyAr: _s(j['copy_ar']),
      copyEn: _s(j['copy_en']),
      milestones: ms is List ? ms.join(',') : (_s(ms).isEmpty ? '50,100' : _s(ms).replaceAll(' ', '')),
      shareRewardRuleId: _i(j['share_reward_rule_id']),
      defaults: _m(j['defaults']),
    );
  }

  final int inactiveDays, quietFromMin, quietToMin, weeklyCap, shareRewardRuleId;
  final String channels, copyAr, copyEn, milestones;
  final Map<String, dynamic> defaults;

  Map<String, dynamic> toJson() => {
        'inactive_days': inactiveDays,
        'quiet_from_min': quietFromMin,
        'quiet_to_min': quietToMin,
        'weekly_cap': weeklyCap,
        'channels': channels,
        'copy_ar': copyAr.trim(),
        'copy_en': copyEn.trim(),
        'milestones': milestones,
        'share_reward_rule_id': shareRewardRuleId,
      };

  EngagementSettings copyWith({
    int? inactiveDays,
    int? quietFromMin,
    int? quietToMin,
    int? weeklyCap,
    String? channels,
    String? copyAr,
    String? copyEn,
    String? milestones,
    int? shareRewardRuleId,
  }) =>
      EngagementSettings(
        inactiveDays: inactiveDays ?? this.inactiveDays,
        quietFromMin: quietFromMin ?? this.quietFromMin,
        quietToMin: quietToMin ?? this.quietToMin,
        weeklyCap: weeklyCap ?? this.weeklyCap,
        channels: channels ?? this.channels,
        copyAr: copyAr ?? this.copyAr,
        copyEn: copyEn ?? this.copyEn,
        milestones: milestones ?? this.milestones,
        shareRewardRuleId: shareRewardRuleId ?? this.shareRewardRuleId,
        defaults: defaults,
      );

  /// The keys whose value the server would refuse (400 engagement_bad_value), each with nothing more to say: the
  /// page names the field.
  Set<String> problems() {
    bool out(String k, int v) {
      final r = kEngageRanges[k]!;
      return v < r.$1 || v > r.$2;
    }

    bool badCopy(String v) => v.trim().isEmpty || v.length > kCopyMax;
    return {
      if (out('inactive_days', inactiveDays)) 'inactive_days',
      if (out('quiet_from_min', quietFromMin)) 'quiet_from_min',
      if (out('quiet_to_min', quietToMin)) 'quiet_to_min',
      if (out('weekly_cap', weeklyCap)) 'weekly_cap',
      if (!kEngageChannels.contains(channels)) 'channels',
      if (badCopy(copyAr)) 'copy_ar',
      if (badCopy(copyEn)) 'copy_en',
      if (!kMilestoneChoices.contains(milestones)) 'milestones',
      if (shareRewardRuleId < 0) 'share_reward_rule_id',
    };
  }
}

// ── the daily challenge ─────────────────────────────────────────────────────

class GamesDaily {
  const GamesDaily({this.date = '', this.band = '', this.game, this.done = false, this.coins = 0});

  factory GamesDaily.fromJson(Map<String, dynamic> j) {
    final g = j['game'];
    return GamesDaily(
      date: _s(j['date']),
      band: _s(j['band']),
      game: g is Map ? Map<String, dynamic>.from(g) : null,
      done: j['done'] == true,
      coins: _i(j['coins']),
    );
  }

  final String date, band;

  /// Today's level as the catalog lists it (null: nothing to play today).
  final Map<String, dynamic>? game;
  final bool done;
  final int coins;
}

// ── the calls ───────────────────────────────────────────────────────────────

class EngagementApi {
  const EngagementApi();

  ApiClient get _api => ApiClient();

  Future<List<CourseShelfItem>> courseBookmarks(int limit) async {
    final r = _m(await _api.get('/api/v1/me/course-bookmarks', queryParams: {'limit': limit}));
    return [
      for (final e in (r['items'] as List? ?? const []))
        if (e is Map) CourseShelfItem.fromJson(Map<String, dynamic>.from(e)),
    ];
  }

  /// Shares milestone [m] of [courseId]. A 409 reward_cap answers the share without a coupon ([MilestoneShare.capped]);
  /// any other refusal throws [ApiException].
  Future<MilestoneShare> shareMilestone(int courseId, int m) async {
    try {
      return MilestoneShare.fromJson(_m(await _api.post('/api/v1/courses/$courseId/milestones/$m/share')));
    } catch (e) {
      final err = ApiException.from(e);
      if (err.code == 'reward_cap') {
        final detail = _m(ApiException.asMap(err.body)?['detail']);
        return MilestoneShare.fromJson({'milestone': m, ...detail}, capped: true);
      }
      throw err;
    }
  }

  Future<bool> nudges() async => _m(await _api.get('/api/v1/me/engagement'))['nudges'] != false;

  Future<bool> setNudges(bool on) async =>
      _m(await _api.put('/api/v1/me/engagement', body: {'nudges': on}))['nudges'] != false;

  Future<EngagementSettings> adminSettings() async =>
      EngagementSettings.fromJson(_m(await _api.get('/api/v1/admin/engagement/settings')));

  Future<EngagementSettings> saveAdminSettings(EngagementSettings s) async =>
      EngagementSettings.fromJson(_m(await _api.put('/api/v1/admin/engagement/settings', body: s.toJson())));

  Future<GamesDaily> daily() async => GamesDaily.fromJson(_m(await _api.get('/api/v1/games/daily')));
}
