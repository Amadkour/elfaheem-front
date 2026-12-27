// The teachers' centres (plan W32, FR-2): the open-hours rule of the models, creating, the similar-name choice, joining,
// the admins' queue, and every screen without an overflow (320x640 and 1400x900, ar / en, text x1.3).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/routing/app_routes.dart';
import 'package:flutter_education_app/features/teachers/centers/center_form_sheet.dart';
import 'package:flutter_education_app/features/teachers/centers/center_links_admin.dart';
import 'package:flutter_education_app/features/teachers/centers/center_search_sheet.dart';
import 'package:flutter_education_app/features/teachers/centers/centers_api.dart';
import 'package:flutter_education_app/features/teachers/centers/centers_models.dart';
import 'package:flutter_education_app/features/teachers/centers/centers_page.dart';
import 'package:flutter_education_app/features/teachers/centers/centers_parts.dart';
import 'package:flutter_education_app/features/teachers/teachers_links.dart';
import 'package:flutter_education_app/utils/web_entry_route.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _long = 'مركز النخبة التعليمي المتقدم للعلوم والرياضيات واللغات فرع الملك فهد';

List<CenterHours> _hours(Iterable<int> days, String open, String close) => [for (final d in days) CenterHours(day: d, open: open, close: close)];

final centerSamples = <TeachCenter>[
  TeachCenter(id: 1, name: 'مركز النور التعليمي', address: 'حي العليا، شارع التحلية، مبنى ١٢', area: 'الرياض', hours: _hours(const [5, 6, 0, 1, 2, 3], '16:00', '22:00'), role: 'owner', isDefault: true, canEdit: true),
  TeachCenter(id: 2, name: _long, address: 'حي النزهة، طريق عثمان بن عفان، خلف مجمع العيادات، الدور الثاني', hours: [..._hours(const [5, 0, 2], '15:00', '21:00'), ..._hours(const [6, 1], '18:00', '01:00')], rooms: 3),
  const TeachCenter(id: 3, name: 'مركز الأفق', area: 'جدة', status: 'pending'),
  const TeachCenter(id: 4, name: 'مركز البيان', status: 'rejected', reason: 'المركز يقول إنه ما يعرف المعلم'),
];

final centerRequests = <CenterLinkRequest>[
  CenterLinkRequest(id: 11, teacherId: 5, teacherName: 'خالد عبدالرحمن السبيعي', center: centerSamples[0], requestedAt: '2026-12-20T09:00:00'),
  CenterLinkRequest(id: 12, teacherId: 6, teacherName: 'ريم القحطاني', center: centerSamples[1], requestedAt: '2026-12-26T09:00:00'),
];

ApiException _err(int status, String code, [Map<String, dynamic> detail = const {}]) =>
    ApiException(statusCode: status, message: 'رسالة $code', code: code, body: {'detail': {'code': code, 'message': 'رسالة $code', ...detail}});

class FakeCenters implements CentersApi {
  FakeCenters({List<TeachCenter>? items, this.found = const [], List<CenterLinkRequest>? requests})
      : items = [...?items],
        requests = [...?requests];

  List<TeachCenter> items;
  List<CenterMatch> found;
  List<CenterLinkRequest> requests;
  final calls = <String>[];
  Object? createError, joinError, mineError, decideError;
  CenterDraft? draft;
  List<String> affected = const [];

  @override
  Future<List<TeachCenter>> mine() async {
    calls.add('mine');
    if (mineError != null) throw mineError!;
    return [...items];
  }

  @override
  Future<TeachCenter> create(CenterDraft d, {bool force = false}) async {
    calls.add(force ? 'create!' : 'create');
    draft = d;
    if (createError != null && !force) throw createError!;
    final c = TeachCenter(id: 90, name: d.name, address: d.address, hours: d.hours, rooms: d.rooms, role: 'owner', canEdit: true);
    items = [...items, c];
    return c;
  }

  @override
  Future<({TeachCenter center, List<String> affected})> update(int id, CenterDraft d) async {
    calls.add('update $id');
    draft = d;
    return (center: TeachCenter(id: id, name: d.name), affected: affected);
  }

  @override
  Future<List<CenterMatch>> search(String q, {int? areaId}) async {
    calls.add('search $q');
    return found;
  }

  @override
  Future<void> join(int id) async {
    calls.add('join $id');
    if (joinError != null) throw joinError!;
    items = [...items, TeachCenter(id: id, name: 'مركز النور', status: 'pending')];
  }

