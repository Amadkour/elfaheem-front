// Gov-org Phase 9 (B3 procurement and warehouses; D-2640 – D-2646): the payload readers, the asset QR link, the
// string keys and every plain-value body on every screen size.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/design/gov/gov_blocks.dart';
import 'package:flutter_education_app/features/org/advising/adv_draft_store.dart' show AdvDraftBackend;
import 'package:flutter_education_app/features/org/govorg/go_prw_models.dart';
import 'package:flutter_education_app/features/org/govorg/go_prw_more_models.dart';
import 'package:flutter_education_app/features/org/govorg/go_prw_offline.dart';
import 'package:flutter_education_app/features/org/govorg/go_prw_pages.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

const _long = 'عبد الرحمن محمد عبد العزيز السيد الشرقاوي';
const _item = 'حبر طابعة ليزر أسود عالي السعة متوافق مع طابعات المكاتب الإدارية';
const _room = 'معمل الحاسبات الرئيسي بالدور الثالث في مبنى الكليات الجديد';

Map<String, dynamic> _custody({String status = 'active', bool asset = true, bool ack = false}) => {
      'id': 3,
      'kind': 'personal',
      'status': status,
      'qty': asset ? 1 : 12.5,
      'person': {'name': _long},
      'item': {'name': _item, 'uom': 'عبوة'},
      if (asset) 'asset': {'id': 9, 'tag': 'FCI-2026-000123', 'serial': 'SN-99887766', 'position': 'الطاولة الثالثة يسار الباب', 'condition': 'working'},
      'space': {'id': 4, 'name': _room},
      'can_ack': ack,
      'mine': true,
    };

PwHome _home({bool busy = true}) => PwHome.fromJson({
      'big': [
        {'key': 'receive', 'label_ar': 'استلام', 'count': busy ? 3 : 0},
        {'key': 'issue', 'label_ar': 'صرف', 'count': busy ? 120 : 0},
        {'key': 'return', 'label_ar': 'ارتجاع', 'count': 0},
      ],
      'small': [
        for (final k in ['shelves', 'stocktake', 'custody', 'disposal', 'reports']) {'key': k, 'count': busy ? 7 : null},
      ],
      'today': busy
          ? [
              {'key': 'receive', 'text_ar': 'x'},
              {'key': 'issue', 'text_ar': 'y'},
            ]
          : [],
      'roles': {'storekeeper': true},
    });

PwCase _case() => PwCase.fromJson({
      'id': 5,
      'subject': 'توريد أجهزة حاسب لمعمل الحاسبات الرئيسي وملحقاتها وفق المواصفات المعتمدة',
      'estimate': 1250000,
      'status': 'budget_confirmed',
      'budget_light': 'green',
      'steps': [
        {'label_ar': 'فحص المخازن', 'done': true},
        {'label_ar': 'الارتباط المالي', 'done': true},
        {'label_ar': 'اعتماد الطريقة', 'current': true},
        {'label_ar': 'تلقّي العروض'},
      ],
      'advisor': {
        'methods': [
          {'method': 'public_tender', 'name_ar': 'مناقصة عامة', 'level': 'head'},
          {'method': 'direct_agreement', 'name_ar': 'اتفاق مباشر', 'level': 'minister', 'justification': true},
        ],
        'committees': {'mof_rep': true, 'state_council': false},
      },
      'offers': [
        {'id': 1, 'supplier': 'الشركة المصرية الحديثة لتوريدات الحاسبات ونظم المعلومات', 'total': 1190000, 'preferred': true},
        {'id': 2, 'supplier': 'B', 'total': 1230000.5},
      ],
      'lowest_id': 1,
    });

