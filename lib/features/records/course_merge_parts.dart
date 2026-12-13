// lib/features/records/course_merge_parts.dart — the plain-values widgets of "Merge videos" (the layout harness pumps
// each: test/ui/course_merge_test.dart). They read no provider and call no API; the pages are course_merge_page.dart.
//
//   MergePickLayout     the "select videos" list: the course's videos under their classes, each with its place in the
//                       merge (1, 2, 3 …), and the pinned bar: how many, how long, "Merge in the Studio"
//   MergeVideoTile      one video: the order mark, the name, its number in its class ("Video 2"), length and size
//   MergePreparingView  the merge is being made (stage + percent, Stop) or failed (why, Try again)
//   MergeSaveLayout     where the exported video goes: in the course (a name, a class) · this device · my Drive · a
//                       quick share link (merge_share_link.dart: how long, then the link with Copy · Share · Revoke),
//                       each with its own state, or the quiet "Link your Drive" line when it is not linked
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/live/meeting_recording.dart' show recordingSizeLabel;
import 'package:flutter_education_app/features/records/course_merge_api.dart';
import 'package:flutter_education_app/features/records/merge_share_link.dart';
import 'package:flutter_education_app/features/records/records_api.dart' show RecordItem, mmss, recordStatusLabel;
import 'package:flutter_education_app/features/sessions/material/material_guest_links_api.dart' show MaterialGuestLink;

// ─────────────────────────────────────────────────────────────────────────────
// The pick
// ─────────────────────────────────────────────────────────────────────────────

class MergeVideoTile extends StatelessWidget {
  const MergeVideoTile({super.key, required this.video, this.order = 0, this.number = 0, this.enabled = true, this.onTap});

  final MergeVideo video;

  /// Its place in the merge, 0 when not picked.
  final int order;

  /// Its number among its class's videos (1, 2, 3 … in the class's order, [mergeVideoNumbers]); 0: not shown.
  final int number;

