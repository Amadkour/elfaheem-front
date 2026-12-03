// lib/utils/widget/outline_button.dart
//
// The older outlined action in a Row (it expands): the kit's secondary geometry (48 high, radius 14, the label at
// 15 · 600, icon 20) in the caller's [color]. New screens use AppButton.secondary / AppButton.danger(dangerOutline:).
// A handler that returns a Future makes it busy (the icon becomes a ring, taps ignored) until it completes (D-1937).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_async.dart';
import 'package:flutter_education_app/design/app_tokens.dart';

class OutlineButton extends StatelessWidget {
  const OutlineButton({
    super.key,
    this.onPressed,
    required this.label,
    required this.color,
    required this.icon,
  });

  final AppAsyncCallback? onPressed;
  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: AppAsyncTap(
        onTap: onPressed,
        builder: (busy, run) => Semantics(
          hint: busy ? appBusyText() : null,
          child: OutlinedButton.icon(
            icon: busy
                ? AppBusySpinner(size: AppIconSize.md, color: color)
                : Icon(icon, color: color, size: AppIconSize.md),
            label: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.row(context).copyWith(fontSize: 15, fontWeight: FontWeight.w600, color: color)),
            onPressed: busy && onPressed != null ? () {} : run,
            style: ButtonStyle(
              overlayColor: WidgetStateProperty.all(color.withValues(alpha: 0.12)),
              side: WidgetStateProperty.resolveWith((s) => BorderSide(
                  color: color, width: s.contains(WidgetState.focused) ? AppBorder.focus : AppBorder.hairline)),
              minimumSize: WidgetStateProperty.all(const Size(AppTouch.min, AppTouch.min)),
              padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: AppSpace.md)),
              shape: WidgetStateProperty.all(RoundedRectangleBorder(borderRadius: AppRadius.controlAll)),
            ),
          ),
        ),
      ),
    );
  }
}
