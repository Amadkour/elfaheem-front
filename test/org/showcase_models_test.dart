// Projects Showcase foundation (SHOWCASE_PLAN F1): tolerant parsing, the filter <-> query map, the team line with
// hidden names, the stage tracker, the draft body, the fake API's rules and the text of every server code.
import 'dart:typed_data';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/org/showcase/sc_api.dart';
import 'package:flutter_education_app/features/org/showcase/sc_models.dart';
import 'package:flutter_education_app/features/org/showcase/sc_texts.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _card(int id, {List<Map<String, dynamic>>? team, String status = 'approved'}) => {
      'id': id,
      'title': 'مشروع $id',
      'summary': 'ملخص',
      'cover_url': 'https://x.invalid/c$id.webp',
      'program_id': 11,
      'program_title_ar': 'هندسة البرمجيات',
      'program_title_en': 'Software Engineering',
      'level_key': 'level_4',
      'level_label': 'الفرقة الرابعة',
      'year': 2026,
      'tags': ['ذكاء', 'IoT'],
      'likes_count': 12,
      'status': status,
      'awards': [
        {'key': 'best_of_year', 'scope': 'org', 'year': 2026},
      ],
      'team': team ??
          [
            {'user_id': 1, 'name': 'سارة أحمد', 'show_name': true, 'kind': 'student'},
            {'user_id': 2, 'name': '', 'show_name': false, 'kind': 'student'},
          ],
    };

ScMember _m(int id, String name, {bool show = true}) => ScMember(userId: id, name: show ? name : '', showName: show);