  /// False: the most videos a merge takes are picked already.
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final picked = order > 0;
    final dim = !picked && !enabled;
    final mark = AppIconSize.lg + AppSpace.xxs;
    final facts = [
      if (number > 0) vmergeText('vmerge_video_n', {'n': appNumber(number)}),
      if (video.duration > 0) mmss(video.duration),
      if (video.size > 0) recordingSizeLabel(video.size),
      if (video.audio) 'vmerge_audio_only'.tr,
    ].join(' · ');
    return Semantics(
      button: true,
      selected: picked,
      enabled: !dim,
      label: picked ? vmergeText('vmerge_a11y_picked', {'n': appNumber(order), 'title': video.title}) : video.title,
      excludeSemantics: true,
      child: Material(
        color: picked ? c.primaryTint : c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: InkWell(
          key: ValueKey('vmerge.video.${video.id}'),
          borderRadius: BorderRadius.circular(AppRadius.card),
          onTap: dim ? null : onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: picked ? c.primary : c.divider, width: picked ? AppBorder.strong : AppBorder.hairline),
            ),
            child: Opacity(
              opacity: dim ? 0.5 : 1,
              child: Row(children: [
                Container(
                  width: mark,
                  height: mark,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: picked ? c.primaryFill : null,
                    border: picked ? null : Border.all(color: c.textLight, width: AppBorder.strong),
                  ),
                  child: picked
                      ? FittedBox(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpace.xxs),
                            child: Text(appNumber(order), style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(video.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
                    if (facts.isNotEmpty) Text(facts, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
                  ]),
                ),
                const SizedBox(width: AppSpace.xs),
                Icon(video.audio ? Icons.graphic_eq_rounded : Icons.movie_outlined, size: AppIconSize.md, color: picked ? c.primary : c.textLight),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class MergePickLayout extends StatelessWidget {
  const MergePickLayout({
    super.key,
    required this.videos,
    required this.pick,
    this.min = 2,
    this.max = 20,
    this.busy = false,
    this.onToggle,
    this.onMerge,
  });

  final List<MergeVideo> videos;
  final MergePick pick;
  final int min;
  final int max;

  /// The merge is being started.
  final bool busy;
  final ValueChanged<MergeVideo>? onToggle;
  final VoidCallback? onMerge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (videos.length < min) {
      return AppEmpty(icon: Icons.video_library_outlined, title: 'vmerge_empty_title'.tr, message: 'vmerge_empty_text'.tr);
    }
    final rows = <Widget>[
      Text('vmerge_pick_hint'.tr, style: AppType.body(context).copyWith(color: c.textMedium)),
      const SizedBox(height: AppSpace.sm),
    ];
    final numbers = mergeVideoNumbers(videos);
    int? session;
    for (final v in videos) {
      if (v.sessionId != session) {
        session = v.sessionId;
        if (rows.length > 2) rows.add(const SizedBox(height: AppSpace.sm));
        if (v.sessionName.isNotEmpty) {
          rows.add(Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xs),
            child: Text(v.sessionName, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w700)),
          ));
        }
      }
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.xs),
        child: MergeVideoTile(
          video: v,
          order: pick.orderOf(v.id),
          number: numbers[v.id] ?? 0,
          enabled: !busy && pick.canAdd(max),
          onTap: busy ? null : () => onToggle?.call(v),
        ),
      ));
    }
    final ready = pick.ready(min);
    final total = pick.totalSeconds(videos);
    final summary = pick.count == 0
        ? 'vmerge_pick_none'.tr
        : !ready
            ? 'vmerge_pick_one_more'.tr
            : vmergeText('vmerge_pick_summary', {'n': appNumber(pick.count), 'time': mmss(total)});
    return Column(children: [
      Expanded(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: AppWidth.reading.max),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.md),
              children: rows,
            ),
          ),
        ),
      ),
      DecoratedBox(
        decoration: BoxDecoration(color: c.cardBg, border: Border(top: BorderSide(color: c.divider, width: AppBorder.hairline))),
        child: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: AppWidth.reading.max),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.sm),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(
                    summary,
                    key: const ValueKey('vmerge.pick.summary'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.meta(context).copyWith(color: ready ? c.textDark : c.textMedium),
                  ),
                  if (!pick.canAdd(max))
                    Text(vmergeText('vmerge_pick_max', {'n': appNumber(max)}), style: AppType.meta(context).copyWith(color: c.warning)),
                  const SizedBox(height: AppSpace.xs),
                  AppButton.primary(
                    key: const ValueKey('vmerge.pick.go'),
                    label: 'vmerge_open_studio'.tr,
                    icon: Icons.movie_edit,
                    busy: busy,
                    expand: true,
                    onPressed: ready && !busy ? onMerge : null,
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Preparing
// ─────────────────────────────────────────────────────────────────────────────

class MergePreparingView extends StatelessWidget {
  const MergePreparingView({super.key, this.item, this.error, this.count = 0, this.onRetry, this.onStop, this.onBack});

  /// The merge job (null: it is being started).
  final RecordItem? item;

  /// Why it could not be made (the start failed, or the job did).
  final String? error;

  /// How many videos are merged.
  final int count;
  final VoidCallback? onRetry;
  final VoidCallback? onStop;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = item;
    final failed = error != null;
    final p = r?.progress;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.md),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: AppWidth.form.max),
          child: AppCard(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Icon(failed ? Icons.error_outline_rounded : Icons.movie_edit, size: AppIconSize.lg, color: failed ? c.danger : c.primary),
              const SizedBox(height: AppSpace.sm),
              Text(
                failed ? 'vmerge_prep_failed'.tr : 'vmerge_prep_title'.tr,
                textAlign: TextAlign.center,
                style: AppType.section(context).copyWith(color: c.textDark),
              ),
              const SizedBox(height: AppSpace.xs),
              Text(
                failed
                    ? error!
                    : count > 0
                        ? vmergeText('vmerge_prep_text', {'n': appNumber(count)})
                        : 'vmerge_prep_text_plain'.tr,
                key: const ValueKey('vmerge.prep.text'),
                textAlign: TextAlign.center,
                style: AppType.body(context).copyWith(color: failed ? c.danger : c.textMedium),
              ),
              if (!failed) ...[
                const SizedBox(height: AppSpace.md),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: LinearProgressIndicator(
                    value: p == null || r == null ? null : (p / 100).clamp(0.0, 1.0),
                    minHeight: AppSpace.xs,
                    color: c.primary,
                    backgroundColor: c.primaryFill.withValues(alpha: 0.12),
                  ),
                ),
                const SizedBox(height: AppSpace.xs),
                Text(
                  r == null ? 'vmerge_prep_starting'.tr : '${recordStatusLabel(r)}${p == null ? '' : ' · ${appNumber(p)}%'}',
                  key: const ValueKey('vmerge.prep.status'),
                  textAlign: TextAlign.center,
                  style: AppType.meta(context).copyWith(color: c.textMedium),
                ),
                const SizedBox(height: AppSpace.sm),
                Text('vmerge_prep_safe'.tr, textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: c.textLight)),
              ],
              const SizedBox(height: AppSpace.md),
              if (failed) ...[
                if (onRetry != null)
                  AppButton.primary(key: const ValueKey('vmerge.prep.retry'), label: 'vmerge_try_again'.tr, icon: Icons.refresh_rounded, expand: true, onPressed: onRetry),
                if (onRetry != null && onBack != null) const SizedBox(height: AppSpace.xs),
                if (onBack != null) AppButton.secondary(label: 'vmerge_back_to_course'.tr, expand: true, onPressed: onBack),
              ] else if (onStop != null && r != null)
                AppButton.secondary(key: const ValueKey('vmerge.prep.stop'), label: 'vmerge_stop'.tr, icon: Icons.stop_rounded, expand: true, onPressed: onStop),
            ]),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Where it is saved
