// lib/features/upload/upload_progress_footer.dart
//
// Slim, app-wide footer for background uploads. Listens to
// [UploadQueueManager.instance] directly — no Provider wiring needed.
//
//  * Minimized by default: a single slim bar with overall progress.
//    Tap it to expand the full list (state lives in the manager, so it
//    survives page changes).
//  * Failed uploads stay in the list with a retry icon (when the file is
//    still available) and a dismiss icon.
//  * [visible] lets a caller opt out entirely.
//  * Drawn ONCE for the whole app (D-949): [UploadQueueHost] in the MaterialApp.builder stack, under the Navigator,
//    so it stays put across pushes and pops. BasePage used to draw one per page, and nested pages / shells stacked
//    several copies.
//
// The look (Tea1Course.dc.html?screen=uploads): a card that floats over the page, the list above its bar, the overall
// progress as a ring. The drawing is [UploadProgressFooterView] (plain values), so it can be laid out and rendered without the manager.

import 'package:flutter/material.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/kit_palette.dart' show KitTone;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/courses/course_profile/t1_class_parts.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_education_app/features/upload/upload_queue_manager.dart';
import 'package:flutter_education_app/features/upload/upload_task.dart';

class UploadProgressFooter extends StatelessWidget {
  const UploadProgressFooter({super.key, this.visible = true});

  /// Set to false on pages that must not show the upload queue.
  final bool visible;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();

    return AnimatedBuilder(
      animation: UploadQueueManager.instance,
      builder: (context, _) {
        final m = UploadQueueManager.instance;
        final tasks = m.tasks;
        if (tasks.isEmpty) return const SizedBox.shrink();
        return ParentComponent(
          featureKey: 'upload_queue',
          child: UploadProgressFooterView(
            tasks: tasks,
            expanded: m.expanded,
            overallProgress: m.overallProgress,
            activeCount: m.activeCount,
            onToggle: m.toggleExpanded,
            onCancel: m.cancel,
            onRetry: m.retry,
            onDismiss: m.dismiss,
          ),
        );
      },
    );
  }
}

/// The ONE upload footer of the app (D-949), around the Navigator in the MaterialApp.builder stack: the pages get
/// the room above it (their bottom inset moves to the footer), so it never covers a page's own bottom bar or button
/// and every pushed page keeps it. It steps aside while the keyboard is up (the pages need that room). The footer
/// gets an [Overlay] of its own: its buttons' tooltips need one, and the Navigator's is below it.
class UploadQueueHost extends StatelessWidget {
  const UploadQueueHost({super.key, required this.child, this.manager});

  final Widget child;

  /// Defaults to [UploadQueueManager.instance] (tests pass their own).
  final UploadQueueManager? manager;

  @override
  Widget build(BuildContext context) {
    final m = manager ?? UploadQueueManager.instance;
    return Overlay.wrap(
      child: AnimatedBuilder(
        animation: m,
        builder: (context, navigator) {
          final mq = MediaQuery.of(context);
          final show = m.tasks.isNotEmpty && mq.viewInsets.bottom == 0 && !AppConfig.disableList.contains('upload_queue');
          // the Navigator keeps slot 0 in the same widgets whether the footer shows or not: it is never rebuilt
          return Column(children: [
            Expanded(child: MediaQuery(data: show ? mq.removePadding(removeBottom: true) : mq, child: navigator!)),
            if (show)
              UploadProgressFooterView(
                tasks: m.tasks,
                expanded: m.expanded,
                overallProgress: m.overallProgress,
                activeCount: m.activeCount,
                onToggle: m.toggleExpanded,
                onCancel: m.cancel,
                onRetry: m.retry,
                onDismiss: m.dismiss,
              ),
          ]);
        },
        child: child,
      ),
    );
  }
}

