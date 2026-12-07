// lib/features/attendance/attendance_take_panel.dart
//
// "Take attendance" (Tea1Class.dc.html?screen=attendance): ONE card with numbered steps, from plain values: pick the
// lesson (today's, else the next, is chosen already), how to take it (the code on the screen, a QR, or by hand: the
// manual register needs the course, so it is drawn only when [manualAvailable]) and, when [settings] is given, how
// registration runs. One filled button starts it. The projector code, the QR and the manual register are three
// separate views, never one screen. Teacher pages use the restrained motion only (M9 presses). The course page's
// Attendance tab (course_profile/t1_class_attendance.dart) and the launcher's sheet wire it.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/kit_palette.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppPressScale;
import 'package:flutter_education_app/features/attendance/attendance_strings.dart';
import 'package:flutter_education_app/features/attendance/attendance_ui.dart' show AttView;
import 'package:flutter_education_app/features/attendance/teacher_attendance_launcher.dart';
import 'package:flutter_education_app/features/courses/course_profile/t1_class_parts.dart';

/// The third step's values: how long registration stays open, how many nearby phones confirm a student (0 = none) and
/// whether the web app may check in.
class AttTakeSettings {
  const AttTakeSettings({
    required this.minutes,
    required this.confirmations,
    required this.allowWeb,
    required this.onMinutes,
    required this.onConfirmations,
    required this.onAllowWeb,
    this.onMore,
  });

  final int minutes, confirmations;
  final bool allowWeb;
  final ValueChanged<int> onMinutes, onConfirmations;
  final ValueChanged<bool> onAllowWeb;

  /// The rarer settings (the location check, the late seconds) of the chosen lesson.
  final ValueChanged<LauncherSession>? onMore;
}

class AttendanceTakePanel extends StatefulWidget {
  const AttendanceTakePanel({
    super.key,
    required this.sessions,
    required this.onStart,
    this.manualAvailable = false,
    this.nowUtc,
    this.settings,
    this.busy = false,
    this.error,
  });

  /// In course order (1 … n).
  final List<LauncherSession> sessions;

  /// The manual register needs the course; without it the third way is not drawn.
  final bool manualAvailable;

  /// Starts [view] for [session].
  final void Function(LauncherSession session, AttView view) onStart;

  /// Fixed "now" for tests.
  final DateTime? nowUtc;

  /// Null: the next screen asks (the launcher's sheet).
  final AttTakeSettings? settings;

  /// Registration is being opened, and why it could not be.
  final bool busy;
  final String? error;

  @override
  State<AttendanceTakePanel> createState() => _AttendanceTakePanelState();
}

class _AttendanceTakePanelState extends State<AttendanceTakePanel> {
  late final DateTime _now = widget.nowUtc ?? DateTime.now().toUtc();
  late int? _selected = launcherFocusId(widget.sessions, nowUtc: _now) ?? launcherOrder(widget.sessions, nowUtc: _now).firstOrNull?.id;
  AttView _view = AttView.code;

  LauncherSession? get _session => [for (final s in widget.sessions) if (s.id == _selected) s].firstOrNull;

