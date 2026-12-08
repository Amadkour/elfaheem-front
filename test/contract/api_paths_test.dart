// API drift guard (D-026; core API added in Phase 10): every path the app hands to `ApiClient` must exist in the
// backend's route snapshot `test/contract/api_paths.json` (core, Exam Engine, RAG — written by
// ../back/scripts/contract/export_api_paths.py --front, checked against the routers by the backend CI). A renamed or
// removed route fails here, not in production.
//
// The scan (api_call_scan.dart) resolves each call's first argument into a template (`{}` = a run-time value);
// `/api/v1/exam/…` is checked against the engine, `/api/v1/rag/…` against RAG, the rest against the core — the split
// nginx makes. Calls whose path is a parameter (`_api.get(path)` in a helper) cannot be resolved and are only counted.
//
// When a route is added on the server: regenerate the snapshot (`python scripts/contract/export_api_paths.py --front
// ../nextbrain-front` in ../back). When the app calls a route the server does not have yet ON PURPOSE: add it to
// [knownMissing] below with the reason. The test also fails when an entry there is no longer needed.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'api_call_scan.dart';

/// `METHOD template` (as the failure message prints it) → why it is allowed to have no server route today.
/// Checked by hand (Phase 10, A05); delete an entry when its call is fixed or removed — the test says when.
const knownMissing = <String, String>{
  // asked of the server in design-match need_conf2; until then the calendar shows the week the overview carries
  'GET /api/v1/parent/calendar': "the children's classes of the parent's month (pa_calendar_page.dart)",
  // fallback for an older backend: tried only after GET /api/v1/my-enrolled-courses answers 404
  'GET /api/v1/my-enrollments': 'legacy fallback route (student_analytics_api.dart fetchMyEnrollments)',
  // only called when GET /admin/settings sends `test_send: true`, which the server will do once it has the route
  'POST /api/v1/admin/settings/test-message': 'the sign-in page, gated on `test_send` (design-match need_sup2)',
  // the paper exam flow (D-697 over the back's OFFLINE_FLOW_CONTRACT.md §2 / §3, branch of/b)
  // asked of the server in need_finance.md item 13; the button shows only with `can_create: true`
  'POST /api/v1/admin/subscription-plans': 'new plan (admin_subscriptions_page.dart), hidden until the server offers it',
  // org_inst_notify.dart: the phone-push setting and "Message this department"
  // the admin's figures and live sessions, asked of the server in need_adm.md (§1, §5); a 404 hides the part
  'GET /api/v1/admin/sessions': 'live sessions page (ref 047): the server part is next',
  'GET /api/v1/admin/sessions/alerts': 'live sessions page (ref 047): the server part is next',
  'DELETE /api/v1/admin/sessions/{}': 'live sessions page (ref 047): the server part is next',
  'POST /api/v1/admin/sessions/end': 'live sessions page (ref 047): the server part is next',
  // need_sup3.md §1, §6: both sit behind a field the server does not send yet (content, can_end_others)
  'PUT /api/v1/admin/landing/content': 'landing page content editor: hidden until GET /admin/landing carries `content`',
  'DELETE /api/v1/auth/me/sessions/others': 'sign out the other devices: hidden until the sessions answer says can_end_others',
};

void main() {
  test('every ApiClient call in lib/ matches a backend route (method + path)', () {
    final snap = jsonDecode(File('test/contract/api_paths.json').readAsStringSync()) as Map<String, dynamic>;
    final routes = <String, List<(String, String)>>{
      for (final e in snap.entries)
        e.key: [
          for (final r in (e.value as List).cast<String>()) (r.substring(0, r.indexOf(' ')), r.substring(r.indexOf(' ') + 1)),
        ],
    };
    expect(routes.keys, containsAll(['core', 'exam', 'rag']), reason: 'snapshot from the Phase 10 export script');

    final sources = {
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')))
        f.path.replaceAll(r'\', '/'): f.readAsStringSync(),
    };
    final calls = ApiCallScan(sources).calls();

    final missing = <String, List<ApiCall>>{};
    final allowedSeen = <String>{};
    var matched = 0, prefixOnly = 0, unresolved = 0, allowed = 0;
    for (final c in calls) {
      if (!c.resolved) {
        unresolved++;
        continue;
      }
      // every branch of a ternary must exist
      var unknown = false, known = false, viaPrefix = false;
      for (final t in c.templates) {
        final svc = routes[serviceOf(t)] ?? const [];
        if (svc.any((r) => r.$1 == c.method && templatesMatch(t, r.$2))) {
          viaPrefix |= isPrefixOnly(t);
          continue;
        }
        final key = '${c.method} $t';
        if (knownMissing.containsKey(key)) {
          allowedSeen.add(key);
          known = true;
        } else {
          missing.putIfAbsent(key, () => []).add(c);
          unknown = true;
        }
      }
      if (!unknown && !known) {
        matched++;
        if (viaPrefix) prefixOnly++;
      } else if (!unknown) {
        allowed++;
      }
    }
    final found = calls.length;
    // ignore: avoid_print — the coverage line is the point of this test's output
    print('api contract: $found calls found · ${found - unresolved} resolved · $matched matched '
        '($prefixOnly by prefix only) · $allowed known-missing · ${missing.length} unknown paths · $unresolved unresolved');

    expect(found, greaterThan(500), reason: 'the scan found the clients');
    expect(unresolved / found, lessThan(0.10), reason: 'the scan resolves almost every path; did a client change shape?');
    expect(missing.keys.toList()..sort(), isEmpty,
        reason: 'calls with no backend route — the API changed, a path is mistyped, or the snapshot is old:\n'
            '${missing.entries.map((e) => '${e.key}   ${e.value.map((c) => '${c.file}:${c.line}').join(', ')}').join('\n')}');
    final stale = knownMissing.keys.where((k) => !allowedSeen.contains(k)).toList();
    expect(stale, isEmpty, reason: 'knownMissing entries that now match a route or are no longer called — delete them');
  });
}
