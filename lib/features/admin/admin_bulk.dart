// lib/features/admin/admin_bulk.dart — bulk actions of the admin tables (D-290, phase 8).
//
//   runAdminBulk(ids, (id) => api.put(…), refresh: p.reloadPage)
//
// Runs the single-row call the row menu already uses for every selected id, a few at a time, with no toast per row;
// then ONE refresh of the table and ONE notice: "12 updated" or "10 updated · 2 failed".
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show mdText;

/// Requests in flight at once.
const adminBulkParallel = 4;

/// Runs [one] for each of [ids]; returns how many failed.
Future<int> runAdminBulk(List<int> ids, Future<void> Function(int id) one, {required Future<void> Function() refresh}) async {
  var failed = 0;
  for (var i = 0; i < ids.length; i += adminBulkParallel) {
    final chunk = ids.skip(i).take(adminBulkParallel);
    await Future.wait(chunk.map((id) async {
      try {
        await one(id);
      } catch (_) {
        failed++;
      }
    }));
  }
  try {
    await refresh();
  } catch (_) {}
  final done = ids.length - failed;
  showAppNotice(
    failed == 0
        ? mdText('md_p8_bulk_done', {'n': '$done'})
        : mdText('md_p8_bulk_partial', {'n': '$done', 'failed': '$failed'}),
    error: failed > 0 && done == 0,
  );
  return failed;
}

/// Asks before a bulk change of [n] rows ([danger]: the red confirm).
Future<bool> confirmAdminBulk(BuildContext context, String actionLabel, int n, {bool danger = false}) => appConfirm(
      context,
      message: mdText('md_p8_bulk_confirm', {'action': actionLabel, 'n': '$n'}),
      danger: danger,
      confirmLabel: actionLabel,
    );

/// The bulk bar's button. On the gradient kit the bar is the brand ink, so the button is `.ad-bulk .k-btn.sm`: a
/// 34 px glass pill with a white edge and white ink; [warn] is the white pill with the error ink (Export selected).
/// Elsewhere it is the tonal button.
Widget adminBulkButton(String label, IconData icon, VoidCallback onPressed, {bool warn = false}) =>
    _AdminBulkButton(label: label, icon: icon, onPressed: onPressed, warn: warn);

class _AdminBulkButton extends StatelessWidget {
  const _AdminBulkButton({required this.label, required this.icon, required this.onPressed, required this.warn});

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool warn;

  /// `.ad-bulk .k-btn.sm`: 34 px high, 14 at each end.
  static const double _height = 34, _padX = 14;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!c.kit.gradient) return AppButton.tonal(label: label, icon: icon, size: AppButtonSize.sm, onPressed: onPressed);
    final ink = warn ? c.kit.error.ink : c.onHero;
    // a 48 px tap target around the 34 px pill (a tap beside the pill still counts)
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onPressed,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: SizedBox(
          height: AppTouch.min,
          child: Center(
            widthFactor: 1,
            child: Material(
              color: warn ? c.cardBg : c.heroGlass,
              shape: StadiumBorder(
                side: warn ? BorderSide.none : BorderSide(color: c.heroGlassBorder, width: AppBorder.hairline),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPressed,
                child: ConstrainedBox(
                  // the pill draws 34 px; the touch target keeps the kit's minimum width
                  constraints: const BoxConstraints(minHeight: _height, minWidth: AppTouch.min),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: _padX),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(icon, size: AppIconSize.sm, color: ink),
                      const SizedBox(width: AppSpace.xs),
                      Flexible(
                        child: Text(label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w700)),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

