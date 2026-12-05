// lib/design/app_logo_loader.dart
//
// THE loading animation: the app's mark writes itself in one stroke of the pen (the petrol n from its dot, into the
// orange b, the stem rising as the pen passes), rests for a beat as the whole logo, then is wiped the same way,
// over a faint print of the mark so the shape never leaves the screen.
//
//   const AppLogoLoader()                              a page or a section loading (medium)
//   const AppLogoLoader(size: AppLogoLoaderSize.small) inline, beside a line of text
//   const AppLogoLoader(size: AppLogoLoaderSize.large) a whole screen waiting (the boot splash draws the same
//                                                      frames itself, on its own clock: boot_splash.dart)
//   AppLogoLoader(color: c.onHero)                     one ink, on a hero or a filled button
//
// Lists still load as skeletons (AppListSkeleton) and a button's own busy mark stays the small ring
// (AppBusySpinner): this is for "the page is not here yet". The shape lives in app_logo_mark.dart, the colours are
// the theme's (primary + the warm accent), so another product gets its own logo and palette with no change here.
// Under Reduce motion, and while another page covers this one, it stands still as the whole mark.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/config/app_config.dart';

import 'app_display.dart' show syncMotionLoop;
import 'app_logo_mark.dart';
import 'app_tokens.dart';

/// The three sizes of the loader (the side of its square box).
enum AppLogoLoaderSize {
  /// Inline: beside a line of text, in a row.
  small(AppIconSize.lg),

  /// A page or a section loading.
  medium(AppTouch.primary),

  /// A whole screen waiting.
  large(AppTouch.primary * 2);

  const AppLogoLoaderSize(this.dimension);
  final double dimension;
}

class AppLogoLoader extends StatefulWidget {
  const AppLogoLoader({super.key, this.size = AppLogoLoaderSize.medium, this.dimension, this.color, this.label});

  final AppLogoLoaderSize size;

  /// The side of the box when none of the three sizes fits (a caller's own slot); wins over [size].
  final double? dimension;

  /// One ink for the whole mark (on a hero, a filled button); default the theme's primary + warm accent.
  final Color? color;

  /// What the screen reader says; default "Loading…".
  final String? label;

  /// One loop: write, rest, wipe.
  static const Duration period = Duration(milliseconds: 1500);

  /// Where in the loop the mark is whole: the still frame (Reduce motion, a covered page) and the frame the boot
  /// splash starts from, so the native splash's logo carries on without a jump.
  static const double whole = 0.56;

  /// The faint print of the mark under the moving ink.
  static const double print = 0.14;

  static const double _written = 0.50, _wipeFrom = 0.62;

  /// The pen at [phase] (0 → 1 of one loop): how far the head has written and how far the wipe has followed.
  static ({double head, double tail}) frameAt(double phase) {
    final p = phase - phase.floorToDouble();
    if (p < _written) return (head: AppMotion.emphasized.transform(p / _written), tail: 0);
    if (p <= _wipeFrom) return (head: 1, tail: 0);
    return (head: 1, tail: AppMotion.emphasized.transform((p - _wipeFrom) / (1 - _wipeFrom)));
  }

  @override
  State<AppLogoLoader> createState() => _AppLogoLoaderState();
}

class _AppLogoLoaderState extends State<AppLogoLoader> with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(vsync: this, duration: AppLogoLoader.period);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncMotionLoop(context, _loop, rest: AppLogoLoader.whole);
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final side = widget.dimension ?? widget.size.dimension;
    final primary = widget.color ?? c.primary, accent = widget.color ?? c.accent2Base;
    return Semantics(
      label: widget.label ?? 'ds_loading'.tr,
      container: true,
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: side,
          child: AnimatedBuilder(
            animation: _loop,
            builder: (context, _) {
              final f = AppLogoLoader.frameAt(_loop.value);
              return CustomPaint(
                painter: AppLogoPainter(
                  primary: primary,
                  accent: accent,
                  head: f.head,
                  tail: f.tail,
                  ghost: AppLogoLoader.print,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
