// The join-your-university card of the student's More page (P5-M): which state it is in, and that a tap reaches
// the page exactly once; the layout at every size.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/org/org_more_entry.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

Map<String, dynamic> _m(String status, [String name = 'Cairo']) => {
      'status': status,
      'organization': {'name_en': name, 'type': 'university'},
    };

void main() {
  group('orgMoreOf', () {
    test('not loaded, no seed: none', () {
      expect(orgMoreOf(loaded: false, mine: const [], seed: const []).state, OrgMoreState.none);
    });
    test('not loaded, a seed: member', () {
      final r = orgMoreOf(loaded: false, mine: const [], seed: [_m('active')]);
      expect(r.state, OrgMoreState.member);
      expect(r.org?['name_en'], 'Cairo');
    });
    test('loaded, two active: member with count 2', () {
      final r = orgMoreOf(loaded: true, mine: [_m('pending'), _m('active'), _m('active', 'Ain')], seed: const []);
      expect(r.state, OrgMoreState.member);
      expect(r.count, 2);
      expect(r.org?['name_en'], 'Cairo');
    });
    test('loaded, pending only: pending', () {
      expect(orgMoreOf(loaded: true, mine: [_m('pending')], seed: const []).state, OrgMoreState.pending);
    });
    test('loaded, empty: none (the seed no longer counts)', () {
      expect(orgMoreOf(loaded: true, mine: const [], seed: [_m('active')]).state, OrgMoreState.none);
    });
  });

  group('OrgMoreCard', () {
    testWidgets('the CTA of the join card calls onTap once', (tester) async {
      var n = 0;
      await tester.pumpWidget(layoutHost(OrgMoreCard(state: OrgMoreState.none, onTap: () => n++), scale: 1));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('more.org.join.cta')));
      await tester.pump();
      expect(n, 1);
      await tester.pumpWidget(const SizedBox());
    });

    for (final st in [OrgMoreState.member, OrgMoreState.pending]) {
      testWidgets('the ${st.name} row calls onTap once', (tester) async {
        var n = 0;
        await tester.pumpWidget(layoutHost(OrgMoreCard(state: st, orgName: 'Cairo', orgCount: 2, onTap: () => n++), scale: 1));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.byKey(const ValueKey('more.org.row')));
        await tester.pump();
        expect(n, 1);
        await tester.pumpWidget(const SizedBox());
      });
    }

    for (final st in OrgMoreState.values) {
      testWidgets('lays out (${st.name})', (tester) async {
        await expectNoLayoutErrors(
            tester, () => OrgMoreCard(state: st, orgName: 'اسم مؤسسة طويل جداً يختبر التفاف النص في البطاقة كلها', orgCount: 3, onTap: () {}));
      });
    }
  });
}
