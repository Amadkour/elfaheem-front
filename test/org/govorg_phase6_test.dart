// Gov-org Phase 6 (B8 spaces, maintenance, timetable versions, plans; D-2590 – D-2598): the payload readers, the
// public QR link, the string keys and every plain-value body on every screen size.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/gov/gov_blocks.dart';
import 'package:flutter_education_app/features/org/govorg/go_space_models.dart';
import 'package:flutter_education_app/features/org/govorg/go_space_pages.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

const _long = 'عبد الرحمن محمد عبد العزيز السيد الشرقاوي';
const _room = 'معمل الحاسبات الرئيسي بالدور الثالث في مبنى الكليات الجديد';

Map<String, dynamic> _ticket({String status = 'new', List<String> actions = const ['assign', 'reject', 'duplicate']}) => {
      'id': 7,
      'space': _room,
      'sector': 'computers',
      'description': 'الجهاز رقم 14 لا يعمل منذ بداية الأسبوع ولا تظهر الشاشة عند التشغيل',
      'status': status,
      'priority': 'urgent',
      'blocks_use': true,
      'block_confirmed': false,
      'assignee': {'name': _long},
      'metoo': 12,
      'respond_by': '2026-12-17T10:00:00',
      'wait_reason': 'parts',
      'request_number': 'SP-2026-00042',
      'actions': actions,
      'work_log': [
        {'text': 'تم فحص الجهاز وتبين تلف وحدة التغذية الكهربائية'},
      ],
      'downtime_hours': 26.5,
      'reporter': _long,
    };

Map<String, dynamic> _space({String status = 'active', bool full = true}) => {
      'id': 3,
      'room_id': 11,
      'code': 'LAB-3-01',
      'name': _room,
      'type': 'computer_lab',
      'status': status,
      'band': status == 'active' ? 'busy' : 'out',
      'capacity_teaching': 28,
      'capacity_exam': 20,
      'stations': 30,
      'working_stations': 22,
      'building': {'name': 'مبنى الكليات الجديد'},
      'floor': '3',
      'owning_unit': {'name': 'قسم علوم الحاسب'},
      'keeper': {'name': _long},
      'keeper_label': 'مسؤول المعمل',
      'booking_policy': 'approval',
      'features': ['projector', 'ac'],
      'open_tickets': 2,
      'completeness': {'done': full ? 9 : 6, 'of': 9, 'missing': full ? [] : ['keeper_id', 'area_m2', 'extinguisher_expiry']},
      'today': [
        {'course': 'مقرر تحليل وتصميم الخوارزميات المتقدمة', 'period': '08:00 – 09:30'},
      ],
      'qr_link': '/app/gov/space/5/abcDEF1234',
      'norm_warning': 'السعة أقل من المعيار للمساحة المسجلة',
      'items': [
        {'id': 1, 'tag': 'PC-014', 'name': 'جهاز حاسب مكتبي بشاشة 24 بوصة', 'serial': 'SN-99887766', 'custodian': _long, 'condition': 'faulty', 'position': 'الصف الثاني', 'flag': 'missing'},
      ],
      'tickets': [_ticket()],
      'readiness': [
        {'id': 2, 'status': 'due', 'kind': 'term', 'due_on': '2026-12-20', 'lines': [], 'signers': []},
      ],
      'can_edit': true,
      'can_manage': true,
    };

Map<String, dynamic> _grid() => {
      'version': {'id': 1, 'number': 2, 'revision': 3, 'status': 'draft', 'name': 'جدول الفصل الأول 2026/2027', 'can_undo': true, 'signoffs': {'4': {'ref': 'م/12'}}},
      'days': ['sunday', 'monday'],
      'periods': [
        {'id': 1, 'label': 'الأولى', 'from': '08:00', 'to': '09:30'},
        {'id': 2, 'label': 'الثانية', 'from': '09:45', 'to': '11:15'},
      ],
      'placements': [
        {
          'slot_id': 5,
          'activity_id': 9,
          'title': 'مقرر تحليل وتصميم الخوارزميات المتقدمة وتطبيقاتها',
          'day': 'sunday',
          'period_id': 1,
          'room': _room,
          'locked': true,
          'fit': 'amber',
          'fit_label': '28 طالباً / 22 جهازاً',
          'hard': [
            {'message': 'تعارض مع محاضرة أخرى لنفس المجموعة'},
          ],
          'groups': ['الفرقة الثالثة - شعبة أ'],
          'instructor_ids': [4],
        },
      ],
      'tray': [
        {'id': 10, 'title': 'معمل قواعد البيانات', 'kind': 'lab', 'group_size': 30, 'left': 2, 'instructors': [_long]},
      ],
      'conflicts': [
        {'message': 'تعارض مع محاضرة أخرى لنفس المجموعة'},
      ],
      'can_edit': true,
    };

