// The Projects Showcase parsers (lib/features/org/showcase/sc_models.dart) against REAL server answers
// (test/fixtures/payloads/showcase_*.json, written by ../back/tests/contract/dump_payloads.py from the
// showcase e2e harnesses: showcase_core, showcase_curation, showcase_media, showcase_privacy).
//
// The card's `team` is an object `{count, names, line_ar, line_en}`, its `level` an object `{key, label_ar,
// label_en}`, its cover `cover_thumb_url`; the project page's people are `team_members`; the board's review data
// sits under `review`; the facets are objects. A parser reading another name would default silently: this fails.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/org/showcase/sc_models.dart';
import 'package:flutter_test/flutter_test.dart';

const _dir = 'test/fixtures/payloads';

Map<String, dynamic> _fx(String name) {
  final f = File('$_dir/$name.json');
  expect(f.existsSync(), isTrue, reason: '$name.json missing: run ../back/tests/contract/dump_payloads.py showcase_core …');
  return Map<String, dynamic>.from(jsonDecode(f.readAsStringSync())['payload'] as Map);
}

Map<String, dynamic> _m(dynamic v) => Map<String, dynamic>.from(v as Map);

void _keys(Map<String, dynamic> j, Iterable<String> keys, String where) {
  for (final k in keys) {
    expect(j.containsKey(k), isTrue, reason: '$where: the server sends no "$k" — keys: ${j.keys}');
  }
}

/// Every card field the parser reads equals the JSON.
void _card(Map<String, dynamic> j, ScCard c, String where) {
  _keys(j, ['id', 'title', 'summary', 'cover_thumb_url', 'year', 'program', 'level', 'tags', 'team', 'awards', 'featured', 'likes_count', 'saves_count', 'views_count', 'liked', 'saved', 'approved_at'], where);
  expect(c.id, j['id'], reason: where);
  expect(c.title, j['title'], reason: where);
  expect(c.coverUrl, j['cover_thumb_url'], reason: where);
  expect(c.year, j['year'], reason: where);
  final program = j['program'];
  expect(c.programId, program == null ? null : _m(program)['id'], reason: where);
  if (program != null) expect(c.programTitle, _m(program)['name_ar'], reason: where);
  final level = j['level'];
  expect(c.levelKey, level == null ? '' : _m(level)['key'], reason: where);
  expect(c.levelLabel, level == null ? '' : _m(level)['label_ar'], reason: where);
  final team = _m(j['team']);
  _keys(team, ['count', 'names', 'line_ar', 'line_en'], '$where.team');
  expect(c.students.length, team['count'], reason: '$where: the team count');
  final shown = [for (final n in team['names'] as List) if (!scHiddenNames.contains(n)) n];
  expect([for (final s in c.students) if (s.nameShown) s.name], shown, reason: '$where: the shown names');
  expect(c.awards.length, (j['awards'] as List).length, reason: where);
  for (var i = 0; i < c.awards.length; i++) {
    final a = _m((j['awards'] as List)[i]);
    expect(c.awards[i].key, a['key']);
    expect(c.awards[i].labelAr, a['label_ar']);
    expect(c.awards[i].scope, a['scope']);
  }
  expect(c.featured, j['featured'], reason: where);
  expect(c.likesCount, j['likes_count'], reason: where);
  expect(c.liked, j['liked'], reason: where);
  expect(c.approvedAt, j['approved_at'] == null ? null : DateTime.parse('${j['approved_at']}Z'), reason: where);
}