  @override
  Future<void> makeDefault(int id) async => calls.add('default $id');
  @override
  Future<void> leave(int id) async => calls.add('leave $id');
  @override
  Future<CenterAvailability> availability(int id, {int? packageId}) async => const CenterAvailability();
  @override
  Future<List<CenterLinkRequest>> linkRequests({String status = 'pending', int page = 1}) async => page == 1 ? [...requests] : const [];

  @override
  Future<void> approve(int linkId) async {
    calls.add('approve $linkId');
    if (decideError != null) throw decideError!;
  }

  @override
  Future<void> reject(int linkId, {String? reason}) async => calls.add('reject $linkId $reason');
}

Future<void> _frames(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 60));
  }
}

/// Hosts a button that opens [open]; the answer lands in the returned list.
Future<List<Object?>> _opener(WidgetTester t, Future<Object?> Function(BuildContext) open) async {
  AppConfig.lang = 'ar';
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(390, 844);
  addTearDown(t.view.reset);
  final out = <Object?>[];
  await t.pumpWidget(layoutHost(
      Builder(builder: (context) => TextButton(onPressed: () async => out.add(await open(context)), child: const Text('open'))),
      scale: 1));
  await t.tap(find.text('open'));
  await _frames(t);
  return out;
}

Finder _k(String key) => find.byKey(ValueKey(key));
Finder _in(String key) => find.descendant(of: _k(key), matching: find.byType(EditableText));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_k(key));
  await t.pump();
  await t.tap(_k(key));
  await _frames(t);
}

