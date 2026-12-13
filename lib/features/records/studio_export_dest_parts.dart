// lib/features/records/studio_export_dest_parts.dart — the widgets of the Studio's export destinations (D-2321):
//
//   StudioDestPicker       "Where should the video go?": five single-choice tiles, the picked one opens its fields
//                          (the class · the drive · how long the link works); a disabled tile says why
//   StudioDestResult       a finished draft's line on the job card: the note, progress, Open in Drive, the made link,
//                          Try again, Another destination
//   showStudioDestSheet    the picker + "Go" for a draft that is finished already
//
// Each draws only what StudioExportDests (studio_export_dest.dart) holds, rebuilt by ListenableBuilder; the layout
// harness pumps all three (test/ui/studio_export_dest_test.dart). Strings: `sx_*` and the `vmerge_*` notes.
library;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_share_sheet.dart' show showAppShareSheet;
import 'package:flutter_education_app/features/live/meeting_recording.dart' show CloudAccount;
import 'package:flutter_education_app/features/live/meeting_recording_sheets.dart' show openExternalUrl;
import 'package:flutter_education_app/features/records/course_merge_api.dart' show vmergeText;
import 'package:flutter_education_app/features/records/merge_share_link.dart';
import 'package:flutter_education_app/features/records/studio_export_dest.dart';

IconData _icon(StudioDest d) => switch (d) {
      StudioDest.module => Icons.video_library_outlined,
      StudioDest.replace => Icons.swap_horiz_rounded,
      StudioDest.drive => Icons.cloud_upload_outlined,
      StudioDest.link => Icons.link_rounded,
      StudioDest.device => Icons.download_rounded,
    };

String _title(StudioDest d) => switch (d) {
      StudioDest.module => 'sx_module'.tr,
      StudioDest.replace => 'sx_replace'.tr,
      StudioDest.drive => 'sx_drive'.tr,
      StudioDest.link => 'sx_link'.tr,
      StudioDest.device => 'sx_device'.tr,
    };

String _hint(StudioDest d) => switch (d) {
      StudioDest.module => 'sx_module_hint'.tr,
      StudioDest.replace => 'sx_replace_hint'.tr,
      StudioDest.drive => 'vmerge_dest_drive_hint'.tr,
      StudioDest.link => 'sx_link_hint'.tr,
      StudioDest.device => 'vmerge_dest_device_hint'.tr,
    };

String _driveName(CloudAccount a) => (a.email ?? '').isEmpty ? a.provider.label : '${a.provider.label} · ${a.email}';

/// "Where should the video go?": the offered destinations as single-choice tiles.
class StudioDestPicker extends StatelessWidget {
  const StudioDestPicker(this.dests, {super.key, this.busy = false});

  final StudioExportDests dests;