void main() {
  setUp(() => AppConfig.lang = 'ar');

  group('parsing', () {
    test('a card reads every field and a missing key is a default', () {
      final c = ScCard.fromJson(_card(5));
      expect(c.id, 5);
      expect(c.programTitle, 'هندسة البرمجيات');
      expect(c.chips, ['هندسة البرمجيات', 'الفرقة الرابعة', '2026/2027']);
      expect(c.topAward!.label, 'مشروع العام');
      expect(c.students.length, 2);
      final bare = ScCard.fromJson({'id': 9});
      expect(bare.title, '');
      expect(bare.tags, isEmpty);
      expect(bare.status, 'approved');
      expect(ScCard.fromJson(null).id, 0);
    });

    test('titles follow the language', () {
      AppConfig.lang = 'en';
      expect(ScCard.fromJson(_card(5)).programTitle, 'Software Engineering');
    });

    test('a hidden name never reaches the model, even if the server sent one', () {
      final m = ScMember.fromJson({'user_id': 2, 'name': 'سر', 'show_name': false});
      expect(m.name, '');
      expect(m.nameShown, isFalse);
      expect(m.displayName, 'عضو في الفريق');
    });

    test('the project page splits students and supervisors and reads the rights', () {
      final p = ScProject.fromJson({
        ..._card(7),
        'description': 'نص',
        'supervisor': {'user_id': 40, 'name': 'د. منى'},
        'course': {'id': 3, 'title': 'قواعد البيانات'},
        'media': [
          {'id': 1, 'kind': 'image', 'thumb_url': 'https://x.invalid/t.webp'},
          {'id': 2, 'kind': 'pdf', 'name': 'report.pdf'},
        ],
        'links': [
          {'kind': 'repo', 'url': 'https://github.com/a/b'},
        ],
        'evaluation': {'grade_label': 'امتياز', 'score': 92, 'out_of': 100, 'public': true},
        'me': {'liked': true, 'can_edit': true, 'my_consent': 'pending'},
        'timeline': [
          {'kind': 'approved', 'at': '2026-12-01T10:00:00'},
        ],
      });
      expect(p.team.length, 2);
      expect(p.supervisors.single.name, 'د. منى');
      expect(p.card.supervisorName, 'د. منى');
      expect(p.courseTitle, 'قواعد البيانات');
      expect(p.images.length, 1);
      expect(p.pdf!.name, 'report.pdf');
      expect(p.video, isNull);
      expect(p.evaluation.text, 'امتياز · 92 / 100');
      expect(p.me.liked && p.me.canEdit && p.me.onTeam, isTrue);
      expect(p.timeline.single.at!.isUtc, isTrue);
      expect(p.links.single.valid, isTrue);
    });

    test('home, page, mine, board, settings parse and survive empty answers', () {
      final h = ScHome.fromJson({
        'settings': {'allow_submit': false, 'public_on': true, 'awards': [{'key': 'mention'}]},
        'featured': [_card(1)],
        'shelves': [
          {'kind': 'program', 'id': 11, 'title_ar': 'الحاسب', 'title_en': 'CS', 'total': 14, 'items': [_card(2), _card(3)]},
        ],
        'facets': {
          'programs': [{'id': 11, 'title_ar': 'الحاسب'}],
          'levels': [{'key': 'level_4', 'title_ar': 'الفرقة الرابعة'}],
          'years': [2026, 2025],
          'tags': ['ذكاء'],
        },
        'totals': {'projects': 40, 'programs': 4},
        'me': {'can_submit': true, 'pending_consents': 2, 'to_endorse': 1},
      });
      expect(h.settings.allowSubmit, isFalse);
      expect(h.settings.publicPage, isTrue);
      expect(h.shelves.single.title, 'الحاسب');
      expect(h.shelves.single.total, 14);
      expect(h.programs.single.id, 11);
      expect(h.levels.single.key, 'level_4');
      expect(h.years, [2026, 2025]);
      expect(h.me.attention, 3);
      expect(h.isEmpty, isFalse);
      expect(ScHome.fromJson({}).isEmpty, isTrue);
      expect(ScHome.fromJson(null).settings.maxFeatured, 8);

      final pg = ScPage.fromJson({'items': [_card(1)], 'next_cursor': 'abc', 'total': 30});
      expect(pg.hasMore, isTrue);
      expect(ScPage.fromJson({}).hasMore, isFalse);

      final mine = ScMine.fromJson({
        'projects': [_card(1, status: 'submitted')],
        'consents': [{'project': _card(2), 'invited_by': 'د. هالة', 'nominated': true}],
        'saved': [_card(3)],
      });
      expect(mine.consents.single.invitedBy, 'د. هالة');
      expect(mine.toEndorse, isEmpty);

      final b = ScBoard.fromJson({'counts': {'review': 3, 'changes': 1}, 'items': [_card(1)]});
      expect(b.countOf('review'), 3);
      expect(b.countOf('archived'), 0);
    });

    test('settings send every field back', () {
      final s = ScSettings.fromJson({'enabled': true, 'max_featured': 5, 'awards': [{'key': 'first', 'label_ar': 'الأول'}]});
      final body = s.copyWith(requireSupervisor: true).toBody();
      expect(body.keys, containsAll(['enabled', 'allow_student_submit', 'require_supervisor', 'public_page', 'max_featured', 'video_max_mb', 'awards']));
      expect(body['max_featured'], 5);
      expect(s.awards.single.label, 'الأول');
    });
  });

  group('filter', () {
    test('round-trips through the query map', () {
      const f = ScFilter(q: ' ذكاء ', programId: 11, level: 'level_4', year: 2026, courseId: 3, supervisorId: 40, tag: 'IoT', award: 'first', featured: true, sort: 'popular');
      final q = f.toQuery(cursor: 'c1', limit: 24);
      expect(q['q'], 'ذكاء');
      expect(q['featured'], '1');
      expect(q['limit'], '24');
      final back = ScFilter.fromQuery(q);
      expect(back.programId, 11);
      expect(back.sort, 'popular');
      expect(back.toQuery(), f.toQuery());
      expect(back, f.copyWith(q: 'ذكاء'));
      expect(f.activeCount, 8);
    });

    test('the default filter sends nothing and an unknown sort falls back', () {
      expect(const ScFilter().toQuery(), isEmpty);
      expect(const ScFilter().isEmpty, isTrue);
      expect(ScFilter.fromQuery({'sort': 'nonsense', 'year': 'x'}).sort, 'recent');
      expect(ScFilter.fromQuery({'year': 'x'}).year, isNull);
    });

    test('copyWith can clear a facet', () {
      final f = const ScFilter(programId: 1, year: 2026).copyWith(clear: {'program'});
      expect(f.programId, isNull);
      expect(f.year, 2026);
    });
  });

  group('team line', () {
    test('names, hidden members and counts', () {
      expect(scTeamLine([_m(1, 'سارة'), _m(2, 'علي')]), 'سارة، علي');
      expect(scTeamLine([_m(1, 'سارة'), _m(2, 'علي'), _m(3, 'منى'), _m(4, 'هدى')]), 'سارة، علي وعضوين آخرين');
      expect(scTeamLine([_m(1, 'x', show: false)]), 'عضو في الفريق');
      expect(scTeamLine([_m(1, 'x', show: false), _m(2, 'y', show: false), _m(3, 'z', show: false), _m(4, 'w', show: false)]), contains('فريق من'));
      expect(scTeamLine([]), '');
    });

    test('a hidden name is never written into the line', () {
      final line = scTeamLine([_m(1, 'سارة'), ScMember(userId: 2, name: 'سر مخفي', showName: false)]);
      expect(line, isNot(contains('سر مخفي')));
      expect(line, contains('سارة'));
    });

    test('English', () {
      AppConfig.lang = 'en';
      expect(scTeamLine([_m(1, 'a', show: false), _m(2, 'b', show: false), _m(3, 'c', show: false), _m(4, 'd', show: false)]), 'A team of 4 students');
      expect(scTeamLine([_m(1, 'Sara'), _m(2, 'Ali'), _m(3, 'Mona')]), 'Sara, Ali and 1 other');
    });
  });

  group('tracker', () {
    List<ScStepState> states(String status, {String stage = '', bool sup = true}) =>
        [for (final s in scTracker(status, stage: stage, hasSupervisor: sup)) s.state];

    test('draft, with the supervisor, with the department, published', () {
      expect(states('draft'), [ScStepState.current, ScStepState.todo, ScStepState.todo, ScStepState.todo]);
      expect(states('submitted', stage: 'supervisor'), [ScStepState.done, ScStepState.current, ScStepState.todo, ScStepState.todo]);
      expect(states('submitted', stage: 'curator'), [ScStepState.done, ScStepState.done, ScStepState.current, ScStepState.todo]);
      expect(states('approved'), everyElement(ScStepState.done));
    });

    test('no supervisor, no supervisor step', () {
      final steps = scTracker('submitted', stage: 'curator', hasSupervisor: false);
      expect(steps.map((s) => s.key), ['draft', 'curator', 'published']);
      expect(steps[1].state, ScStepState.current);
    });

    test('changes and rejection mark the problem', () {
      expect(states('changes').first, ScStepState.problem);
      expect(states('rejected', stage: 'curator')[2], ScStepState.problem);
    });

    test('labels', () {
      expect(scTracker('draft').map((s) => s.label), ['مسودة', 'لدى المشرف', 'لدى القسم', 'منشور']);
      expect(scStatusLabel('submitted'), 'قيد المراجعة');
    });
  });

  group('draft', () {
    test('tags are normalised and the body only carries what is set', () {
      expect(ScDraft.normaliseTags([' #ذكاء ', 'ذكاء', 'IoT', 'iot', '', 'a', 'b', 'c', 'd', 'e', 'f', 'g']).length, 8);
      final body = const ScDraft(title: 'ع', tags: ['#x', 'x'], nominate: true, version: 3).toBody();
      expect(body, {'title': 'ع', 'tags': ['x'], 'nominate': true, 'version': 3});
    });

    test('a PATCH sends an explicit null to clear, and never nominate', () {
      const d = ScDraft(levelKey: '4', nominate: true, version: 3, clear: {'supervisor_id', 'program_id', 'course_id', 'level_key'});
      expect(d.toBody(patch: true), {'level_key': '4', 'supervisor_id': null, 'program_id': null, 'course_id': null, 'version': 3});
      expect(d.toBody().containsKey('supervisor_id'), isFalse, reason: 'a create leaves an empty field out');
      expect(d.toBody()['nominate'], true);
    });

    test('me: can_nominate is read; a teacher may add a project', () {
      final me = ScMeHome.fromJson({'can_submit': false, 'can_nominate': true});
      expect(me.canNominate, isTrue);
      expect(me.canAdd, isTrue);
      expect(ScMeHome.fromJson({'can_submit': false, 'can_nominate': false}).canAdd, isFalse);
    });

    test('links must be https with a host', () {
      expect(scLinkValid('https://github.com/a'), isTrue);
      expect(scLinkValid('http://github.com/a'), isFalse);
      expect(scLinkValid('javascript:alert(1)'), isFalse);
      expect(scLinkValid('https://localhost'), isFalse);
    });
  });

  group('fake api', () {
    test('consent gates the submit and the version guards the decision', () async {
      final api = FakeScApi(canCurate: true);
      final p = await api.create(ScDraft(title: 'ع', summary: 'م', team: [const ScMember(userId: 1, name: 'a', consent: 'pending')]));
      await api.uploadMedia(p.id, name: 'c.png', bytes: Uint8List(3), cover: true);
      await expectLater(api.submit(p.id, version: p.card.version), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'consent_pending')));
    });

    test('the project of the year is unique per scope and year', () async {
      final a = FakeScApi();
      final p1 = await a.create(const ScDraft(title: 'أ', summary: 'م'));
      final p2 = await a.create(const ScDraft(title: 'ب', summary: 'م'));
      const scope = ScScope(year: 2026);
      await a.addHighlight(p1.id, scope, awardKey: 'best_of_year');
      await expectLater(a.addHighlight(p2.id, scope, awardKey: 'best_of_year'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'award_taken')));
      await a.addHighlight(p2.id, scope, awardKey: 'best_of_year', replace: true);
      expect((await a.highlights(scope)).single.card.id, p2.id);
    });

    test('likes toggle once', () async {
      final api = FakeScApi();
      final p = await api.create(const ScDraft(title: 'أ', summary: 'م'));
      await api.setLiked(p.id, true);
      final again = await api.setLiked(p.id, true);
      expect(again.likesCount, 1);
    });
  });

  group('texts', () {
    test('every server code has Arabic and English text', () {
      const codes = [
        'feature_disabled', 'org_forbidden', 'project_not_found', 'not_editable', 'consent_pending', 'cover_required', 'team_required',
        'own_project', 'already_decided', 'stale_version', 'award_taken', 'media_limit', 'media_type', 'media_too_large', 'link_invalid',
        'supervisor_invalid', 'member_invalid', 'submit_closed',
        // I1: the rest of SHOWCASE_CONTRACT.md (B1 422s / 403s, B2 storage, B3 curation)
        'fields_required', 'supervisor_required', 'note_required', 'bad_value', 'not_team', 'not_supervisor', 'not_member',
        'not_published', 'highlight_not_found', 'storage_unavailable',
      ];
      for (final lang in ['ar', 'en']) {
        AppConfig.lang = lang;
        final m = scCodeTexts();
        for (final c in codes) {
          expect(m[c], isNotNull, reason: c);
          expect(m[c]!.trim(), isNotEmpty, reason: c);
        }
        expect(m.length, codes.length);
      }
      AppConfig.lang = 'ar';
      final ar = scCodeTexts();
      AppConfig.lang = 'en';
      expect(scCodeTexts()['own_project'], isNot(ar['own_project']));
    });

    test('award names: defaults, the organization\'s own, unknown keys', () {
      expect(scAwardLabel('first'), 'المركز الأول');
      expect(scAwardLabel('first', labelAr: 'الذهبية'), 'الذهبية');
      expect(scAwardLabel('weird'), 'weird');
      expect(scDefaultAwardLabels().keys, containsAll(['best_of_year', 'first', 'second', 'third', 'innovation', 'impact', 'mention']));
    });

    test('never the word «كورس»', () {
      for (final s in [...scCodeTexts().values, ...scDefaultAwardLabels().values, scStatusLabel('draft')]) {
        expect(s, isNot(contains('كورس')));
      }
    });
  });
}