Future<void> _end(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 6)); // the toast's own timer
}

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() => AppConfig.lang = 'ar');

  group('the open hours', () {
    TeachCenter at(List<CenterHours> h) => TeachCenter(id: 1, name: 'x', hours: h);

    test('inside, on the edges and outside', () {
      final c = at(_hours(const [0], '16:00', '22:00'));
      expect(c.openFor(0, 16 * 60, 60), isTrue);
      expect(c.openFor(0, 21 * 60, 60), isTrue);
      expect(c.openFor(0, 21 * 60 + 1, 60), isFalse);
      expect(c.openFor(0, 15 * 60 + 59, 60), isFalse);
      expect(c.openFor(1, 17 * 60, 60), isFalse);
      expect(at(const []).openFor(4, 3 * 60, 60), isTrue); // no hours = no check
    });

    test('past midnight, and Sunday night into Monday (the week wraps)', () {
      final c = at(_hours(const [2, 6], '18:00', '01:00'));
      expect(c.openFor(2, 23 * 60 + 30, 90), isTrue);
      expect(c.openFor(3, 0, 60), isTrue);
      expect(c.openFor(3, 0, 61), isFalse);
      expect(c.openFor(0, 0, 60), isTrue); // Monday 00:00 belongs to Sunday's evening
      expect(c.openFor(6, 23 * 60 + 30, 91), isFalse);
      expect(at(_hours(const [1], '08:00', '08:00')).openFor(2, 7 * 60, 60), isTrue); // open == close: a whole day
    });

    test('busy against closed', () {
      final a = CenterAvailability(
          hours: _hours(const [0, 6], '16:00', '02:00'), busy: const [CenterBusy(day: 0, start: '17:00', end: '18:00'), CenterBusy(day: 6, start: '23:30', end: '00:30')]);
      expect(a.problem(0, '15:00', 60), 'closed');
      expect(a.problem(0, '16:00', 60), isNull); // ends as the other starts
      expect(a.problem(0, '16:30', 60), 'busy');
      expect(a.problem(0, '18:00', 60), isNull);
      expect(a.problem(6, '23:00', 60), 'busy');
      expect(a.problem(0, '00:15', 30), 'busy'); // Sunday's class runs into Monday
      expect(a.problem(0, '00:30', 30), isNull);
    });

    test('as short lines, from Saturday', () {
      AppConfig.lang = 'en';
      final l = centerHoursLines(centerSamples[1].hours);
      expect(l.map((e) => e.days).toList(), ['Sat, Mon, Wed', 'Sun, Tue']);
      expect(centerHoursLines(centerSamples[0].hours).single.days, 'Sat – Thu');
    });
  });

  test('both pages have a URL, and the notification opens them', () {
    expect(AppRoutes.match('/teacher/centers')?.id, 'teacher.centers');
    expect(AppRoutes.match('/admin/teachers/center-links')?.id, 'admin.center_links');
    expect(resolveWebEntry('/teacher/centers', signedIn: true, home: '/teacher_dashboard', isLink: (_) => false), (route: '/teacher/centers', overHome: true));
    expect(kTeachersLinkModules, contains('teacher_center'));
  });

  group('the form', () {
    testWidgets('name, address, save: Saturday to Thursday, 4 to 10', (t) async {
      final api = FakeCenters();
      final out = await _opener(t, (c) => showCenterForm(c, api: api));
      await _tap(t, 'center.save');
      expect(api.calls, isEmpty);
      expect(find.text('field_required'.tr), findsNWidgets(2));
      await t.enterText(_in('center.name'), 'مركز النور');
      await t.enterText(_in('center.address'), 'حي العليا');
      await _tap(t, 'center.day.5'); // not on Saturday
      await _tap(t, 'center.save');
      expect(api.calls, ['create']);
      expect(api.draft!.hours, _hours(const [6, 0, 1, 2, 3], '16:00', '22:00'));
      expect(api.draft!.rooms, 1);
      expect((out.single! as TeachCenter).id, 90);
      await _end(t);
    });

    testWidgets('no day chosen is asked for', (t) async {
      final api = FakeCenters();
      await _opener(t, (c) => showCenterForm(c, api: api));
      await t.enterText(_in('center.name'), 'م');
      await t.enterText(_in('center.address'), 'ح');
      for (final d in const [5, 6, 0, 1, 2, 3]) {
        await _tap(t, 'center.day.$d');
      }
      await _tap(t, 'center.save');
      expect(api.calls, isEmpty);
      expect(_k('center.error.hours'), findsOneWidget);
      await _end(t);
    });

    testWidgets('a similar name: join it', (t) async {
      final api = FakeCenters()
        ..createError = _err(409, 'center_similar', {'matches': [{'id': 7, 'name': 'مركز النور', 'area': 'الرياض'}]});
      final out = await _opener(t, (c) => showCenterForm(c, api: api));
      await t.enterText(_in('center.name'), 'مركز النور');
      await t.enterText(_in('center.address'), 'حي العليا');
      await _tap(t, 'center.save');
      expect(_k('center.similar.new'), findsOneWidget);
      expect(out, isEmpty);
      await _tap(t, 'center.join.7');
      expect(api.calls, ['create', 'join 7', 'mine']);
      final c = out.single! as TeachCenter;
      expect((c.id, c.pending), (7, true));
      await _end(t);
    });

    testWidgets('a similar name: back keeps what was typed, a new one anyway', (t) async {
      final api = FakeCenters()..createError = _err(409, 'center_similar', {'matches': [{'id': 7, 'name': 'مركز النور'}]});
      final out = await _opener(t, (c) => showCenterForm(c, api: api));
      await t.enterText(_in('center.name'), 'مركز النور');
      await t.enterText(_in('center.address'), 'حي العليا');
      await _tap(t, 'center.save');
      await _tap(t, 'center.similar.back');
      expect(find.text('حي العليا'), findsOneWidget);
      await _tap(t, 'center.save');
      await _tap(t, 'center.similar.new');
      expect(api.calls, ['create', 'create', 'create!']);
      expect((out.single! as TeachCenter).id, 90);
      await _end(t);
    });

    testWidgets('editing keeps a time per day, and says which packages fall outside', (t) async {
      final api = FakeCenters()..affected = ['فيزياء - جماعي'];
      final out = await _opener(t, (c) => showCenterForm(c, center: centerSamples[1], api: api));
      expect(_k('center.per_day'), findsOneWidget); // open by itself
      await _tap(t, 'center.save');
      expect(api.calls, ['update 2']);
      expect(api.draft!.hours, centerHoursInOrder(centerSamples[1].hours));
      expect(api.draft!.rooms, 3);
      expect(find.textContaining('فيزياء - جماعي'), findsOneWidget);
      expect(out, isEmpty);
      Navigator.of(t.element(find.textContaining('فيزياء - جماعي'))).pop();
      await _frames(t);
      expect((out.single! as TeachCenter).id, 2);
      await _end(t);
    });
  });

  testWidgets('the page: main centre, removing asks first', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 2200);
    addTearDown(t.view.reset);
    final api = FakeCenters(items: centerSamples);
    await t.pumpWidget(layoutHost(TeacherCentersPage(api: api), scale: 1, scaffold: false));
    await _frames(t);
    expect(_k('center.default.1'), findsNothing); // the main one already
    expect(_k('center.default.3'), findsNothing); // not approved yet
    expect(_k('center.edit.2'), findsNothing); // not mine to edit
    await _tap(t, 'center.default.2');
    expect(api.calls, ['mine', 'default 2', 'mine']);
    await _tap(t, 'center.leave.4');
    expect(api.calls, hasLength(3));
    await t.tap(find.text('remove'.tr));
    await _frames(t);
    expect(api.calls.sublist(3), ['leave 4', 'mine']);
    await _end(t);
  });

  testWidgets('search: two letters, then join shows it waits', (t) async {
    final api = FakeCenters(found: const [CenterMatch(id: 7, name: 'مركز النور', area: 'الرياض'), CenterMatch(id: 8, name: 'مركز نور', linkStatus: 'approved')]);
    var joined = 0;
    await _opener(t, (c) => showCenterSearch(c, api: api, onJoined: () => joined++));
    await t.enterText(_in('center.search'), 'ن');
    await _frames(t);
    expect(api.calls, isEmpty);
    expect(_k('center.search.hint'), findsOneWidget);
    await t.enterText(_in('center.search'), 'نور');
    await _frames(t);
    expect(api.calls, ['search نور']);
    expect(_k('center.join.8'), findsNothing); // mine already
    await _tap(t, 'center.join.7');
    expect(api.calls.last, 'join 7');
    expect(joined, 1);
    expect(find.text('ctr_pending'.tr), findsOneWidget);
    expect(_k('center.search.joined'), findsOneWidget);
    await _end(t);
  });

  testWidgets('search: nothing found hands the name to a new centre', (t) async {
    final out = await _opener(t, (c) => showCenterSearch(c, api: FakeCenters()));
    await t.enterText(_in('center.search'), 'الأفق');
    await _frames(t);
    await t.tap(find.text('ctr_create'.tr));
    await _frames(t);
    expect(out, ['الأفق']);
    await _end(t);
  });

  testWidgets('admin: approve removes the row, already decided too', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1366, 900);
    addTearDown(t.view.reset);
    final api = FakeCenters(requests: centerRequests);
    await t.pumpWidget(layoutHost(CenterLinksAdminPage(api: api), scale: 1, scaffold: false));
    await _frames(t);
    await _tap(t, 'center.link.approve.11');
    expect(api.calls, ['approve 11']);
    expect(_k('center.link.11'), findsNothing);
    api.decideError = _err(409, 'already_decided');
    await _tap(t, 'center.link.approve.12');
    expect(_k('center.link.12'), findsNothing);
    expect(find.text('ctr_admin_empty'.tr), findsOneWidget);
    await _end(t);
  });

  group('layout', () {
    testWidgets('form', (t) => expectNoLayoutErrors(t, () => CenterFormSheet(api: FakeCenters())));
    testWidgets('form, a time per day', (t) => expectNoLayoutErrors(t, () => CenterFormSheet(center: centerSamples[1], api: FakeCenters())));
    testWidgets('page', (t) => expectNoLayoutErrors(t, () => TeacherCentersPage(api: FakeCenters(items: centerSamples)), scaffold: false, frames: 8));
    testWidgets('page empty', (t) => expectNoLayoutErrors(t, () => TeacherCentersPage(api: FakeCenters()), scaffold: false, frames: 8));
    testWidgets('page error',
        (t) => expectNoLayoutErrors(t, () => TeacherCentersPage(api: FakeCenters()..mineError = _err(500, 'x')), scaffold: false, frames: 8));
    testWidgets('search', (t) => expectNoLayoutErrors(t, () => CenterSearchSheet(api: FakeCenters(found: const [CenterMatch(id: 7, name: _long, area: 'الرياض'), CenterMatch(id: 8, name: _long, linkStatus: 'pending')])),
        act: (t) async {
          await t.enterText(find.byType(EditableText).first, 'نور');
          await _frames(t);
        }));
    testWidgets('similar', (t) => expectNoLayoutErrors(t,
        () => CenterFormSheet(name: 'مركز', api: FakeCenters()..createError = _err(409, 'center_similar', {'matches': [{'id': 7, 'name': _long, 'area': 'الرياض'}, {'id': 8, 'name': _long, 'link_status': 'pending'}]})),
        act: (t) async {
          await t.enterText(_in('center.address'), 'ح');
          await _tap(t, 'center.save');
          expect(_k('center.similar.new'), findsOneWidget);
        }));
    testWidgets('admin queue', (t) => expectNoLayoutErrors(t, () => CenterLinksAdminPage(api: FakeCenters(requests: centerRequests)), scaffold: false, frames: 8));
    testWidgets('admin queue empty', (t) => expectNoLayoutErrors(t, () => CenterLinksAdminPage(api: FakeCenters()), scaffold: false, frames: 8));
  });
}
