// Review renders of the logo loader (lib/design/app_logo_loader.dart), compared by eye:
//
//   flutter test test/visual/loader --update-goldens
//
// → test/visual/loader/goldens/loader_<light|dark>.png: eight frames of one loop (columns) at the three sizes
//   (rows), then the one-ink loader on the primary fill; and splash_<light|dark>_<t>.png: the boot splash at a few
//   moments (0 s = the native splash's frame).
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_logo_loader.dart';
import 'package:flutter_education_app/design/app_logo_mark.dart';
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/design/boot_splash.dart';
import 'package:flutter_test/flutter_test.dart';

const _shot = ValueKey('shot');
const _phases = <double>[0.06, 0.18, 0.28, 0.40, 0.56, 0.72, 0.82, 0.94];

class _Sheet extends StatelessWidget {
  const _Sheet();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget cell(double side, double phase, {Color? ink}) {
      final f = AppLogoLoader.frameAt(phase);
      return SizedBox.square(
        dimension: side,
        child: CustomPaint(
          painter: AppLogoPainter(
            primary: ink ?? c.primary,
            accent: ink ?? c.accent2Base,
            head: f.head,
            tail: f.tail,
            ghost: AppLogoLoader.print,
          ),
        ),
      );
    }

    Widget row(double side, {Color? ink, Color? fill}) => Container(
          color: fill,
          padding: const EdgeInsets.all(AppSpace.md),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (final p in _phases) Padding(padding: const EdgeInsets.all(AppSpace.sm), child: cell(side, p, ink: ink)),
          ]),
        );

    return ColoredBox(
      color: c.background,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final s in AppLogoLoaderSize.values) row(s.dimension),
        row(AppLogoLoaderSize.small.dimension, ink: c.onHero, fill: c.primaryFill),
        row(AppLogoLoaderSize.medium.dimension, ink: c.onHero, fill: c.primaryFill),
      ]),
    );
  }
}

void main() {
  for (final dark in const [false, true]) {
    testWidgets('logo loader frames ${dark ? 'dark' : 'light'}', (tester) async {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(2400, 1400);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final theme = ThemeConfigProvider(api: ApiClient());
      await tester.pumpWidget(ThemeConfigScope(
        provider: theme,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme.materialTheme(dark: false),
          darkTheme: theme.materialTheme(dark: true),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          home: const Align(alignment: Alignment.topLeft, child: RepaintBoundary(key: _shot, child: _Sheet())),
        ),
      ));
      await tester.pump();
      await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/loader_${dark ? 'dark' : 'light'}.png'));
    });

    testWidgets('boot splash ${dark ? 'dark' : 'light'}', (tester) async {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(780, 1688);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final prev = AppConfig.lang;
      AppConfig.lang = 'en';
      addTearDown(() => AppConfig.lang = prev);
      SplashTheme.dark.value = dark;
      addTearDown(() => SplashTheme.dark.value = null);
      for (final t in const [0.0, 0.6, 1.0, 1.4, 2.0]) {
        final s = SplashState()
          ..clockOffset = t
          ..steps = 4
          ..expected = 10
          ..tagline = 'Learn anywhere'
          ..version = '1.0.1';
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(RepaintBoundary(key: _shot, child: BootSplash(state: s)));
        await expectLater(
            find.byKey(_shot), matchesGoldenFile('goldens/splash_${dark ? 'dark' : 'light'}_${(t * 10).round()}.png'));
      }
      await tester.pumpWidget(const SizedBox());
    });
  }
}
