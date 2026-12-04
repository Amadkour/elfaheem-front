// The goldens' stand-in for a sheet or a dialog: the view on the paper surface over the scrim, at the bottom of a
// phone and in the middle of a wide window (the harness captures the page, not the overlay above it).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

class KSheetHost extends StatelessWidget {
  const KSheetHost({super.key, required this.child, this.width = AppWidth.strip + AppSpace.xxl, this.role = AppRoleAccent.superAdmin});

  final Widget child;
  final double width;
  final AppRoleAccent role;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final phone = MediaQuery.sizeOf(context).width < 600;
    final radius = phone
        ? const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet))
        : BorderRadius.circular(AppRadius.sheet);
    return AppAreaScope.role(
      role: role,
      child: Scaffold(
        backgroundColor: appScrimColor(context),
        body: Align(
          alignment: phone ? Alignment.bottomCenter : Alignment.center,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: phone ? double.infinity : width, maxHeight: MediaQuery.sizeOf(context).height * .92),
            child: Material(color: c.cardBg, borderRadius: radius, clipBehavior: Clip.antiAlias, child: child),
          ),
        ),
      ),
    );
  }
}