/// The footer's drawing from plain values ([UploadProgressFooter] feeds it from the manager).
class UploadProgressFooterView extends StatelessWidget {
  const UploadProgressFooterView({
    super.key,
    required this.tasks,
    required this.expanded,
    required this.overallProgress,
    required this.activeCount,
    required this.onToggle,
    required this.onCancel,
    required this.onRetry,
    required this.onDismiss,
  });

  final List<UploadTask> tasks;
  final bool expanded;

  /// 0…1 while something uploads, null when nothing does.
  final double? overallProgress;
  final int activeCount;
  final VoidCallback onToggle;
  final void Function(UploadTask) onCancel;
  final void Function(UploadTask) onRetry;
  final void Function(UploadTask) onDismiss;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: T2Scope(child: Builder(builder: _card)), // only teaching material goes through the queue
      );

  Widget _card(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    return Align(
      heightFactor: 1,
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: AppWidth.content.max),
        child: Container(
          margin: const EdgeInsets.fromLTRB(AppSpace.sm, 0, AppSpace.sm, AppSpace.sm),
          decoration: BoxDecoration(
            color: c.cardBg,
            borderRadius: AppRadius.cardAll,
            // it floats over the page: the one place here that earns a shadow
            boxShadow: AppElevation.of(context, 2),
            border: Border.all(color: Color.lerp(set.tint, set.mark, .12)!, width: AppBorder.strong),
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            type: MaterialType.transparency,
            child: AnimatedSize(
              duration: AppMotion.of(context).base,
              curve: AppMotion.curve,
              alignment: Alignment.bottomCenter,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (expanded) ...[
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.3),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.xs, AppSpace.sm, AppSpace.xxs),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        for (final task in tasks) _UploadRow(key: ObjectKey(task), task: task, onCancel: onCancel, onRetry: onRetry, onDismiss: onDismiss),
                      ]),
                    ),
                  ),
                  Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.kit.line),
                ],
                _Bar(tasks: tasks, expanded: expanded, progress: overallProgress, active: activeCount, onToggle: onToggle),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The always-visible bar: the ring, what is going on, what failed, and the arrow that opens the list.
class _Bar extends StatelessWidget {
  const _Bar({required this.tasks, required this.expanded, required this.progress, required this.active, required this.onToggle});

  final List<UploadTask> tasks;
  final bool expanded;
  final double? progress;
  final int active;
  final VoidCallback onToggle;

  static String _files(int n) => countText(n, ar1: 'ملف واحد', ar2: 'ملفين', arFew: '{n} ملفات', arMany: '{n} ملفًا', en1: '1 file', en: '{n} files');

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final set = AppAreaScope.of(context);
    final p = progress;
    int of(UploadStatus s) => tasks.where((x) => x.status == s).length;
    final failed = of(UploadStatus.failed);
    final total = tasks.length - of(UploadStatus.cancelled);
    final KitTone tone;
    final IconData icon;
    final String title;
    String? note;
    if (p != null) {
      tone = set.tone;
      icon = Icons.upload_rounded;
      final at = of(UploadStatus.success) + active;
      title = at < total ? t('يُرفع ${appNumber(at)} من ${_files(total)}', 'Uploading $at of ${_files(total)}') : t('جارٍ رفع ${_files(active)}', 'Uploading ${_files(active)}');
      note = t('${appPercent((p * 100).round())}، يستمر الرفع وأنت تتنقل بين الصفحات', '${(p * 100).round()}%, it goes on while you move between pages');
    } else if (failed > 0) {
      tone = kit.error;
      icon = Icons.error_outline_rounded;
      title = t('تعذّر رفع ${_files(failed)}', '${_files(failed)} could not be uploaded');
      note = t('افتح القائمة لإعادة المحاولة', 'Open the list to try again');
    } else {
      tone = kit.ok;
      icon = Icons.check_rounded;
      title = 'upload_done'.tr;
    }
    return Semantics(
      button: true,
      expanded: expanded,
      child: InkWell(
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
          child: Row(children: [
            SizedBox.square(
              dimension: AppTouch.min - AppSpace.xs,
              child: Stack(alignment: Alignment.center, children: [
                Positioned.fill(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: p?.clamp(0.0, 1.0).toDouble() ?? 1),
                    duration: AppMotion.of(context).base,
                    curve: AppMotion.curve,
                    builder: (context, v, _) => CircularProgressIndicator(value: v, strokeWidth: AppSpace.xxs, color: tone.color, backgroundColor: tone.tint),
                  ),
                ),
                Icon(icon, size: AppIconSize.sm, color: tone.ink),
              ]),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                if (note != null) Text(note, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
              ]),
            ),
            if (p != null && failed > 0) ...[
              const SizedBox(width: AppSpace.xs),
              ClTag(t('${appNumber(failed)} تعطّل', '$failed failed'), kit.error),
            ],
            const SizedBox(width: AppSpace.xxs),
            AnimatedRotation(
              turns: expanded ? 0.5 : 0,
              duration: AppMotion.of(context).base,
              curve: AppMotion.curve,
              child: Icon(Icons.keyboard_arrow_up_rounded, size: AppIconSize.lg, color: c.textMedium),
            ),
          ]),
        ),
      ),
    );
  }
}