void main() {
  setUp(() => AppConfig.lang = 'ar');

  group('readers', () {
    test('space: completeness, keeper, today, items and tickets', () {
      final s = GoSpace.fromJson(_space(full: false));
      expect(s.capacity, 28);
      expect(s.workingStations, 22);
      expect(s.building, 'مبنى الكليات الجديد');
      expect(s.missing, ['keeper_id', 'area_m2', 'extinguisher_expiry']);
      expect(s.completeness, closeTo(6 / 9, 1e-9));
      expect(s.today.single.period, '08:00 – 09:30');
      expect(s.items.single.flag, 'missing');
      expect(s.tickets.single.metoo, 12);
      expect(GoSpace.fromJson(const {'id': 1}).completeness, 1);
    });

    test('ticket, board and the QR card', () {
      final t = GoTicket.fromJson(_ticket());
      expect(t.assignee, _long);
      expect(t.downtimeHours, 26.5);
      expect(t.workLog.single, contains('وحدة التغذية'));
      final b = GoBoard.fromJson({
        'columns': {
          'new': [_ticket()],
        },
        'technicians': [
          {'user_id': 2, 'name': _long},
        ],
        'can_assign': true,
      });
      expect(b.columns.keys, GoBoard.boardColumns);
      expect(b.columns['new']!.length, 1);
      expect(b.isEmpty, isFalse);
      expect(const GoBoard().isEmpty, isTrue);
      final q = GoQrCard.fromJson({
        'org': {'name_ar': 'كلية الحاسبات'},
        'space': {'name': _room, 'status': 'active'},
        'sectors': ['computers', 'ac'],
        'open_tickets': [
          {'id': 1, 'sector': 'ac', 'metoo': 3, 'space_item_id': null},
        ],
      });
      expect(q.orgName, 'كلية الحاسبات');
      expect(q.open.single.metoo, 3);
      expect(q.open.single.itemId, isNull);
    });

    test('timetable grid, loads and plans', () {
      final g = GoTtGrid.fromJson(_grid());
      expect(g.version.signoffs, {4: 'م/12'});
      expect(g.placements.single.fit, GoFit.amber);
      expect(g.placements.single.hard.single, contains('تعارض'));
      expect(g.periods.last.from, '09:45');
      expect(g.tray.single.left, 2);
      final l = GoLoadRow.fromJson({'user_id': 1, 'name': _long, 'rank_ar': 'أستاذ', 'hours': 10, 'quota': 8, 'excess': 2});
      expect(l.excess, 2);
      final p = GoPlan.fromJson({
        'id': 1,
        'title': 'الخطة التنفيذية',
        'summary': {'initiatives': 4, 'done': 1, 'late': 1},
        'lanes': [
          {
            'id': 1,
            'kind': 'goal',
            'title': 'تطوير البنية التحتية',
            'objectives': [
              {
                'id': 2,
                'kind': 'objective',
                'title': 'تحديث المعامل',
                'items': [
                  {'id': 3, 'kind': 'initiative', 'title': 'شراء أجهزة', 'late': true},
                ],
              },
            ],
          },
        ],
      });
      expect(p.lanes.single.children.single.children.single.late, isTrue);
      expect(p.late, 1);
    });

    test('fit, chips and the public QR link', () {
      expect(goFit('hard'), GoFit.hard);
      expect(goFit(''), GoFit.ok);
      expect(goSpaceChip('active'), GovChipCategory.positive);
      expect(goSpaceChip('out_of_service'), GovChipCategory.negative);
      expect(goSpaceLinkFromRoute('/gov/space/5/abcDEF1234'), (5, 'abcDEF1234'));
      expect(goSpaceLinkFromRoute('/app/gov/space/5/abcDEF1234?x=1'), (5, 'abcDEF1234'));
      expect(goSpaceLinkFromRoute('/gov/space/x/abcDEF1234'), isNull);
      expect(goSpaceLinkFromRoute('/gov/space/5/ab'), isNull);
      expect(goSpaceLinkFromRoute(null), isNull);
    });

    test('every gov.sp_ / tt_ / pl_ key used by the pages has Arabic and English', () {
      final t = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
      final src = File('lib/features/org/govorg/go_space_pages.dart').readAsStringSync();
      final keys = {for (final m in RegExp(r"gs\('([a-z0-9_]+)'").allMatches(src)) m.group(1)!};
      expect(keys, isNotEmpty);
      for (final k in keys) {
        final e = t['gov.$k'];
        expect(e, isA<Map>(), reason: 'gov.$k');
        expect('${e['ar']}'.trim(), isNotEmpty, reason: 'gov.$k ar');
        expect('${e['en']}'.trim(), isNotEmpty, reason: 'gov.$k en');
      }
      for (final f in ['sp_band_', 'sp_fit_', 'sp_line_']) {
        expect(t.keys.where((k) => k.startsWith('gov.$f')).length, 3, reason: f);
      }
      expect(t['gov.sp_qr_done']['ar'], contains('{n}'));
      expect('${t['gov.sp_title']['ar']}${t['gov.tt_title']['ar']}', isNot(contains('كورس')));
    });
  });

  group('layout', () {
    testWidgets('spaces register, my spaces and one space', (t) async {
      final all = [GoSpace.fromJson(_space()), GoSpace.fromJson(_space(status: 'out_of_service', full: false))];
      await expectNoLayoutErrors(t, () => GoSpacesBody(spaces: all, onOpen: (_) {}, onAdd: () {}, onType: (_) {}));
      await expectNoLayoutErrors(t, () => const GoSpacesBody(spaces: []));
      await expectNoLayoutErrors(t, () => GoMySpacesBody(spaces: all, onOpen: (_) {}));
      await expectNoLayoutErrors(t, () => const GoMySpacesBody(spaces: []));
      await expectNoLayoutErrors(
          t,
          () => GoSpaceBody(
              space: all.last, onStatus: (_) {}, onCapacity: () {}, onReport: () {}, onBook: () {}, onItem: (_) {}, onSignReadiness: (_) {}, onTicket: (_) {}));
      await expectNoLayoutErrors(t, () => GoSpaceBody(space: GoSpace.fromJson(const {'id': 1, 'name': _room})));
    });

    testWidgets('readiness, find a room, bookings and the QR page', (t) async {
      final r = GoReadiness.fromJson({
        'id': 1,
        'status': 'due',
        'lines': [
          for (var i = 0; i < 7; i++) {'key': 'k$i', 'label_ar': 'طفاية الحريق صالحة وتاريخ انتهاء الصلاحية مسجل عليها $i', 'state': i.isEven ? 'ok' : null},
        ],
        'signers': [_long],
      });
      await expectNoLayoutErrors(t, () => GoReadinessBody(check: r, states: const {'k1': 'not_ok', 'k3': 'na'}, onState: (_, _) {}, onSign: () {}));
      final rooms = [
        for (final f in ['ok', 'amber', 'hard']) GoRoomOption.fromJson({'space_id': 1, 'name': _room, 'capacity': 150, 'fit': f, 'fit_label': '28 طالباً / 22 جهازاً'}),
      ];
      // The body sits inside the page's ListView.
      await expectNoLayoutErrors(t, () => SingleChildScrollView(child: GoFindRoomBody(rooms: rooms, onPick: (_) {}, searched: true)));
      await expectNoLayoutErrors(t, () => const GoFindRoomBody(rooms: [], searched: true));
      final b = GoBooking.fromJson({
        'id': 1,
        'space': _room,
        'purpose': 'ندوة علمية عن تطبيقات الذكاء الاصطناعي في التعليم الجامعي',
        'slots': [
          {'date': '2026-12-20', 'from': '15:00', 'to': '16:00'},
        ],
        'attendees': 120,
        'requester': {'name': _long},
        'request_number': 'SP-2026-00001',
      });
      await expectNoLayoutErrors(t, () => GoBookingsBody(bookings: [b, b], onDecide: (_, _) {}));
      await expectNoLayoutErrors(t, () => const GoBookingsBody(bookings: []));
      final q = GoQrCard.fromJson({
        'org': {'name_ar': 'كلية الحاسبات والمعلومات'},
        'space': {'name': _room},
        'sectors': ['ac', 'computers', 'electrical', 'plumbing', 'audio_visual', 'carpentry', 'safety', 'cleanliness'],
        'open_tickets': [
          {'id': 1, 'sector': 'ac', 'metoo': 3},
        ],
      });
      await expectNoLayoutErrors(t, () => GoQrReportBody(card: q, sector: 'ac', onSector: (_) {}, onSend: () {}, onMeToo: (_) {}));
      await expectNoLayoutErrors(t, () => GoQrReportBody(card: q, done: 'SP-2026-00042'));
    });

    testWidgets('maintenance board and one ticket', (t) async {
      final b = GoBoard.fromJson({
        'columns': {
          for (final k in GoBoard.boardColumns) k: [_ticket(status: k), _ticket(status: k)],
        },
        'can_assign': true,
      });
      await expectNoLayoutErrors(t, () => GoBoardBody(board: b, onOpen: (_) {}));
      await expectNoLayoutErrors(t, () => const GoBoardBody(board: GoBoard()));
      final all = ['assign', 'start', 'wait', 'fix', 'confirm', 'reopen', 'cannot_repair', 'duplicate', 'reject', 'confirm_block'];
      await expectNoLayoutErrors(t, () => GoTicketBody(ticket: GoTicket.fromJson(_ticket(status: 'waiting', actions: all)), onAction: (_) {}));
      await expectNoLayoutErrors(t, () => GoTicketBody(ticket: GoTicket.fromJson(const {'id': 1})));
    });

    testWidgets('timetable versions, builder, loads and the plans road', (t) async {
      final v = [
        for (final s in ['draft', 'department_review', 'committee_review', 'approved', 'published']) GoTtVersion.fromJson({'id': 1, 'status': s, 'name': 'جدول الفصل الأول 2026/2027', 'revision': 4}),
      ];
      await expectNoLayoutErrors(t, () => GoVersionsBody(versions: v, onOpen: (_) {}));
      await expectNoLayoutErrors(t, () => const GoVersionsBody(versions: []));
      await expectNoLayoutErrors(
          t,
          () => GoBuilderBody(
              grid: GoTtGrid.fromJson(_grid()), onPlacement: (_) {}, onTray: (_) {}, onAutoplace: () {}, onUndo: () {}, onStep: (_) {}, onLoads: () {}));
      await expectNoLayoutErrors(t, () => GoBuilderBody(grid: GoTtGrid.fromJson(const {'version': {'id': 1}})));
      final rows = [
        GoLoadRow.fromJson({'user_id': 1, 'name': _long, 'rank_ar': 'أستاذ مساعد', 'hours': 14, 'quota': 10, 'excess': 4}),
        GoLoadRow.fromJson({'user_id': 2, 'name': _long, 'rank_ar': 'مدرس', 'hours': 6, 'quota': 12, 'shortfall': 6}),
      ];
      await expectNoLayoutErrors(t, () => GoLoadsBody(rows: rows));
      await expectNoLayoutErrors(t, () => const GoLoadsBody(rows: []));
      final p = GoPlan.fromJson({
        'id': 1,
        'title': 'الخطة التنفيذية لكلية الحاسبات والمعلومات للعام الجامعي 2026/2027',
        'status': 'active',
        'summary': {'initiatives': 3, 'done': 1, 'late': 1},
        'lanes': [
          {
            'id': 1,
            'kind': 'goal',
            'title': 'تطوير البنية التحتية التعليمية والبحثية للكلية',
            'objectives': [
              {
                'id': 2,
                'kind': 'objective',
                'title': 'تحديث المعامل',
                'items': [
                  for (final s in ['on_track', 'at_risk', 'done']) {'id': 3, 'kind': 'initiative', 'title': 'شراء أجهزة حاسب حديثة لمعامل الفرقة الأولى', 'unit': 'وحدة المعامل', 'status': s, 'ends_on': '2027-06-30', 'late': s == 'at_risk'},
                ],
              },
            ],
          },
        ],
      });
      await expectNoLayoutErrors(t, () => GoPlanRoadBody(plan: p));
      await expectNoLayoutErrors(t, () => const GoPlanRoadBody(plan: GoPlan(id: 1)));
    });
  });
}