void main() {
  group('readers', () {
    test('home, custody, asset and stocktake read tolerantly', () {
      final h = _home();
      expect(h.big.map((t) => t.count), [3, 120, 0]);
      expect(h.today.first, ('receive', 'x'));
      expect(h.storekeeper, isTrue);
      expect(PwHome.fromJson(const {}).big, isEmpty);

      final c = PwCustody.fromJson(_custody(ack: true));
      expect((c.assetId, c.tag, c.spaceId, c.canAck, c.condition), (9, 'FCI-2026-000123', 4, true, 'working'));
      final m = PwMyCustody.fromJson({
        'groups': [
          {'space': {'id': 4, 'name': _room}, 'items': [_custody()]},
        ],
        'pending': 2,
        'my_spaces': [
          {'id': 4, 'name': _room},
        ],
      });
      expect((m.groups.single.spaceId, m.pending, m.mySpaces.single.$1), (4, 2, 4));

      final a = PwAsset.fromJson({'id': 9, 'tag': 'T1', 'item': {'name': 'جهاز'}, 'warranty_days': 12, 'maintenance': [{'sector': 'computers', 'status': 'new'}]});
      expect((a.name, a.warrantyDays, a.maintenance.single), ('جهاز', 12, ('computers', 'new')));

      final p = PwPublicAsset.fromJson({'org': {'name_ar': 'كلية'}, 'asset': {'tag': 'T1', 'name': 'جهاز'}, 'fault': {'space_token': 'abcDEF1234'}});
      expect((p.org, p.tag, p.spaceToken), ('كلية', 'T1', 'abcDEF1234'));

      final s = PwStocktake.fromJson({
        'id': 1,
        'status': 'review',
        'progress': {'done': 1, 'total': 2},
        'lines': [
          {'key': 'c:1', 'name': 'ورق', 'book': 10, 'counted': 8, 'variance': -2, 'kind': 'shortage'},
        ],
      });
      expect((s.done, s.total, s.lines.single.kind, s.lines.single.variance), (1, 2, 'shortage', -2.0));
    });

    test('issue, basket, case and receipt', () {
      final x = PwIssue.fromJson({
        'id': 2,
        'lines': [
          {'catalog_id': 7, 'name': 'ورق', 'qty': 10, 'issued': 4, 'available': 50},
        ],
        'sentence': 'صرف 6',
      });
      expect((x.lines.single.remaining, x.lines.single.available), (6.0, 50.0));
      final b = PwBasketLine.fromJson({'key': 'c:7', 'total': 3, 'line_ids': [1, '2', null], 'units': [{'name': 'قسم', 'qty': 3}]});
      expect(b.lineIds, [1, 2]);
      final c = _case();
      expect((c.methods.length, c.mofRep, c.lowestId, c.steps[2].$3), (2, true, 1, true));
      final r = PwReceipt.fromJson({'id': 1, 'status': 'decided', 'lines': [{'name': 'ورق', 'delivered': 5, 'accepted': 4}], 'rejection': {'withdraw_by': '2026-12-20'}});
      expect((r.lines.single.$3, r.withdrawBy), (4.0, '2026-12-20'));
      expect(pwQty(3), '3');
      expect(pwQty(2.5), '2.5');
      expect(pwChip('pending_ack'), GovChipCategory.withUnit);
      expect(pwChip('reversed'), GovChipCategory.negative);
    });

    test('the asset QR link', () {
      expect(goAssetLinkFromRoute('/gov/asset/5/abcDEF1234'), (5, 'abcDEF1234'));
      expect(goAssetLinkFromRoute('/app/gov/asset/5/abcDEF1234?x=1'), (5, 'abcDEF1234'));
      expect(goAssetLinkFromRoute('/gov/space/5/abcDEF1234'), isNull);
      expect(goAssetLinkFromRoute('/gov/asset/5/ab'), isNull);
      expect(goAssetLinkFromRoute(null), isNull);
    });

    test('every gov.pw_ key used by the pages has Arabic and English', () {
      final t = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
      final src = File('lib/features/org/govorg/go_prw_pages.dart').readAsStringSync() + File('lib/features/org/govorg/go_prw_more_pages.dart').readAsStringSync();
      final keys = {for (final m in RegExp(r"gs\('([a-z0-9_]+)'").allMatches(src)) m.group(1)!};
      expect(keys.length, greaterThan(40));
      // the keys built from a server value
      for (final k in GoPrwHomeBody.opens) {
        keys.add('pw_tile_$k');
      }
      keys.addAll(['pw_tile_receive_sub', 'pw_tile_issue_sub', 'pw_tile_return_sub', 'pw_today_receive', 'pw_today_issue', 'pw_today_return']);
      for (final f in ['level_green', 'level_amber', 'level_red', 'var_shortage', 'var_surplus', 'light_green', 'light_amber', 'light_red']) {
        keys.add('pw_$f');
      }
      for (final k in ['people', 'places', 'pending', 'leaving']) {
        keys.add('pw_tab_$k');
      }
      for (final k in ['from_stock', 'below_min', 'unacknowledged', 'open_losses', 'without_photo', 'stagnant']) {
        keys.add('pw_kpi_$k');
      }
      for (final k in pwThresholdKeys) {
        keys.add('pw_th_$k');
      }
      for (final k in ['dean', 'external']) {
        keys.add('pw_appr_$k');
      }
      for (final k in ['goods', 'services', 'works']) {
        keys.add('pw_nature_$k');
      }
      for (final k in ['opening', 'award', 'inspection', 'standing']) {
        keys.add('pw_com_$k');
      }
      for (final k in ['opening', 'award']) {
        keys.add('pw_session_$k');
      }
      for (final k in ['rejected', 'upheld']) {
        keys.add('pw_outcome_$k');
      }
      for (final k in keys) {
        final e = t['gov.$k'];
        expect(e, isA<Map>(), reason: 'gov.$k');
        expect('${e['ar']}'.trim(), isNotEmpty, reason: 'gov.$k ar');
        expect('${e['en']}'.trim(), isNotEmpty, reason: 'gov.$k en');
      }
      final ar = [for (final e in t.entries) if (e.key.startsWith('gov.pw_')) '${(e.value as Map)['ar']}'].join(' ');
      expect(ar, isNot(contains('كورس')));
      expect(t['gov.pw_today_issue']['ar'], contains('{n}'));
    });
  });

  group('layout', () {
    testWidgets('home, issue queue and shelves', (t) async {
      await expectNoLayoutErrors(t, () => GoPrwHomeBody(home: _home(), onTile: (_) {}));
      await expectNoLayoutErrors(t, () => GoPrwHomeBody(home: _home(busy: false)));
      final issue = PwIssue.fromJson({
        'id': 2,
        'number': 'WH-2026-00042',
        'status': 'approved',
        'lines': [
          {'catalog_id': 7, 'name': _item, 'uom': 'عبوة', 'qty': 10, 'issued': 4, 'available': 50},
        ],
        'space': {'name': _room},
        'sentence': 'سيُصرف 6 عبوات من $_item إلى $_long في $_room وتُسجَّل في عهدته',
      });
      await expectNoLayoutErrors(t, () => GoIssueQueueBody(issues: [issue, issue], onConfirm: (_) {}, onPartial: (_) {}));
      await expectNoLayoutErrors(t, () => const GoIssueQueueBody(issues: []));
      final shelves = PwShelves.fromJson({
        'warehouses': [
          {'id': 1, 'name': 'المخزن الرئيسي'},
          {'id': 2, 'name': 'مخزن الأدوات الكتابية والمطبوعات'},
        ],
        'warehouse_id': 1,
        'rows': [
          {
            'shelf': {'label': 'رف A-1'},
            'items': [
              for (final l in ['red', 'amber', 'green']) {'id': 1, 'code': 'C-100', 'name': _item, 'uom': 'عبوة', 'balance': 1234.5, 'level': l},
            ],
          },
        ],
      });
      await expectNoLayoutErrors(t, () => GoShelvesBody(shelves: shelves, onWarehouse: (_) {}, onItem: (_) {}));
      await expectNoLayoutErrors(t, () => GoShelvesBody(shelves: PwShelves.fromJson(const {'empty_ar': 'لا توجد أصناف'})));
    });

    testWidgets('custody, my custody and the asset cards', (t) async {
      final mine = PwMyCustody.fromJson({
        'groups': [
          {'space': {'id': 4, 'name': _room}, 'items': [_custody(status: 'pending_ack', ack: true), _custody(), _custody(asset: false)]},
        ],
        'pending': 1,
        'my_spaces': [
          {'id': 4, 'name': _room},
          {'id': 5, 'name': 'مكتب'},
        ],
      });
      await expectNoLayoutErrors(t, () => GoMyCustodyBody(data: mine, onAck: (_) {}, onEdit: (_) {}));
      await expectNoLayoutErrors(t, () => const GoMyCustodyBody(data: PwMyCustody()));
      final list = PwCustodyList.fromJson({
        'groups': [
          {'name': _long, 'rows': [_custody(), _custody(asset: false)]},
        ],
      });
      for (var i = 0; i < 4; i++) {
        await expectNoLayoutErrors(t, () => GoCustodyBody(tab: i, list: i == 3 ? const PwCustodyList() : list, onTab: (_) {}));
      }
      final asset = PwAsset.fromJson({
        'id': 9,
        'tag': 'FCI-2026-000123',
        'item': {'name': _item},
        'status': 'in_custody',
        'status_ar': 'في العهدة',
        'custodian': {'name': _long},
        'space': {'name': _room},
        'serial': 'SN-99887766-ABCDEF',
        'warranty_days': 12,
        'maintenance': [
          {'sector': 'computers', 'status': 'new'},
        ],
        'custody_history': [
          {'person': _long, 'status': 'closed'},
        ],
      });
      await expectNoLayoutErrors(t, () => GoAssetBody(asset: asset));
      await expectNoLayoutErrors(t, () => GoAssetBody(asset: PwAsset.fromJson(const {'id': 1, 'warranty_days': -3})));
      final pub = PwPublicAsset.fromJson({'org': {'name_ar': 'كلية الحاسبات والمعلومات جامعة المنوفية'}, 'asset': {'tag': 'FCI-2026-000123', 'name': _item}, 'fault': {'space_token': 'abcDEF1234'}});
      await expectNoLayoutErrors(t, () => GoAssetPublicBody(card: pub, onFault: () {}));
    });

    testWidgets('stocktake, receipts, disposals, basket and the case', (t) async {
      for (final st in ['planned', 'counting', 'review']) {
        final s = PwStocktake.fromJson({
          'id': 1,
          'type': 'annual',
          'status': st,
          'progress': {'done': 1, 'total': 3},
          'lines': [
            {'key': 'c:1', 'name': _item, 'book': 1200, 'counted': 1180.5, 'variance': -19.5, 'kind': 'shortage'},
            {'key': 'c:2', 'name': _item, 'book': 3},
          ],
        });
        await expectNoLayoutErrors(t, () => GoStocktakeBody(stocktake: s, onCount: (_) {}, onAction: (_) {}));
      }
      final r = PwReceipt.fromJson({
        'id': 12,
        'status': 'decided',
        'source': 'supply_order',
        'lines': [
          {'name': _item, 'delivered': 100, 'accepted': 96},
        ],
        'rejection': {'withdraw_by': '2026-12-20'},
      });
      await expectNoLayoutErrors(t, () => GoReceiptsBody(receipts: [r], onPost: (_) {}));
      await expectNoLayoutErrors(t, () => const GoReceiptsBody(receipts: []));
      final d = PwDisposal.fromJson({'id': 3, 'status': 'proposed', 'cls': 'scrap', 'assets': [for (var i = 0; i < 8; i++) {'tag': 'FCI-2026-00012$i'}]});
      final sg = PwStagnant.fromJson({'name': _item, 'warehouse': 'المخزن الرئيسي', 'qty': 40, 'uom': 'عبوة', 'last_move': '2024-01-03'});
      await expectNoLayoutErrors(t, () => GoDisposalsBody(disposals: [d], stagnant: [sg]));
      await expectNoLayoutErrors(t, () => const GoDisposalsBody(disposals: [], stagnant: []));
      final b = PwBasketLine.fromJson({
        'key': 'c:7',
        'name': _item,
        'uom': 'عبوة',
        'total': 340,
        'urgent': true,
        'common_use': true,
        'units': [
          for (final u in ['قسم علوم الحاسب', 'قسم نظم المعلومات', 'قسم تكنولوجيا المعلومات']) {'name': u, 'qty': 100},
        ],
        'line_ids': [1, 2, 3],
      });
      await expectNoLayoutErrors(t, () => GoBasketBody(lines: [b], selected: const {'c:7'}, onToggle: (_) {}, onPlan: () {}, onCase: () {}));
      await expectNoLayoutErrors(t, () => const GoBasketBody(lines: []));
      await expectNoLayoutErrors(t, () => GoCaseBody(procCase: _case(), onMethod: (_) {}));
      await expectNoLayoutErrors(t, () => GoCaseBody(procCase: PwCase.fromJson(const {'id': 1, 'blocked_ar': 'بانتظار الارتباط المالي'})));
    });
    testWidgets('receive wizard, committee decision, KPIs, settings and suppliers', (t) async {
      final orders = [
        PwOpenOrder.fromJson({
          'id': 4,
          'supplier': _long,
          'lines': [
            {'catalog_id': 7, 'qty': 100, 'received': 40},
          ],
        }),
      ];
      final items = [PwItem(id: 7, name: _item, uom: 'عبوة')];
      final shelves = [(1, 'المخزن الرئيسي'), (2, 'مخزن الأدوات الكتابية والمطبوعات')];
      await expectNoLayoutErrors(t, () => GoReceiveWizardBody(warehouses: shelves, orders: orders, items: items, onSave: (_) {}));
      await expectNoLayoutErrors(t, () => const GoReceiveWizardBody(warehouses: [], orders: [], items: []));
      final dec = PwReceiptDecision.fromJson({
        'id': 12,
        'order_id': 4,
        'committee': {'chair': 3, 'members': [4, 5]},
        'inspection_due': '2026-12-20',
        'lines': [
          {'catalog_id': 7, 'name': _item, 'uom': 'عبوة', 'delivered': 60},
        ],
      });
      await expectNoLayoutErrors(t, () => GoReceiptDecisionBody(receipt: dec, onCommittee: () {}, onDecide: (_) {}));
      await expectNoLayoutErrors(t, () => GoReceiptDecisionBody(receipt: PwReceiptDecision.fromJson(const {'id': 1})));
      await expectNoLayoutErrors(t, () => GoPrwKpisBody(kpis: PwKpis.fromJson(const {'needs_from_stock_pct': 62, 'below_min': 4, 'stagnant': 2})));
      await expectNoLayoutErrors(t, () => const GoPrwKpisBody(kpis: PwKpis()));
      final settings = PwSettings(
        versions: [
          PwThresholdVersion.fromJson({'effective_from': '2019-10-01', 'citation': 'قانون التعاقدات 182 لسنة 2018 ولائحته التنفيذية 692 لسنة 2019', 'values': {for (final k in pwThresholdKeys) k: 4000000}}),
          PwThresholdVersion.fromJson({'effective_from': '2026-07-01', 'values': {}}),
        ],
        inForce: PwThresholdVersion.fromJson({'effective_from': '2026-07-01', 'citation': 'قرار', 'values': {for (final k in pwThresholdKeys) k: 1234567.5}}),
        matrix: [
          PwMatrixRow.fromJson({'id': 1, 'nature': 'goods', 'method': 'direct_agreement', 'method_ar': 'اتفاق مباشر', 'band_min': 20000, 'approver': 'external', 'locked': true, 'citation': 'المادتان 63 و81 من قانون التعاقدات'}),
          PwMatrixRow.fromJson({'id': 2, 'nature': 'works', 'method': 'low_value_purchase', 'method_ar': 'مشتريات قليلة القيمة', 'band_max': 20000, 'approver': 'dean', 'delegable': true}),
        ],
        roles: PwRoles(controllers: [(1, _long), (2, _long)]),
      );
      await expectNoLayoutErrors(t, () => GoPrwSettingsBody(settings: settings, onNewVersion: () {}, onEditRow: (_) {}, onControllers: () {}));
      await expectNoLayoutErrors(t, () => const GoPrwSettingsBody(settings: PwSettings()));
      final sup = PwSupplier.fromJson({'id': 1, 'name': _long, 'tax_no': '123-456-789', 'cr_no': '99887766', 'governorate': 'المنوفية', 'msme': true, 'local': true, 'portal_reg': 'P-20221234'});
      await expectNoLayoutErrors(t, () => GoSuppliersBody(suppliers: [sup, sup], onAdd: () {}));
      await expectNoLayoutErrors(t, () => const GoSuppliersBody(suppliers: []));
    });

    testWidgets('the form sheet and the case actions', (t) async {
      await expectNoLayoutErrors(
        t,
        () => PwFormSheet(
          title: _long,
          onPick: (_) async => null,
          fields: [
            const PwFormField('a', _long, PwKind.text, required: true, helper: _item),
            const PwFormField('b', _long, PwKind.number, initial: 12.5),
            const PwFormField('c', _long, PwKind.date, initial: '2026-12-20'),
            const PwFormField('d', _long, PwKind.flag),
            const PwFormField('e', _long, PwKind.choice, options: [('x', _item), ('y', _long)]),
            const PwFormField('f', _long, PwKind.person, initial: (1, _long)),
            const PwFormField('g', _long, PwKind.people, initial: [(1, _long), (2, _long), (3, _item)], helper: _item),
          ],
        ),
      );
      const everything = PwRoles(head: true, procurement: true, procurementHead: true, finance: true, dean: true);
      final more = PwCaseMore.fromJson({
        'method': 'direct_agreement',
        'committees': {'opening': [1, 2], 'award': [3], 'requirements': {'separate': true, 'mof_rep': true, 'state_council': true}},
        'sessions': [
          {'kind': 'opening', 'on': '2026-12-01', 'mof_rep': _long, 'state_council_rep': _long, 'minutes_ref': _item},
        ],
        'complaint_until': '2026-12-30',
        'complaint': {'grounds': _item, 'reply_by': '2026-12-25', 'reply': _item},
        'award_offer_id': 9,
        'orders': [
          {'id': 2, 'supplier': _long, 'status': 'issued', 'delivery_on': '2027-01-10', 'warranty_months': 24},
        ],
      });
      for (final st in ['stock_cleared', 'method_approved', 'sourcing', 'awarded', 'on_hold']) {
        final c = PwCase.fromJson({
          'id': 5,
          'subject': _item,
          'estimate': 1250000,
          'status': st,
          'offers': [
            {'id': 9, 'supplier': _long, 'total': 1100000},
            {'id': 10, 'supplier': _item, 'total': 1200000},
          ],
          'lowest_id': 9,
        });
        await expectNoLayoutErrors(t, () => GoCaseBody(procCase: c, more: more, roles: everything, onAction: (_) {}));
      }
      await expectNoLayoutErrors(t, () => GoCaseBody(procCase: PwCase.fromJson(const {'id': 1}), more: const PwCaseMore()));
    });
  });

  group('offline counts', () {
    test('a count is kept, sent once online, and dropped by a definite refusal', () async {
      final mem = _MemBackend();
      final sent = <List<Map<String, dynamic>>>[];
      var online = false;
      var refuse = false;
      final store = PwCountStore(
        backend: mem,
        online: () => online,
        poster: (org, sid, counts) async {
          if (refuse) throw ApiException(statusCode: 409, message: 'x');
          sent.add(counts);
        },
      );
      await store.add(PwPendingCount(orgId: 1, stocktakeId: 5, key: 'c:1', counted: 4, clientId: 'a'));
      await store.add(PwPendingCount(orgId: 1, stocktakeId: 5, key: 'c:1', counted: 6, clientId: 'b')); // typed again: replaces
      await store.add(PwPendingCount(orgId: 1, stocktakeId: 5, key: 'c:2', counted: 2, clientId: 'c'));
      expect((await store.pending(1, 5)).length, 2);
      expect(await store.flush(), 0, reason: 'offline sends nothing');
      online = true;
      expect(await store.flush(), 2);
      expect(sent.single.map((e) => e['client_id']), ['b', 'c']);
      expect(await store.pending(1, 5), isEmpty);
      await store.add(PwPendingCount(orgId: 1, stocktakeId: 5, key: 'c:3', counted: 1, clientId: 'd'));
      refuse = true;
      await store.flush();
      expect(await store.pending(1, 5), isEmpty, reason: 'a closed count drops what was saved');
    });
  });
}

class _MemBackend implements AdvDraftBackend {
  final _m = <String, String>{};

  @override
  Future<String?> read(String key) async => _m[key];

  @override
  Future<void> write(String key, String? value) async => value == null ? _m.remove(key) : _m[key] = value;
}
