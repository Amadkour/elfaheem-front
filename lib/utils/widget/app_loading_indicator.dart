// lib/utils/widget/app_loading_indicator.dart
//
// The older name of the page loader, kept for the screens that use it: it now draws the logo loader
// (lib/design/app_logo_loader.dart, the mark writing itself). New code uses AppLogoLoader directly.
//
// Usage:
//   const AppLoadingIndicator()                    // a page / section loading (the loader's medium size)
//   const AppLoadingIndicator(size: 48)            // its own slot
//   const AppLoadingIndicator(showLogo: false)     // the small in-button dots (no logo)

import 'package:flutter/material.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';

import '../../config/theme/theme_config_provider.dart';
import '../../design/app_logo_loader.dart';

class AppLoadingIndicator extends StatelessWidget {
  /// The side of the widget's box; default the logo loader's medium size.
  final double? size;

  /// The colour of the in-button dots ([showLogo] false).
  final Color? ringColor;
  final bool showLogo;

  const AppLoadingIndicator({
    super.key,
    this.size,
    this.ringColor,
    this.showLogo = true,
  });

  @override
  Widget build(BuildContext context) {
    if (showLogo) return AppLogoLoader(dimension: size);
    final side = size ?? AppLogoLoaderSize.medium.dimension;
    return SizedBox(
      width: side,
      height: side,
      child: LoadingAnimationWidget.newtonCradle(color: ringColor ?? context.colors.background, size: side),
    );
  }
}
