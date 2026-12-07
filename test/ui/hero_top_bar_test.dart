// v11 P5 (the owner): "the top bar takes the top component's colour when the page has one". A full-bleed AppHero
// claims its route; the bar above it (a pushed page's AppKitPageBar, the shell's top bar over a tab's first page)
// then wears the hero's colour (AppHeroBarFill) with the on-hero inks. A page without a hero keeps the light bar,
// and the bar lets go when the hero leaves.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_header.dart' show AppKitPageBar;
import 'package:flutter_education_app/design/app_hero.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

void main() {
  setUp(() => AppConfig.lang = 'en');

  testWidgets('a page with a hero: the bar wears its colour; without one, the light bar', (tester) async {
    final hero = ValueNotifier(true);
    addTearDown(hero.dispose);
    await tester.pumpWidget(layoutHost(
      ValueListenableBuilder<bool>(
        valueListenable: hero,
        builder: (context, on, _) => Column(children: [
          const AppKitPageBar(title: 'Library'),
          if (on) const AppHero(title: 'My library', wipe: false),
        ]),
      ),
      scale: 1,
    ));
    await tester.pump();
    await tester.pump();
    expect(find.byType(AppHeroBarFill), findsOneWidget);

    hero.value = false;
    await tester.pump();
    await tester.pump();
    expect(find.byType(AppHeroBarFill), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
