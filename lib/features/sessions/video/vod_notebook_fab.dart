// lib/features/sessions/video/vod_notebook_fab.dart
//
// The notebook's floating button over the FULL-SCREEN lesson video (D-1961): a round glass button at the bottom end;
// a tap opens a small menu of two actions over the picture — "Capture this frame to my notebook" and "Quick notes
// over the video" (notebook_quick.dart). Plain values: the player wires the actions, tests pump it directly.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/sessions/video/vod_player_parts.dart' show VodInk, vodGlass, vodText;

class VodNotebookFab extends StatelessWidget {
  const VodNotebookFab({
    super.key,
    required this.open,
    required this.onToggle,
    this.onCapture,
    this.onNotes,
    this.capturing = false,
  });

  /// The two actions are shown.
  final bool open;
  final VoidCallback onToggle;

  /// Null: that action is not offered (e.g. no video stream to grab from).
  final VoidCallback? onCapture;
  final VoidCallback? onNotes;

  /// A capture is on its way to the server.
  final bool capturing;

  @override
  Widget build(BuildContext context) {
    final motion = AppMotion.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        AnimatedSize(
          duration: motion.fast,
          curve: AppMotion.curve,
          alignment: AlignmentDirectional.bottomEnd,
          child: !open
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.sm),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (onCapture != null)
                        _FabAction(
                          key: const ValueKey('vod.nb.capture'),
                          icon: Icons.add_a_photo_outlined,
                          label: 'nb_fab_capture'.tr,
                          busy: capturing,
                          onTap: capturing ? null : onCapture,
                        ),
                      if (onCapture != null && onNotes != null) const SizedBox(height: AppSpace.xs),
                      if (onNotes != null)
                        _FabAction(
                          key: const ValueKey('vod.nb.notes'),
                          icon: Icons.edit_note_rounded,
                          label: 'nb_fab_notes'.tr,
                          onTap: onNotes,
                        ),
                    ],
                  ),
                ),
        ),
        Semantics(
          button: true,
          expanded: open,
          label: 'nb_fab_tip'.tr,
          child: Tooltip(
            message: 'nb_fab_tip'.tr,
            child: Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const ValueKey('vod.nb.fab'),
                onTap: onToggle,
                child: Ink(
                  width: AppTouch.primary,
                  height: AppTouch.primary,
                  decoration: vodGlass(radius: AppTouch.primary / 2, alpha: open ? 0.86 : 0.62, lifted: true),
                  child: Icon(
                    open ? Icons.close_rounded : Icons.edit_note_rounded,
                    color: VodInk.textHigh,
                    size: AppIconSize.lg,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FabAction extends StatelessWidget {
  const _FabAction({super.key, required this.icon, required this.label, this.onTap, this.busy = false});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          decoration: vodGlass(radius: AppRadius.pill, alpha: 0.82, lifted: true),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.md, AppSpace.xs, AppSpace.lg, AppSpace.xs),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (busy)
                    const SizedBox.square(
                      dimension: AppIconSize.md,
                      child: CircularProgressIndicator(strokeWidth: AppBorder.strong, color: VodInk.textHigh),
                    )
                  else
                    Icon(icon, color: VodInk.textHigh, size: AppIconSize.md),
                  const SizedBox(width: AppSpace.sm),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: vodText(AppType.label(context)).copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
