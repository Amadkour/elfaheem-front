// Gov-org Phase 1 (D-2500 – D-2511): the payload readers, the gov.* strings (Arabic + English for every key, the
// word «دورات» never «كورسات»), the UX-R16 tile grid's columns, and the Part C blocks on every screen size.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/gov/gov_blocks.dart';
import 'package:flutter_education_app/features/org/govorg/go_models.dart';
import 'package:flutter_education_app/features/org/govorg/go_wiring.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

void main() {
  setUp(() => AppConfig.lang = 'ar');

  group('readers', () {
    test('structure: bands, supervisor, units, vacant head', () {
      final s = GoStructure.fromJson({
        'status': {'enabled': true, 'opted_in': true, 'status': 'active', 'wizard_step': 7, 'short_name': 'الكلية'},
        'bands': [
          {
            'key': 'VE',
            'title_ar': 'وكيل الكلية لشؤون التعليم والطلاب',
            'supervisor': {'id': 3, 'key': 'vd_education', 'title_ar': 'وكيل', 'holder': {'user_id': 9, 'name': 'سارة', 'basis': 'acting'}},
            'units': [
              {'id': 11, 'name_ar': 'شؤون الطلاب', 'kind': 'service_department', 'template_keys': ['student_affairs'], 'lane': 'VE', 'head': {'user_id': null, 'vacant': true}},
            ],
          },
          {'key': 'councils', 'title_ar': 'المجالس واللجان', 'supervisor': null, 'units': []},
        ],
        'can_manage': true,
      });
      expect(s.status.active, isTrue);
      expect(s.bands.length, 2);
      expect(s.bands.first.supervisor!.holder!.basis, 'acting');
      expect(s.bands.first.units.single.vacant, isTrue);
      expect(s.bands.first.units.single.templateKeys, ['student_affairs']);
      expect(s.bands.last.supervisor, isNull);
    });

    test('unit shell: tabs in the server order, children, council kinds', () {
      final u = GoUnit.fromJson({
        'id': 5,
        'name_ar': 'مجلس الكلية',
        'name_en': 'Faculty Council',
        'kind': 'council',
        'tabs': [
          {'key': 'overview', 'label_ar': 'نظرة عامة', 'badge': false},
          {'key': 'inbox', 'label_ar': 'الطلبات والشكاوى', 'badge': true},
        ],
        'children': [
          {'id': 6, 'name_ar': 'لجنة', 'kind': 'committee'},
        ],
        'can_manage': true,
      });
      expect([for (final t in u.tabs) t.key], ['overview', 'inbox']);
      expect(u.tabs.last.badge, isTrue);
      expect(u.isCouncil, isTrue);
      expect(u.children.single.isCouncil, isTrue);
      AppConfig.lang = 'en';
      expect(u.name, 'Faculty Council');
    });

    test('wizard rows, warnings, matrix cells, register', () {
      final w = GoWizard.fromJson({
        'step': 3,
        'done': [1, 2],
        'steps': [
          {'n': 1, 'key': 'faculty', 'title_ar': 'بيانات الكلية', 'status': 'done'},
        ],
        'rows': {
          '3': [
            {'key': 'dept_cs', 'template': 'academic_department', 'name_ar': 'علوم الحاسب', 'on': true, 'locked': false, 'multi': true, 'head_user_id': 4},
          ],
        },
        'review': {
          'warnings': [
            {'text_ar': 'لم يُحدَّد رئيس'},
          ],
        },
      });
      expect(w.done, {1, 2});
      expect(w.rows[3]!.single.headUserId, 4);
      expect(w.warnings.single, 'لم يُحدَّد رئيس');

      final m = GoMatrix.fromJson({
        'rows': [
          {'key': '*', 'name_ar': 'كل الطلبات'},
        ],
        'members': [
          {'user_id': 7, 'name': 'أحمد'},
        ],
        'cells': [
          {'user_id': 7, 'type_key': '*', 'caps': ['requests.handle']},
        ],
        'caps': ['requests.handle', 'requests.decide'],
      });
      expect(m.capsOf(7, '*'), {'requests.handle'});
      expect(m.empty, isFalse);

      final it = GoConfirmItem.fromJson({'key': 'A1-12-1', 'state': 'deferred', 'settings': [
        {'key': 'a1.delegation_max_months', 'value': 12, 'source_confidence': 'law'},
      ]});
      expect(it.pending, isTrue);
      expect(it.settings.single.valueText, '12');
    });

    test('the entry shows only with the organization flag on and the kill switch off', () {
      expect(goOrgOn({'gov_org': true}), isTrue);
      expect(goOrgOn({'gov_org': false}), isFalse);
      expect(goOrgOn(null), isFalse);
    });
  });

  test('every gov.* string has Arabic and English; Arabic says «دورات», never «كورسات»', () {
    final data = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    final gov = data.entries.where((e) => e.key.startsWith('gov.')).toList();
    expect(gov, isNotEmpty);
    for (final e in gov) {
      final v = e.value as Map<String, dynamic>;
      expect((v['ar'] as String? ?? '').trim(), isNotEmpty, reason: e.key);
      expect((v['en'] as String? ?? '').trim(), isNotEmpty, reason: e.key);
      expect(v['ar'], isNot(contains('كورس')), reason: e.key);
    }
    // every gs('…') in the gov-org screens exists
    final used = <String>{};
    for (final f in Directory('lib/features/org/govorg').listSync().whereType<File>()) {
      used.addAll(RegExp(r"gs\('([a-z_0-9]+)'\)").allMatches(f.readAsStringSync()).map((m) => m.group(1)!));
    }
    for (final k in used) {
      expect(data.containsKey('gov.$k'), isTrue, reason: 'gov.$k');
    }
  });

  test('UX-R16 columns: 4 from 1100, 3 from 800, 2 from 520, else 1', () {
    expect(govTileColumns(1366), 4);
    expect(govTileColumns(1100), 4);
    expect(govTileColumns(900), 3);
    expect(govTileColumns(600), 2);
    expect(govTileColumns(320), 1);
  });

  testWidgets('Part C blocks: no overflow on any screen size', (t) async {
    await expectNoLayoutErrors(
      t,
      () => SingleChildScrollView(
        child: Column(children: [
          Wrap(children: [
            for (final c in GovChipCategory.values) GovStatusChip(label: 'قيد المراجعة لدى الوحدة المختصة', category: c),
            const GovStatusChip(label: 'مرتجع', category: GovChipCategory.waitingApplicant, overdueLabel: 'متأخر'),
          ]),
          GovBand(
            title: 'وكيل الكلية لشؤون خدمة المجتمع وتنمية البيئة',
            supervisor: 'وكيل الكلية لشؤون خدمة المجتمع وتنمية البيئة: شاغر',
            emptyText: 'لا توجد وحدات في هذا القطاع',
            tiles: [
              for (var i = 0; i < 6; i++)
                GovTile(
                  icon: Icons.hub_rounded,
                  title: 'وحدة ذات طابع خاص (مثل مركز الاستشارات والتدريب وخدمة المجتمع) $i',
                  description: 'مركز ذاتي التمويل يقدم الاستشارات أو التدريب بمقابل',
                  number: 1234,
                  numberLabel: 'طلب مفتوح',
                  chip: const GovStatusChip(label: 'موقوفة', category: GovChipCategory.inactive),
                  onTap: () {},
                ),
            ],
          ),
          const GovBand(title: 'المجالس واللجان', tiles: [], emptyText: 'لا توجد وحدات في هذا القطاع'),
        ]),
      ),
    );
  });
}