  /// An export is starting: the tiles do not change.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: dests,
      builder: (context, _) {
        final c = context.colors;
        final shown = [for (final d in StudioDest.values) if (dests.offered(d)) d];
        return Column(
          key: const ValueKey('sx.picker'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('sx_where'.tr, style: AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpace.xs),
            for (var i = 0; i < shown.length; i++) ...[
              if (i > 0) const SizedBox(height: AppSpace.xs),
              _DestTile(
                dest: shown[i],
                picked: dests.picked == shown[i],
                reason: dests.disabledReason(shown[i]),
                onTap: busy ? null : () => dests.pick(shown[i]),
                child: _fields(context, shown[i]),
              ),
            ],
          ],
        );
      },
    );
  }

  /// What the picked tile opens.
  Widget? _fields(BuildContext context, StudioDest d) {
    final c = context.colors;
    switch (d) {
      case StudioDest.module:
        if (dests.sessions.length < 2) return null;
        return AppDropdown<int>(
          key: const ValueKey('sx.module.session'),
          value: dests.session,
          enabled: !busy,
          decoration: InputDecoration(labelText: 'vmerge_session_label'.tr),
          items: [
            for (final s in dests.sessions)
              DropdownMenuItem(value: s.id, child: Text(s.name.isEmpty ? '#${appNumber(s.id)}' : s.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: busy
              ? null
              : (v) {
                  if (v != null) dests.setSession(v);
                },
        );
      case StudioDest.drive:
        final u = dests.drives;
        if (u == null) return null; // still reading the drives
        if (u.isEmpty) {
          return Wrap(
            key: const ValueKey('sx.drive.none'),
            spacing: AppSpace.sm,
            runSpacing: AppSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.cloud_off_outlined, size: AppIconSize.sm, color: c.textLight),
                const SizedBox(width: AppSpace.xs),
                Flexible(child: Text('sx_drive_none'.tr, style: AppType.meta(context).copyWith(color: c.textMedium))),
              ]),
              AppPill(
                key: const ValueKey('sx.drive.connect'),
                icon: Icons.add_link_rounded,
                label: 'sx_drive_connect'.tr,
                onTap: busy ? null : () => dests.linkDrive(context),
              ),
            ],
          );
        }
        if (u.length == 1) {
          return Text(vmergeText('sx_drive_to', {'name': _driveName(u.first)}),
              key: const ValueKey('sx.drive.to'), style: AppType.meta(context).copyWith(color: c.textMedium));
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text('sx_drive_choose'.tr, style: AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpace.xs),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final a in u)
              AppChip(
                key: ValueKey('sx.drive.${a.provider.wire}'),
                label: _driveName(a),
                selected: dests.provider == a.provider,
                onTap: busy ? null : () => dests.setProvider(a.provider),
              ),
          ]),
        ]);
      case StudioDest.link:
        return MergeLinkExpiryPicker(expiresDays: dests.linkExpiry, busy: busy, onExpiry: dests.setLinkExpiry);
      case StudioDest.replace || StudioDest.device:
        return null;
    }
  }
}

/// One single-choice tile: a radio mark, the icon, the title and one line (the reason when it is disabled).
class _DestTile extends StatelessWidget {
  const _DestTile({required this.dest, required this.picked, this.reason, this.onTap, this.child});

  final StudioDest dest;
  final bool picked;

  /// Why it cannot be picked (null: it can).
  final String? reason;
  final VoidCallback? onTap;

  /// Shown under the line while picked.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final off = reason != null;
    final on = picked && !off;
    final ink = off ? c.textLight : c.textDark;
    return Semantics(
      button: !off,
      inMutuallyExclusiveGroup: true,
      checked: on,
      enabled: !off,
      child: Material(
        color: on ? c.primaryTint : c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: InkWell(
          key: ValueKey('sx.dest.${dest.name}'),
          borderRadius: BorderRadius.circular(AppRadius.card),
          onTap: off ? null : onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            padding: const EdgeInsets.all(AppSpace.sm),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: on ? c.primary : c.divider, width: on ? AppBorder.strong : AppBorder.hairline),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(_icon(dest), size: AppIconSize.lg, color: on ? c.primary : (off ? c.textLight : c.textMedium)),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(_title(dest), style: AppType.bodyStrong(context).copyWith(color: ink)),
                    const SizedBox(height: AppSpace.xxs / 2),
                    Text(reason ?? _hint(dest),
                        key: ValueKey('sx.dest.${dest.name}.line'), style: AppType.meta(context).copyWith(color: off ? c.textLight : c.textMedium)),
                  ]),
                ),
                const SizedBox(width: AppSpace.xs),
                Icon(
                  off ? Icons.block_rounded : (on ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded),
                  size: AppIconSize.lg,
                  color: on ? c.primary : c.textLight,
                ),
              ]),
              if (on && child != null) ...[const SizedBox(height: AppSpace.sm), child!],
            ]),
          ),
        ),
      ),
    );
  }
}

/// A finished draft's destination on the job card. Nothing until the destination starts.
class StudioDestResult extends StatelessWidget {
  const StudioDestResult(this.dests, this.draftId, this.title, {super.key});

