// The shared parts of the teacher's exam pages (hub/tea_sections.dart): no overflow on any size, both languages.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/hub/tea_sections.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _long = 'A very long exam title that does not fit on one line of a small phone, second semester 2026';

void main() {
  testWidgets('TeaPage: hero, steps, cards and the pinned foot', (t) => expectNoLayoutErrors(
      t,
      () => TeaPage(
            bar: 'Exam',
            kicker: 'Biology',
            title: _long,
            subtitle: _long,
            primary: AppButton.onHero(label: 'Publish', onPressed: () {}),
            stats: const [(value: '12', label: 'questions'), (value: '40', label: 'marks')],
            steps: TeaSteps(steps: teaSteps(const ['Where', 'How', 'Questions', 'Settings'], 2, onTap: (_) {})),
            foot: TeaFootBar(child: AppButton.primary(label: 'Save', expand: true, onPressed: () {})),
            children: const [AppCard(child: TeaHead(_long, subtitle: _long, trailing: TeaBadge('12')))],
          ),
      frames: 3));

  testWidgets('TeaPage with a body of its own', (t) => expectNoLayoutErrors(
      t, () => TeaPage(bar: 'Review', title: _long, fill: ListView(children: const [AppCard(child: Text(_long))])),
      frames: 3));

  testWidgets('sections, boxes, blocks and small parts', (t) => expectNoLayoutErrors(
      t,
      () => SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const TeaSections(children: [AppSectionTitle(_long), Text(_long), AppSectionTitle('Two'), Text('b')], tail: [Text('tail')]),
              TeaBox(selected: true, onTap: () {}, child: const Text(_long)),
              for (final tone in AppBlockTone.values) TeaBlock(tone: tone, child: const Text(_long)),
              Wrap(children: [const TeaNumber(120), TeaPill(icon: Icons.add_rounded, label: _long, onTap: () {}), const TeaBadge(_long, icon: Icons.check_rounded)]),
              TeaBanner(icon: Icons.info_outline_rounded, text: _long, action: AppButton.link(label: 'Try again', onPressed: () {})),
              Row(children: [const Expanded(child: Text(_long)), TeaStepper(value: '500', less: 'Less', more: 'More', label: 'Copies', onMinus: () {}, onPlus: null)]),
            ]),
          ),
      frames: 3));

  testWidgets('teaPrompt gives back the text, or nothing when cancelled', (t) async {
    String? out = 'unset';
    Future<void> open() async {
      await t.pumpWidget(layoutHost(
          Builder(builder: (ctx) => TextButton(onPressed: () async => out = await teaPrompt(ctx, title: 'Name', label: _long, initial: 'a', confirmLabel: 'Save', cancelLabel: 'Cancel'), child: const Text('open')))));
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
    }

    await open();
    await t.enterText(find.byType(TextField), 'b');
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(out, 'b');
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(out, isNull);
  });
}