class _UploadRow extends StatelessWidget {
  const _UploadRow({super.key, required this.task, required this.onCancel, required this.onRetry, required this.onDismiss});

  final UploadTask task;
  final void Function(UploadTask) onCancel;
  final void Function(UploadTask) onRetry;
  final void Function(UploadTask) onDismiss;

  static IconData _icon(String name) {
    final dot = name.lastIndexOf('.');
    return switch (dot < 0 ? '' : name.substring(dot + 1).toLowerCase()) {
      'mp4' || 'mov' || 'm4v' || 'mkv' || 'webm' || 'avi' || '3gp' => Icons.videocam_outlined,
      'png' || 'jpg' || 'jpeg' || 'gif' || 'webp' || 'heic' => Icons.image_outlined,
      _ => Icons.description_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final set = AppAreaScope.of(context);
    final (tone, label) = switch (task.status) {
      UploadStatus.success => (kit.ok, 'upload_done'.tr),
      UploadStatus.failed => (kit.error, 'upload_failed'.tr),
      UploadStatus.cancelled => (set.tone, 'upload_cancelled'.tr),
      UploadStatus.uploading => (set.tone, appPercent((task.progress * 100).round())),
    };
    final name = Text(task.fileName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700));
    final state = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium));
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppTouch.primary),
      child: Row(children: [
        ClLead(icon: _icon(task.fileName), tone: tone),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            LayoutBuilder(
              builder: (context, box) => box.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 170
                  ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [name, state])
                  : Row(children: [Expanded(child: name), const SizedBox(width: AppSpace.xs), state]),
            ),
            const SizedBox(height: AppSpace.xxs),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: LinearProgressIndicator(
                value: task.status == UploadStatus.success ? 1 : task.progress,
                minHeight: AppSpace.xs - 2,
                color: tone.color,
                backgroundColor: kit.track,
              ),
            ),
          ]),
        ),
        const SizedBox(width: AppSpace.xs),
        if (task.status == UploadStatus.uploading)
          ClBoxButton(icon: Icons.close_rounded, tooltip: 'cancel'.tr, onTap: () => onCancel(task))
        else if (task.status == UploadStatus.failed) ...[
          if (task.canRetry) ClBoxButton(icon: Icons.refresh_rounded, tooltip: 'retry'.tr, onTap: () => onRetry(task)),
          ClBoxButton(icon: Icons.close_rounded, tooltip: 'close'.tr, onTap: () => onDismiss(task)),
        ] else if (task.status == UploadStatus.success)
          SizedBox(width: ClBoxButton.side + AppSpace.xs, child: Icon(Icons.check_circle_rounded, size: AppIconSize.lg, color: kit.ok.color)),
      ]),
    );
  }
}