void main() {
  setUp(() => AppConfig.lang = 'ar');

  test('GET /home: featured, shelves, facets, me', () {
    final j = _fx('showcase_home');
    final h = ScHome.fromJson(j);
    final featured = [for (final c in j['featured'] as List) _m(c)];
    expect(featured, isNotEmpty, reason: 'the curation harness features projects');
    expect(h.featured.length, featured.length);
    for (var i = 0; i < featured.length; i++) {
      _card(featured[i], h.featured[i], 'featured[$i]');
    }
    final shelves = [for (final s in j['shelves'] as List) _m(s)];
    expect(h.shelves.length, shelves.length);
    for (var i = 0; i < shelves.length; i++) {
      _keys(shelves[i], ['kind', 'id', 'key', 'title_ar', 'title_en', 'total', 'items'], 'shelf $i');
      expect(h.shelves[i].kind, shelves[i]['kind']);
      expect(h.shelves[i].title, shelves[i]['title_ar']);
      expect(h.shelves[i].total, shelves[i]['total']);
      final items = [for (final c in shelves[i]['items'] as List) _m(c)];
      for (var k = 0; k < items.length; k++) {
        _card(items[k], h.shelves[i].items[k], 'shelf $i item $k');
      }
    }
    final f = _m(j['facets']);
    final programs = [for (final p in f['programs'] as List) _m(p)];
    expect([for (final p in h.programs) (p.id, p.title, p.count)], [for (final p in programs) (p['id'], p['name_ar'], p['count'])]);
    final levels = [for (final p in f['levels'] as List) _m(p)];
    expect([for (final p in h.levels) (p.key, p.title, p.count)], [for (final p in levels) (p['key'], p['label_ar'], p['count'])]);
    expect(h.years, [for (final y in f['years'] as List) _m(y)['year']]);
    expect(h.tags, [for (final g in f['tags'] as List) _m(g)['tag']]);
    expect([for (final a in h.awards) a.key], [for (final a in f['awards'] as List) _m(a)['key']]);
    final totals = _m(j['totals']);
    expect(h.totalProjects, totals['projects']);
    expect(h.totalPrograms, totals['programs']);
    final s = _m(j['settings']);
    expect(h.settings.allowSubmit, s['allow_submit']);
    expect(h.settings.maxFeatured, s['max_featured']);
    expect(h.settings.awards.length, (s['awards'] as List).length);
    final me = _m(j['me']);
    _keys(me, ['can_submit', 'can_curate', 'drafts', 'pending_consents', 'to_endorse'], 'me');
    expect(h.me.canSubmit, me['can_submit']);
    expect(h.me.canNominate, me['can_nominate']);
    expect(h.me.drafts, me['drafts']);
  });

  test('GET /projects: cards and the cursor', () {
    final j = _fx('showcase_projects');
    final p = ScPage.fromJson(j);
    final items = [for (final c in j['items'] as List) _m(c)];
    expect(items, isNotEmpty);
    for (var i = 0; i < items.length; i++) {
      _card(items[i], p.items[i], 'items[$i]');
    }
    expect(p.total, j['total']);
    expect(p.nextCursor, j['next_cursor']);
  });

  test('GET /projects/{id} as the team: real names, consent, timeline, my rights', () {
    final j = _fx('showcase_project_team');
    final p = ScProject.fromJson(j);
    _card(j, p.card, 'detail');
    _keys(j, ['description', 'team_members', 'media', 'links', 'course', 'supervisor', 'evaluation', 'related', 'timeline', 'me', 'version', 'status', 'stage', 'visibility'], 'detail');
    final members = [for (final x in j['team_members'] as List) _m(x)];
    final students = [for (final x in members) if (x['kind'] != 'supervisor') x];
    expect([for (final s in p.team) s.userId], [for (final s in students) s['user_id']]);
    expect([for (final s in p.team) s.name], [for (final s in students) s['name']]);
    expect([for (final s in p.team) s.consent], [for (final s in students) s['consent']]);
    expect(p.card.version, j['version']);
    expect(p.card.status, j['status']);
    expect(p.timeline.length, (j['timeline'] as List).length);
    expect(p.timeline.first.kind, _m((j['timeline'] as List).first)['kind']);
    expect(p.timeline.first.actorName, _m((j['timeline'] as List).first)['actor']);
    final me = _m(j['me']);
    _keys(me, ['liked', 'saved', 'can_edit', 'can_submit', 'can_withdraw', 'can_delete', 'can_endorse', 'can_curate', 'my_consent', 'is_team'], 'me');
    expect(p.me.canEdit, me['can_edit']);
    expect(p.me.canSubmit, me['can_submit']);
    expect(p.me.isTeam, me['is_team']);
    expect(p.me.myConsent, me['my_consent'] ?? '');
    expect(p.me.onTeam, isTrue);
  });

  test('GET /projects/{id} as another member: hidden names stay hidden', () {
    final j = _fx('showcase_project_public');
    final p = ScProject.fromJson(j);
    expect(j['timeline'], isNull);
    final members = [for (final x in j['team_members'] as List) _m(x)];
    expect(members.any((x) => x['hidden'] == true), isTrue);
    for (var i = 0; i < members.length; i++) {
      if (members[i]['hidden'] == true) {
        expect(p.team[i].hidden, isTrue);
        expect(p.team[i].nameShown, isFalse);
        expect(p.team[i].displayName, 'عضو في الفريق');
      }
    }
    expect(p.card.students.where((s) => s.nameShown), isEmpty, reason: 'every name on this card is masked');
    expect(p.card.teamLine, isNotEmpty);
    expect(p.me.onTeam, isFalse);
  });

  test('GET /projects/{id} with media: kinds, cover, links', () {
    final j = _fx('showcase_project_media');
    final p = ScProject.fromJson(j);
    final media = [for (final x in j['media'] as List) _m(x)];
    expect(media, isNotEmpty);
    for (var i = 0; i < media.length; i++) {
      _keys(media[i], ['id', 'kind', 'name', 'caption', 'is_cover', 'thumb_url', 'url'], 'media[$i]');
      expect(p.media[i].id, media[i]['id']);
      expect(p.media[i].kind, media[i]['kind']);
      expect(p.media[i].isCover, media[i]['is_cover']);
      expect(p.media[i].thumbUrl, media[i]['thumb_url']);
      expect(p.media[i].url, media[i]['url']);
    }
    expect(p.card.coverUrl, j['cover_thumb_url']);
  });

  test('GET /mine: consents carry who invited me', () {
    final j = _fx('showcase_mine');
    final m = ScMine.fromJson(j);
    _keys(j, ['projects', 'consents', 'to_endorse', 'saved'], 'mine');
    final consents = [for (final x in j['consents'] as List) _m(x)];
    expect(consents, isNotEmpty);
    expect(m.consents.length, consents.length);
    _card(consents.first, m.consents.first.card, 'consents[0]');
    expect(m.consents.first.invitedBy, consents.first['invited_by'] ?? '');
    expect(m.consents.first.card.status, consents.first['status']);
    expect(m.consents.first.card.version, consents.first['version']);
  });

  test('GET /people', () {
    final j = _fx('showcase_people');
    final items = [for (final x in j['items'] as List) _m(x)];
    expect(items, isNotEmpty);
    final people = [for (final x in items) ScPerson.fromJson(x)];
    expect([for (final p in people) p.userId], [for (final x in items) x['user_id']]);
    expect([for (final p in people) p.name], [for (final x in items) x['name']]);
  });

  test('GET S/board: counts and the review block', () {
    final j = _fx('showcase_board');
    final b = ScBoard.fromJson(j);
    final counts = _m(j['counts']);
    for (final c in scBoardColumns) {
      expect(b.countOf(c), counts[c], reason: 'count of $c');
    }
    final items = [for (final x in j['items'] as List) _m(x)];
    expect(items, isNotEmpty);
    for (var i = 0; i < items.length; i++) {
      _card(items[i], b.items[i], 'board[$i]');
      final r = _m(items[i]['review']);
      _keys(r, ['submitted_at', 'supervisor', 'decision_note', 'recommended_to_org', 'has_department'], 'review');
      expect(b.items[i].recommendedToOrg, r['recommended_to_org']);
      expect(b.items[i].submittedAt, r['submitted_at'] == null ? null : DateTime.parse('${r['submitted_at']}Z'));
      expect(b.items[i].version, items[i]['version']);
    }
    expect(b.items.any((c) => c.recommendedToOrg), isTrue);
  });

  test('GET S/highlights: award labels, visibility, rights', () {
    final j = _fx('showcase_highlights');
    final items = [for (final x in j['items'] as List) _m(x)];
    expect(items, isNotEmpty);
    for (final x in items) {
      final h = ScHighlight.fromJson(x);
      _keys(x, ['id', 'scope', 'program_id', 'level_key', 'year', 'award_key', 'award', 'note', 'position', 'visible', 'can_edit', 'project'], 'highlight');
      expect(h.id, x['id']);
      expect(h.scope, x['scope']);
      expect(h.programId, x['program_id']);
      expect(h.levelKey, x['level_key'] ?? '');
      expect(h.year, x['year']);
      expect(h.visible, x['visible']);
      expect(h.canEdit, x['can_edit']);
      expect(h.card.id, _m(x['project'])['id']);
      if (x['award'] != null) expect(h.award!.label, _m(x['award'])['label_ar']);
    }
  });

  test('GET S/settings: every field, and the PUT body sends every field back', () {
    final j = _fx('showcase_settings');
    final s = ScSettings.fromJson(j);
    _keys(j, ['enabled', 'allow_student_submit', 'require_supervisor', 'public_page', 'awards', 'max_featured', 'video_max_mb', 'can_edit'], 'settings');
    expect(s.enabled, j['enabled']);
    expect(s.allowSubmit, j['allow_student_submit']);
    expect(s.requireSupervisor, j['require_supervisor']);
    expect(s.maxFeatured, j['max_featured']);
    expect(s.videoMaxMb, j['video_max_mb']);
    expect(s.canEdit, j['can_edit']);
    expect(s.awards.length, (j['awards'] as List).length);
    expect(s.toBody().keys.toSet(), {'enabled', 'allow_student_submit', 'require_supervisor', 'public_page', 'max_featured', 'video_max_mb', 'awards'});
  });
}