// ─────────────────────────────────────────────────────────────────────────────

enum MergeDest { course, device, drive, link }

enum MergeDestPhase { idle, working, done, failed }

/// One destination's state: [note] is the failure's reason or the done line; [progress] 0–1 while a file moves.
class MergeDestState {
  const MergeDestState({this.phase = MergeDestPhase.idle, this.note, this.progress});
  final MergeDestPhase phase;
  final String? note;
  final double? progress;

  bool get idle => phase == MergeDestPhase.idle;
  bool get working => phase == MergeDestPhase.working;
  bool get done => phase == MergeDestPhase.done;
  bool get failed => phase == MergeDestPhase.failed;
}

class _DestTile extends StatelessWidget {
  const _DestTile({
    required this.dest,
    required this.icon,
    required this.title,
    required this.hint,
    required this.selected,
    required this.state,
    this.onTap,
    this.child,
    this.action,
    this.below,
  });

  final MergeDest dest;
  final IconData icon;
  final String title;
  final String hint;
  final bool selected;
  final MergeDestState state;
  final VoidCallback? onTap;

  /// Shown inside the tile while it is selected and not saved yet (the course's name and class).
  final Widget? child;

  /// A small action under a finished line (Open in Drive).
  final Widget? action;

  /// Full width under the tile's line whatever its state (the made share link).
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = state;
    final on = selected || s.done || s.working;
    final edge = s.failed ? c.danger : (s.done ? c.success : (on ? c.primary : c.divider));
    final line = s.done || s.failed || s.working ? (s.note ?? hint) : hint;
    final lineColor = s.failed ? c.danger : (s.done ? c.success : c.textMedium);
    final Widget mark = s.working
        ? SizedBox(
            width: AppIconSize.md,
            height: AppIconSize.md,
            child: CircularProgressIndicator(strokeWidth: AppBorder.focus, value: s.progress, color: c.primary),
          )
        : Icon(
            s.done
                ? Icons.check_circle_rounded
                : s.failed
                    ? Icons.error_outline_rounded
                    : (selected ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded),
            size: AppIconSize.lg,
            color: s.done ? c.success : (s.failed ? c.danger : (selected ? c.primary : c.textLight)),
          );
    return Semantics(
      button: onTap != null,
      checked: selected || s.done,
      child: Material(
        color: on && !s.failed ? c.primaryTint : c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: InkWell(
          key: ValueKey('vmerge.dest.${dest.name}'),
          borderRadius: BorderRadius.circular(AppRadius.card),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            padding: const EdgeInsets.all(AppSpace.sm),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: edge, width: on || s.failed ? AppBorder.strong : AppBorder.hairline),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(icon, size: AppIconSize.lg, color: on ? c.primary : c.textMedium),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(title, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
                    const SizedBox(height: AppSpace.xxs / 2),
                    Text(line, key: ValueKey('vmerge.dest.${dest.name}.line'), style: AppType.meta(context).copyWith(color: lineColor)),
                  ]),
                ),
                const SizedBox(width: AppSpace.xs),
                mark,
              ]),
              if (action != null) ...[
                const SizedBox(height: AppSpace.xs),
                Align(alignment: AlignmentDirectional.centerStart, child: action),
              ],
              if (child != null && selected && !s.done && !s.working) ...[const SizedBox(height: AppSpace.sm), child!],
              if (below != null) ...[const SizedBox(height: AppSpace.sm), below!],
            ]),
          ),
        ),
      ),
    );
  }
}