  final StudioExportDests dests;
  final int draftId;
  final String title;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: dests,
      builder: (context, _) {
        final c = context.colors;
        final s = dests.stateOf(draftId);
        if (s.idle && s.note == null && s.link == null) return const SizedBox.shrink();
        final color = s.failed ? c.danger : (s.done ? c.success : c.textMedium);
        final Widget mark = s.working
            ? SizedBox(
                width: AppIconSize.md,
                height: AppIconSize.md,
                child: CircularProgressIndicator(strokeWidth: AppBorder.focus, value: s.progress, color: c.primary),
              )
            : Icon(
                s.done ? Icons.check_circle_rounded : (s.failed ? Icons.error_outline_rounded : Icons.info_outline_rounded),
                size: AppIconSize.md,
                color: color,
              );
        final link = s.link;
        return Column(
          key: ValueKey('sx.result.$draftId'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              mark,
              const SizedBox(width: AppSpace.xs),
              Expanded(
                child: Text(s.note ?? '', key: ValueKey('sx.result.$draftId.note'), style: AppType.meta(context).copyWith(color: color)),
              ),
            ]),
            if (s.working && s.progress != null) ...[
              const SizedBox(height: AppSpace.xs),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: LinearProgressIndicator(value: s.progress, minHeight: AppSpace.xxs, color: c.primary, backgroundColor: c.divider),
              ),
            ],
            if (link != null) ...[
              const SizedBox(height: AppSpace.sm),
              MergeShareLinkPanel(
                link: link,
                busy: s.working,
                onCopy: () => dests.copyLink(draftId),
                onShare: kIsWeb
                    ? null
                    : () => showAppShareSheet(context,
                        url: link.link, title: title, kind: 'vmerge_link_share_kind'.tr, icon: Icons.smart_display_rounded, hint: 'vmerge_link_honest'.tr),
                onRevoke: () => dests.revokeLink(context, draftId),
              ),
            ],
            if (!s.working) ...[
              const SizedBox(height: AppSpace.xs),
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                if (s.done && (s.driveUrl ?? '').isNotEmpty)
                  AppPill(
                    key: ValueKey('sx.result.$draftId.drive'),
                    icon: Icons.open_in_new,
                    label: 'vmerge_open_in_drive'.tr,
                    onTap: () => openExternalUrl(s.driveUrl!),
                  ),
                if (s.failed && s.dest != null)
                  AppPill(
                    key: ValueKey('sx.result.$draftId.retry'),
                    icon: Icons.refresh_rounded,
                    label: 'vmerge_try_again'.tr,
                    onTap: () => dests.run(draftId, s.dest!, title: title),
                  ),
                AppPill(
                  key: ValueKey('sx.result.$draftId.other'),
                  icon: Icons.alt_route_rounded,
                  label: 'sx_other'.tr,
                  onTap: () => showStudioDestSheet(context, dests, draftId: draftId, title: title),
                ),
              ]),
            ],
          ],
        );
      },
    );
  }
}

/// The picker and "Go" for the finished draft [draftId] (the job card's "Another destination").
Future<void> showStudioDestSheet(BuildContext context, StudioExportDests dests, {required int draftId, required String title}) {
  dests.load();
  return showAppSheet<void>(context, (_) => _DestSheet(dests: dests, draftId: draftId, title: title));
}

class _DestSheet extends StatelessWidget {
  const _DestSheet({required this.dests, required this.draftId, required this.title});

  final StudioExportDests dests;
  final int draftId;
  final String title;

  Future<void> _go(BuildContext context) async {
    if (!await dests.confirm(context, draftId: draftId) || !context.mounted) return;
    final d = dests.picked;
    Navigator.of(context).pop();
    await dests.run(draftId, d, title: title);
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetContent(
      title: 'sx_where'.tr,
      icon: Icons.alt_route_rounded,
      children: [
        StudioDestPicker(dests),
        const SizedBox(height: AppSpace.md),
        ListenableBuilder(
          listenable: dests,
          builder: (context, _) {
            final why = dests.problem;
            final c = context.colors;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              if (why != null) ...[
                Text(why, key: const ValueKey('sx.sheet.problem'), style: AppType.meta(context).copyWith(color: c.textMedium)),
                const SizedBox(height: AppSpace.xs),
              ],
              AppButton.primary(
                key: const ValueKey('sx.sheet.go'),
                label: 'sx_run'.tr,
                icon: Icons.check_rounded,
                expand: true,
                busy: dests.stateOf(draftId).working,
                onPressed: why != null || dests.stateOf(draftId).working ? null : () => _go(context),
              ),
            ]);
          },
        ),
      ],
    );
  }
}