  /// The small word on a lesson: today, next, a section, its share of students, or that nobody took it.
  (String, KitTone)? _tag(LauncherSession s, int? focusId) {
    final k = context.colors.kit;
    if (launcherIsToday(s, nowUtc: _now)) return (attT('att_launch_today'), k.accent(AppAccent.sky));
    if (s.missed) return (attT('t1_cl_missed'), k.error);
    if (s.rate != null) return (appPercent(s.rate!), s.rate! >= 75 ? k.ok : k.warn);
    if (s.id == focusId) return (attT('att_launch_next'), k.accent(AppAccent.sky));
    if (s.section) return (attT('t1_cl_section'), k.accent(AppAccent.sun));
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final ordered = launcherOrder(widget.sessions, nowUtc: _now);
    final focusId = launcherFocusId(widget.sessions, nowUtc: _now);
    final st = widget.settings;
    final manual = _view == AttView.manual;
    final methods = [
      (AttView.code, 'code', set.tone, Icons.desktop_windows_outlined),
      (AttView.qr, 'qr', c.kit.accent(AppAccent.sky), Icons.qr_code_2_rounded),
      if (widget.manualAvailable) (AttView.manual, 'manual', c.kit.warmTone, Icons.checklist_rounded),
    ];
    Widget method(int i) {
      final (view, id, tone, icon) = methods[i];
      return _MethodCard(
        key: ValueKey('att.view.$id'),
        tone: tone,
        icon: icon,
        title: attT('t1_cl_m_$id'),
        subtitle: attT('t1_cl_m_${id}_d'),
        selected: _view == view,
        onTap: () => setState(() => _view = view),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      ClHead(title: attT('t1_cl_take_title'), trailing: widget.manualAvailable ? ClTag(attT('t1_cl_one_of_three'), set.tone) : null),
      AppSpace.gapMd,
      ClStepHead(number: 1, title: attT('t1_cl_pick_lesson')),
      AppSpace.gapSm,
      if (ordered.isEmpty)
        AppEmpty(icon: Icons.event_busy_outlined, title: attT('att_launch_empty'))
      else
        AppHScroll(
          thumbVisibility: false,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (i, s) in ordered.indexed) ...[
              if (i > 0) AppSpace.gapSm,
              _LessonCard(
                name: s.name,
                when: _when(s),
                tag: _tag(s, focusId),
                today: launcherIsToday(s, nowUtc: _now),
                selected: s.id == _selected,
                onTap: () => setState(() => _selected = s.id),
              ),
            ],
          ]),
        ),
      AppSpace.gapLg,
      ClStepHead(number: 2, title: attT('t1_cl_how')),
      AppSpace.gapSm,
      LayoutBuilder(builder: (context, box) {
        final row = box.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= 170.0 * methods.length + AppSpace.sm * 2;
        if (!row) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < methods.length; i++) ...[if (i > 0) AppSpace.gapSm, method(i)],
          ]);
        }
        return IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < methods.length; i++) ...[if (i > 0) AppSpace.gapSm, Expanded(child: method(i))],
          ]),
        );
      }),
      if (st != null && !manual) ...[
        AppSpace.gapLg,
        ClStepHead(number: 3, title: attT('t1_cl_settings')),
        AppSpace.gapSm,
        ClSettingsBox(children: [
          ClSettingRow(
            title: attT('t1_cl_minutes'),
            subtitle: attT('t1_cl_minutes_d'),
            trailing: ClStepper(
              key: const ValueKey('att.minutes'),
              value: st.minutes,
              min: 5,
              max: 60,
              step: 5,
              text: attT('t1_cl_min_n', args: {'n': appNumber(st.minutes)}),
              label: attT('t1_cl_minutes'),
              onChanged: st.onMinutes,
            ),
          ),
          ClSettingRow(
            title: attT('t1_cl_near'),
            subtitle: attT('t1_cl_near_d'),
            trailing: ClStepper(
              key: const ValueKey('att.confirmations'),
              value: st.confirmations,
              max: 3,
              text: appNumber(st.confirmations),
              label: attT('t1_cl_near'),
              onChanged: st.onConfirmations,
            ),
          ),
          ClSettingRow(
            title: attT('t1_cl_web'),
            subtitle: attT('t1_cl_web_d'),
            trailing: AppSwitch(value: st.allowWeb, onChanged: st.onAllowWeb, semanticLabel: attT('t1_cl_web')),
          ),
        ]),
      ],
      if (widget.error != null) ...[
        AppSpace.gapSm,
        AppBanner(icon: Icons.error_outline_rounded, color: c.danger, text: widget.error!.startsWith('att_') ? attT(widget.error!) : widget.error!),
      ],
      AppSpace.gapLg,
      // the one filled button of the card (the reference's "Open registration"), the rarer settings beside it
      Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
        AppButton.primary(
          key: const ValueKey('att.start'),
          icon: manual ? Icons.checklist_rounded : Icons.assignment_turned_in_outlined,
          label: attT(manual ? 't1_cl_start_manual' : 't1_cl_start'),
          busy: widget.busy,
          onPressed: _session == null ? null : () => widget.onStart(_session!, _view),
        ),
        if (st?.onMore != null && !manual && _session != null)
          ClLink(label: attT('t1_cl_more'), onPressed: () => st!.onMore!(_session!)),
      ]),
    ]);
  }

  String _when(LauncherSession s) {
    final d = s.date;
    if (d == null) return '#${appNumber(s.number)}';
    if (launcherIsToday(s, nowUtc: _now)) return AppTime.time(d);
    return AppTime.date(d, pattern: 'EEE d MMM');
  }
}

/// One lesson of the first step: when, its small word, and its name.
class _LessonCard extends StatelessWidget {
  const _LessonCard({required this.name, required this.when, required this.selected, required this.onTap, this.tag, this.today = false});

  final String name, when;
  final (String, KitTone)? tag;
  final bool selected, today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final sky = c.kit.accent(AppAccent.sky);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: [name, when, if (tag != null) tag!.$1].join('، '),
      excludeSemantics: true,
      child: AppPressScale(
        child: Material(
          color: selected
              ? Color.alphaBlend(set.tint.withValues(alpha: .35), c.cardBg)
              : today
                  ? Color.alphaBlend(sky.tint.withValues(alpha: .5), c.cardBg)
                  : c.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.nav),
            side: BorderSide(color: selected ? set.mark : (today ? sky.color.withValues(alpha: .5) : c.kit.line), width: AppBorder.strong),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 170, maxWidth: 260, minHeight: AppTouch.primary),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                child: IntrinsicWidth(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisAlignment: MainAxisAlignment.center, children: [
                    Row(children: [
                      Expanded(child: Text(when, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w700))),
                      if (tag != null) ...[AppSpace.gapXs, Flexible(child: ClTag(tag!.$1, tag!.$2))],
                    ]),
                    const SizedBox(height: AppSpace.xxs),
                    Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One way of taking attendance: the tinted glyph box with the radio opposite, the name and one line; the chosen one
/// wears the role's edge and its wash.
class _MethodCard extends StatelessWidget {
  const _MethodCard({
    super.key,
    required this.tone,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final KitTone tone;
  final IconData icon;
  final String title, subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: '$title. $subtitle',
      excludeSemantics: true,
      child: AppPressScale(
        child: Material(
          color: selected ? Color.alphaBlend(set.tint.withValues(alpha: .4), c.cardBg) : c.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.tile),
            side: BorderSide(color: selected ? set.mark : c.kit.line, width: AppBorder.strong),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.sm),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  Container(
                    width: AppTouch.primary + AppBorder.focus,
                    height: AppTouch.primary + AppBorder.focus,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
                    child: Icon(icon, size: AppIconSize.lg, color: tone.ink),
                  ),
                  const Spacer(),
                  ClRadio(selected: selected),
                ]),
                AppSpace.gapSm,
                Text(title, style: AppType.tileTitle(context)),
                const SizedBox(height: AppSpace.xxs),
                Text(subtitle, style: AppType.meta(context).copyWith(color: c.textMedium)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