class MergeSaveLayout extends StatelessWidget {
  const MergeSaveLayout({
    super.key,
    required this.name,
    required this.sessions,
    required this.sessionId,
    required this.selected,
    required this.states,
    this.showDevice = true,
    this.driveLinked = false,
    this.driveCanLink = false,
    this.driveEmail,
    this.busy = false,
    this.onToggle,
    this.onSession,
    this.onNameChanged,
    this.onLinkDrive,
    this.onOpenDrive,
    this.onSave,
    this.onDone,
    this.showLink = false,
    this.linkExpiry = kMergeLinkDefaultDays,
    this.link,
    this.onLinkExpiry,
    this.onCopyLink,
    this.onShareLink,
    this.onRevokeLink,
  });

  /// The new material's name.
  final TextEditingController name;
  final List<MergeSession> sessions;
  final int? sessionId;
  final Set<MergeDest> selected;
  final Map<MergeDest, MergeDestState> states;

  /// This platform can save a file (false hides "This device").
  final bool showDevice;

  /// The person's Drive is linked: the Drive destination shows.
  final bool driveLinked;

  /// Not linked, but the server can link one: the quiet "Link your Drive" line shows instead.
  final bool driveCanLink;
  final String? driveEmail;
  final bool busy;
  final ValueChanged<MergeDest>? onToggle;
  final ValueChanged<int?>? onSession;
  final ValueChanged<String>? onNameChanged;
  final VoidCallback? onLinkDrive;
  final VoidCallback? onOpenDrive;
  final VoidCallback? onSave;
  final VoidCallback? onDone;

  /// The quick share link is offered ([mergeShareLinkOn] and the server has it on).
  final bool showLink;

  /// How long a new link works (null: never).
  final int? linkExpiry;

  /// The draft's live link, once made (or found when the sheet opened again).
  final MaterialGuestLink? link;
  final ValueChanged<int?>? onLinkExpiry;
  final VoidCallback? onCopyLink;

  /// Null: no share sheet on this platform (the web copies).
  final VoidCallback? onShareLink;
  final VoidCallback? onRevokeLink;

  MergeDestState _s(MergeDest d) => states[d] ?? const MergeDestState();

  /// What a tap on Save would run: the selected destinations that are not saved yet.
  Iterable<MergeDest> get _pending => selected.where((d) => !_s(d).done);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final course = _s(MergeDest.course), device = _s(MergeDest.device), drive = _s(MergeDest.drive), share = _s(MergeDest.link);
    final nameMissing = selected.contains(MergeDest.course) && !course.done && (name.text.trim().isEmpty || sessionId == null);
    final anyDone = MergeDest.values.any((d) => _s(d).done);
    final anyFailed = _pending.any((d) => _s(d).failed);
    final pending = _pending.isNotEmpty;
    VoidCallback? tap(MergeDest d) => busy || _s(d).done || _s(d).working ? null : () => onToggle?.call(d);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text('vmerge_save_hint'.tr, style: AppType.body(context).copyWith(color: c.textMedium)),
      const SizedBox(height: AppSpace.sm),
      _DestTile(
        dest: MergeDest.course,
        icon: Icons.school_outlined,
        title: 'vmerge_dest_course'.tr,
        hint: 'vmerge_dest_course_hint'.tr,
        selected: selected.contains(MergeDest.course),
        state: course,
        onTap: tap(MergeDest.course),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          AppField(
            key: const ValueKey('vmerge.save.name'),
            controller: name,
            label: 'vmerge_name_label'.tr,
            required: true,
            maxLength: 200,
            enabled: !busy,
            onChanged: onNameChanged,
          ),
          const SizedBox(height: AppSpace.xs),
          AppDropdown<int>(
            key: const ValueKey('vmerge.save.session'),
            value: sessionId,
            enabled: !busy,
            decoration: InputDecoration(labelText: 'vmerge_session_label'.tr),
            items: [
              for (final s in sessions)
                DropdownMenuItem(value: s.id, child: Text(s.name.isEmpty ? '#${appNumber(s.id)}' : s.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: busy ? null : onSession,
          ),
        ]),
      ),
      if (showDevice) ...[
        const SizedBox(height: AppSpace.xs),
        _DestTile(
          dest: MergeDest.device,
          icon: Icons.download_rounded,
          title: 'vmerge_dest_device'.tr,
          hint: 'vmerge_dest_device_hint'.tr,
          selected: selected.contains(MergeDest.device),
          state: device,
          onTap: tap(MergeDest.device),
        ),
      ],
      if (driveLinked) ...[
        const SizedBox(height: AppSpace.xs),
        _DestTile(
          dest: MergeDest.drive,
          icon: Icons.cloud_upload_outlined,
          title: 'vmerge_dest_drive'.tr,
          hint: (driveEmail ?? '').isEmpty ? 'vmerge_dest_drive_hint'.tr : vmergeText('vmerge_dest_drive_hint_email', {'email': driveEmail!}),
          selected: selected.contains(MergeDest.drive),
          state: drive,
          onTap: tap(MergeDest.drive),
          action: drive.done && onOpenDrive != null
              ? AppPill(key: const ValueKey('vmerge.drive.open'), icon: Icons.open_in_new, label: 'vmerge_open_in_drive'.tr, onTap: onOpenDrive)
              : null,
        ),
      ],
      if (showLink || link != null) ...[
        const SizedBox(height: AppSpace.xs),
        _DestTile(
          dest: MergeDest.link,
          icon: Icons.link_rounded,
          title: 'vmerge_dest_link'.tr,
          hint: 'vmerge_dest_link_hint'.tr,
          selected: selected.contains(MergeDest.link),
          state: share,
          onTap: link != null ? null : tap(MergeDest.link),
          below: link == null
              ? null
              : MergeShareLinkPanel(link: link!, busy: busy, onCopy: onCopyLink, onShare: onShareLink, onRevoke: onRevokeLink),
          child: MergeLinkExpiryPicker(expiresDays: linkExpiry, busy: busy, onExpiry: onLinkExpiry),
        ),
      ],
      if (!driveLinked && driveCanLink) ...[
        const SizedBox(height: AppSpace.sm),
        // quiet: one line and a small link, under the destinations (the pill wraps under the words on a phone)
        Wrap(
          key: const ValueKey('vmerge.drive.hint'),
          spacing: AppSpace.sm,
          runSpacing: AppSpace.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.cloud_off_outlined, size: AppIconSize.sm, color: c.textLight),
              const SizedBox(width: AppSpace.xs),
              Flexible(child: Text('vmerge_drive_link_hint'.tr, style: AppType.meta(context).copyWith(color: c.textMedium))),
            ]),
            AppPill(key: const ValueKey('vmerge.drive.link'), icon: Icons.link_rounded, label: 'vmerge_drive_link'.tr, onTap: busy ? null : onLinkDrive),
          ],
        ),
      ],
      if (anyFailed) ...[
        const SizedBox(height: AppSpace.sm),
        Text('vmerge_save_kept'.tr, key: const ValueKey('vmerge.save.kept'), style: AppType.meta(context).copyWith(color: c.textMedium)),
      ],
      const SizedBox(height: AppSpace.md),
      if (pending || !anyDone)
        AppButton.primary(
          key: const ValueKey('vmerge.save.go'),
          label: anyFailed ? 'vmerge_try_again'.tr : 'vmerge_save'.tr,
          icon: anyFailed ? Icons.refresh_rounded : Icons.save_alt_rounded,
          busy: busy,
          expand: true,
          onPressed: busy || !pending || nameMissing ? null : onSave,
        )
      else
        AppButton.primary(key: const ValueKey('vmerge.save.done'), label: 'vmerge_done'.tr, icon: Icons.check_rounded, expand: true, onPressed: onDone),
      if (pending && anyDone && !busy) ...[
        const SizedBox(height: AppSpace.xs),
        AppButton.secondary(label: 'vmerge_done'.tr, expand: true, onPressed: onDone),
      ],
    ]);
  }
}

/// Each video's number among its class's videos (1, 2, 3 … in the order the server lists a class's videos: the
/// class's material order, finished videos only) — the same numbers the class's own card shows.
Map<int, int> mergeVideoNumbers(Iterable<MergeVideo> videos) {
  final out = <int, int>{};
  final per = <int, int>{};
  for (final v in videos) {
    out[v.id] = per[v.sessionId] = (per[v.sessionId] ?? 0) + 1;
  }
  return out;
}
