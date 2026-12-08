// lib/features/parent/parent_pulse_widgets.dart — the parent home's "How is my child doing?" parts (D-305), redrawn
// for the redesign (Pa2Today, phase 4), all over plain values (ParentPulse, parent_pulse.dart) so the layout harness
// pumps them without a provider:
//
//   ParentChildSwitcher   the child chips (PaKidSwitcher) where no dashboard band carries them
//   ParentPulseHero       the hero of one child: the greeting, "<name> is doing well this week", one sentence, the
//                         full report (the one forward action) and "Message the teacher", three glass figures
//                         (attendance · average mark · missed work)
//   ParentInsightsCard    "Needs your attention": <= 4 findings in plain words, each a tile with its one action
//   ParentWeekCard        the child's next 7 days, grouped by day (today first)
//   ParentEventLine       one dated event (times · rail · title · live tag)
//   ParentSixWeeksCard    the 6-week attendance and average-mark bars (wide screens)
//   ParentPathCard        the learning path as a ring: done of total and the next course
//   ParentSubjectsCard    per course: the child's average against the class average (a marker on the bar), the
//                         tone (strength / needs focus), progress, missed sessions; "Message the teacher"
//   ParentRoadmapCard     the learning path without a total (the field and the next course)
//   parentInsightText     a finding → its sentence (translation keys pp_ins_*, countText for every count + noun)
//
// Role rules (KIT_SPEC 4.3): the parent gets M9 / M10 / M13 / M14 only, so nothing here loops or enters on its own;
// colours from context.colors and the kit tones, type from AppType, space from AppSpace, times through AppTime.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;

import '../../config/app_config.dart';
import 'pa_kit.dart';
import 'parent_overview.dart';
import 'parent_pulse.dart';

// ── texts ──────────────────────────────────────────────────────────────────

String _fmt(String key, Map<String, Object?> params) {
  var t = key.tr;
  // a number goes through appNumber (Arabic-Indic in Arabic, R2-G); text is placed as it is
  params.forEach((k, v) {
    if (v is num) t = t.replaceAll('{$k}%', appPercent(v)); // the sign follows the digits
    t = t.replaceAll('{$k}', v is num ? appNumber(v) : '${v ?? ''}');
  });
  return t;
}

String _sessions(int n) =>
    countText(n, ar1: 'حصة واحدة', ar2: 'حصتين', arFew: '{n} حصص', arMany: '{n} حصة', en1: '1 class', en: '{n} classes');

String _homework(int n) =>
    countText(n, ar1: 'واجب واحد', ar2: 'واجبين', arFew: '{n} واجبات', arMany: '{n} واجبًا', en1: '1 homework', en: '{n} homework');

String _exams(int n) =>
    countText(n, ar1: 'اختبار واحد', ar2: 'اختبارين', arFew: '{n} اختبارات', arMany: '{n} اختبارًا', en1: '1 exam', en: '{n} exams');

String _dates(int n) =>
    countText(n, ar1: 'موعد واحد', ar2: 'موعدين', arFew: '{n} مواعيد', arMany: '{n} موعدًا', en1: '1 date', en: '{n} dates');

int _n(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

String _course(Map<String, dynamic> p) => pulseName('${p['course_ar'] ?? ''}', '${p['course_en'] ?? ''}');

String _pct(num v) => appPercent(v.round());

/// One finding as a sentence about [childName].
String parentInsightText(PulseInsight i, String childName) {
  final p = i.params;
  final name = childName.split(' ').first;
  switch (i.code) {
    case 'missed_week':
      return _fmt('pp_ins_missed_week', {'name': name, 'sessions': _sessions(_n(p['count'])), 'scheduled': _n(p['scheduled'])});
    case 'homework_missing':
      return _fmt('pp_ins_homework_missing', {'homework': _homework(_n(p['count']))});
    case 'failed_exams':
      return _fmt('pp_ins_failed_exams', {'exams': _exams(_n(p['count']))});
    case 'inactive':
      return _fmt('pp_ins_inactive', {'days': daysText(_n(p['days']))});
    case 'grades_down':
    case 'grades_up':
      return _fmt('pp_ins_${i.code}', {'delta': _n(p['delta']), 'avg': _n(p['avg'])});
    case 'focus_subject':
      return _fmt('pp_ins_focus_subject', {'course': _course(p), 'avg': _n(p['avg'])});
    case 'weak_backlog':
      return _fmt('pp_ins_weak_backlog', {'course': _course(p), 'count': _n(p['count'])});
    case 'homework_soon':
      return _fmt('pp_ins_homework_soon', {'homework': _homework(_n(p['count']))});
    case 'exam_soon':
      final at = parentUtc(p['at']);
      return _fmt('pp_ins_exam_soon', {'title': p['title'] ?? '', 'at': at == null ? '' : AppTime.date(at, pattern: 'EEEE d MMM')});
    case 'open_alerts':
      return _fmt('pp_ins_open_alerts', {'count': _n(p['count'])});
    case 'above_class':
      return _fmt('pp_ins_above_class', {'delta': _n(p['delta'])});
    case 'strength':
      return _fmt('pp_ins_strength', {'course': _course(p)});
    case 'full_attendance':
      return _fmt('pp_ins_full_attendance', {'count': _n(p['count'])});
  }
  return i.code; // a code this app does not know yet (a newer server): the code, never a blank row
}

Color pulseStatusColor(BuildContext context, PulseStatus s) {
  final kit = context.colors.kit;
  return switch (s) {
    PulseStatus.onTrack => kit.ok.color,
    PulseStatus.watch => kit.warn.color,
    PulseStatus.needsYou => kit.live.color,
    PulseStatus.quiet => context.colors.textMedium,
  };
}

IconData pulseStatusIcon(PulseStatus s) => switch (s) {
      PulseStatus.onTrack => Icons.verified_rounded,
      PulseStatus.watch => Icons.visibility_rounded,
      PulseStatus.needsYou => Icons.priority_high_rounded,
      PulseStatus.quiet => Icons.nights_stay_rounded,
    };

String pulseStatusLabel(PulseStatus s) => 'pp_status_${s.wire}'.tr;

AppTone pulseStatusTone(PulseStatus s) => switch (s) {
      PulseStatus.onTrack => AppTone.success,
      PulseStatus.watch => AppTone.warning,
      PulseStatus.needsYou => AppTone.danger,
      PulseStatus.quiet => AppTone.neutral,
    };

/// The tone of a finding's icon box: a warning in the live red, good news in the ok green, a date coming in the
/// warning gold, alerts in the primary, anything else in the parent's own tone.
KitTone parentInsightTone(BuildContext context, PulseInsight i) {
  final kit = context.colors.kit;
  if (i.level == 'warn') return kit.live;
  if (i.level == 'good') return kit.ok;
  return switch (i.code) {
    'exam_soon' || 'homework_soon' => kit.warn,
    'open_alerts' => kit.primaryTone,
    _ => AppAreaScope.of(context).tone,
  };
}

IconData _insightIcon(PulseInsight i) => switch (i.code) {
      'missed_week' || 'full_attendance' => Icons.event_busy_rounded,
      'homework_missing' => Icons.warning_amber_rounded,
      'homework_soon' || 'exam_soon' => Icons.calendar_today_rounded,
      'failed_exams' => Icons.quiz_rounded,
      'inactive' => Icons.bedtime_rounded,
      'grades_down' => Icons.trending_down_rounded,
      'grades_up' || 'above_class' => Icons.keyboard_arrow_up_rounded,
      'focus_subject' || 'weak_backlog' => Icons.center_focus_strong_rounded,
      'open_alerts' => Icons.notifications_none_rounded,
      'strength' => Icons.star_rounded,
      _ => Icons.lightbulb_rounded,
    };

/// The page gutter the old home kit used; kept for callers that still pad by it.
const double parentHomeGutter = AppSpace.md;

// ── shared bits ────────────────────────────────────────────────────────────

/// A section card: the kit card with its title row (the title, an optional trailing at the end) over the body.
class ParentPulseSection extends StatelessWidget {
  const ParentPulseSection({super.key, required this.title, required this.icon, required this.child, this.trailing, this.padBody = true});

  final String title;

  /// Kept for callers; the redesign's card head has no glyph.
  final IconData icon;
  final Widget child;
  final Widget? trailing;

  /// Kept for callers: the kit card pads its body itself.
  final bool padBody;

  @override
  Widget build(BuildContext context) => AppCard(title: title, action: trailing, child: child);
}

// ── child switcher ─────────────────────────────────────────────────────────

/// The child chips where no dashboard band carries them (a preview of the Today body alone).
class ParentChildSwitcher extends StatelessWidget {
  const ParentChildSwitcher({super.key, required this.children, required this.selectedId, required this.onSelect, this.inset = 0});

  final List<ParentChildOverview> children;
  final int? selectedId;
  final ValueChanged<int?> onSelect;
  final double inset;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'pp_switch_hint'.tr,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          child: PaKidSwitcher(
            kids: [for (final c in children) PaKid(id: c.id, name: c.name, status: c.pulse?.status.wire)],
            selected: selectedId,
            onHero: false,
            onSelect: onSelect,
          ),
        ),
      );
}

// ── the child's hero ───────────────────────────────────────────────────────

/// The selected child's 6-week attendance (rates), or empty when there are fewer than two points.
List<double> parentAttendanceSpark(ParentPulse p) {
  final t = [for (final v in p.attendanceTrend) if (v != null) v.toDouble()];
  return t.length >= 2 ? t : const [];
}

/// The selected child's 6-week average marks, or empty when there are fewer than two points.
List<double> parentGradesSpark(ParentPulse p) {
  final t = [for (final v in p.grades?.trend ?? const <double?>[]) ?v];
  return t.length >= 2 ? t : const [];
}

/// The hero of one child (Pa2Today `screen=today`): "How is <name>?" with the status tag and the grade, the greeting,
/// "<name> is doing well this week", one summing-up sentence, "Message the teacher" (glass) and the full report (the
/// one filled button), then three glass figures (attendance · average mark · missed) with a line each on wide pages.
/// The green field of the window under it (AppHeroSurface without the drifting shapes), the carved S bottom.
class ParentPulseHero extends StatelessWidget {
  const ParentPulseHero({
    super.key,
    required this.child,
    required this.pulse,
    required this.onOpenReport,
    this.greeting,
    this.onMessage,
  });

  final ParentChildOverview child;
  final ParentPulse pulse;
  final VoidCallback onOpenReport;

  /// "Good evening, Ahmed" (null = none).
  final String? greeting;

  /// "Message the teacher"; null = not offered (no teacher, or the switch is off).
  final VoidCallback? onMessage;

  /// Below this width (in unscaled pixels) the two hero buttons stack.
  static const double _ctaRowMin = 330;

  /// One sentence that sums the week up: attendance, the average against the class, the homework still owed; the
  /// first finding (or the status line) when the server sent no figures.
  String _line() {
    final w = pulse.week, g = pulse.grades;
    final first = child.name.split(' ').first;
    final parts = <String>[
      if (w.scheduled > 0)
        w.missed == 0
            ? 'pa_sum_att_full'.tr
            : _fmt('pa_sum_att_missed', {'sessions': _sessions(w.missed), 'scheduled': appDigits('${w.scheduled}')}),
      if (g?.avg != null)
        _fmt(
          g!.classAvg == null ? 'pa_sum_avg' : (g.avg! >= g.classAvg! ? 'pa_sum_avg_above' : 'pa_sum_avg_below'),
          {'avg': _pct(g.avg!)},
        ),
    ];
    if (parts.isEmpty) {
      if (pulse.insights.isNotEmpty) return parentInsightText(pulse.insights.first, child.name);
      return 'pa_head_line_${pulse.status.wire}'.tr.replaceAll('{name}', first);
    }
    final head = parts.length == 1 ? parts.first : _fmt('pa_sum_join', {'a': parts[0], 'b': parts[1]});
    final hw = w.homeworkMissing > 0 ? ' ${_fmt('pa_sum_hw', {'homework': _homework(w.homeworkMissing)})}' : '';
    return '$head$hw';
  }

  String _missedNote() {
    final w = pulse.week;
    final parts = [
      if (w.missed > 0) _fmt('pa_note_sessions_missed', {'sessions': _sessions(w.missed)}),
      if (w.homeworkMissing > 0) _fmt('pa_note_hw_missing', {'homework': _homework(w.homeworkMissing)}),
    ];
    return parts.isEmpty ? 'pa_note_nothing_missed'.tr : parts.join(paT('، ', ', '));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final w = pulse.week, g = pulse.grades;
    final first = child.name.split(' ').first;
    final missedWork = w.missed + w.homeworkMissing;
    final delta = g?.delta?.round();
    final wide = paWide(context);
    final grade = '${child.child['grade_name'] ?? ''}';
    final kicker = greeting;

    final who = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
      Container(
        padding: const EdgeInsets.all(AppBorder.focus),
        decoration: BoxDecoration(shape: BoxShape.circle, color: c.heroGlassBorder),
        child: PaKidAvatar(id: child.id, name: child.name, size: AppChip.height),
      ),
      Text(_fmt('pa_how_is', {'name': first}),
          style: AppType.tileTitle(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
      AppStatusBadge(label: pulseStatusLabel(pulse.status), tone: pulseStatusTone(pulse.status)),
      if (grade.isNotEmpty)
        Text(grade, style: AppType.meta(context).copyWith(color: c.onHeroMuted, fontWeight: FontWeight.w600)),
    ]);

    final msg = onMessage == null
        ? null
        : PaGlassButton(
            key: const ValueKey('pa.today.message'),
            label: 'pa_message_teacher'.tr,
            icon: Icons.chat_bubble_outline_rounded,
            expand: !wide,
            onPressed: onMessage!,
          );
    final report = AppButton.hot(
      key: const ValueKey('pa.today.report'),
      label: 'pa_full_report'.tr,
      icon: Icons.bar_chart_rounded,
      expand: !wide,
      onPressed: onOpenReport,
    );
    final cta = wide
        // `.td-cta`: the glass button and the hot one, 10 px apart
        ? Row(mainAxisSize: MainAxisSize.min, children: [if (msg != null) ...[msg, const SizedBox(width: AppSpace.xs + AppSpace.xxs / 2)], report])
        // side by side on a phone (Pa2), one under the other where the two labels no longer fit (320 px, large text)
        : LayoutBuilder(builder: (context, box) {
            final scale = MediaQuery.textScalerOf(context).scale(1);
            if (msg == null) return report;
            if (box.maxWidth / scale < _ctaRowMin) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [report, const SizedBox(height: AppSpace.xs), msg]);
            }
            return Row(children: [Expanded(child: msg), const SizedBox(width: AppSpace.sm), Expanded(child: report)]);
          });

    final stats = [
      PaHeroStat(
        label: 'pa_attendance'.tr,
        value: w.rate == null ? '—' : _pct(w.rate!),
        note: w.scheduled == 0 ? null : (w.missed == 0 ? 'pa_note_att_full'.tr : _fmt('pa_note_sessions_missed', {'sessions': _sessions(w.missed)})),
      ),
      PaHeroStat(
        label: 'pa_grade_avg'.tr,
        value: g?.avg == null ? '—' : _pct(g!.avg!),
        note: delta == null || delta == 0
            ? null
            : _fmt(delta > 0 ? 'pa_note_grade_up' : 'pa_note_grade_down', {'n': appDigits('${delta.abs()}')}),
        noteIcon: delta == null || delta == 0 ? null : (delta > 0 ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded),
      ),
      PaHeroStat(label: 'pa_missed'.tr, value: appDigits('$missedWork'), note: _missedNote()),
    ];

    return PaHero(
      top: who,
      kicker: kicker,
      title: 'pa_head_${pulse.status.wire}'.tr.replaceAll('{name}', first),
      subtitle: _line(),
      action: cta,
      stats: stats,
    );
  }
}

// ── needs your attention ───────────────────────────────────────────────────

class ParentInsightsCard extends StatelessWidget {
  const ParentInsightsCard({super.key, required this.childName, required this.insights, required this.onAction, this.canMessage = true});

  final String childName;
  final List<PulseInsight> insights;
  final ValueChanged<PulseInsight> onAction;

  /// false: the `parent.message_teacher` switch is off → that action is not offered.
  final bool canMessage;

  String? _actionLabel(PulseAction? a) => switch (a?.kind) {
        PulseActionKind.messageTeacher => canMessage ? 'pa_message_teacher'.tr : null,
        PulseActionKind.openReport => 'pa_open_report'.tr,
        PulseActionKind.openAlerts => 'pa_show_alerts'.tr,
        null => null,
      };

  @override
  Widget build(BuildContext context) {
    return AppCard(
      title: 'pa_needs_title'.tr,
      action: insights.isEmpty ? null : Flexible(flex: 0, child: AppStatusBadge(label: appDigits('${insights.length}'), tone: AppTone.warning)),
      child: insights.isEmpty
          ? AppTile(icon: Icons.check_rounded, tone: context.colors.kit.ok, title: 'pa_all_clear'.tr)
          : PaStack(gap: AppSpace.sm, children: [
              for (final i in insights)
                _InsightTile(
                  insight: i,
                  text: parentInsightText(i, childName),
                  actionLabel: _actionLabel(i.action),
                  onAction: () => onAction(i),
                ),
            ]),
    );
  }
}

/// One finding (Pa2Today `.td-find`): the icon box, the sentence and its one action — at the row's end on a wide
/// card, under the sentence (at its start) on a phone.
class _InsightTile extends StatelessWidget {
  const _InsightTile({required this.insight, required this.text, this.actionLabel, required this.onAction});

  final PulseInsight insight;
  final String text;
  final String? actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = actionLabel;
    final button = label == null ? null : AppButton.secondary(label: label, size: AppButtonSize.sm, onPressed: onAction);
    final sentence = Text(text, style: AppType.row(context).copyWith(fontWeight: FontWeight.w600));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm),
      decoration: BoxDecoration(
        color: c.kit.well,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      child: LayoutBuilder(builder: (context, box) {
        final inline = box.maxWidth >= Breakpoints.mobile * .6;
        return Row(crossAxisAlignment: inline ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
          AppIconBox(icon: _insightIcon(insight), tone: parentInsightTone(context, insight)),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: inline || button == null
                ? sentence
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    sentence,
                    const SizedBox(height: AppSpace.sm),
                    button,
                  ]),
          ),
          if (inline && button != null) ...[const SizedBox(width: AppSpace.sm), button],
        ]);
      }),
    );
  }
}

// ── this week ──────────────────────────────────────────────────────────────

class ParentWeekCard extends StatelessWidget {
  const ParentWeekCard({super.key, required this.events});

  final List<ParentEventRow> events;

  String _dayLabel(DateTime wallDay, DateTime today) {
    final d = DateTime(wallDay.year, wallDay.month, wallDay.day).difference(DateTime(today.year, today.month, today.day)).inDays;
    if (d == 0) return 'pp_today'.tr;
    if (d == 1) return 'pp_tomorrow'.tr;
    return AppTime.date(AppTime.fromZone(wallDay), pattern: 'EEEE d MMM');
  }

  @override
  Widget build(BuildContext context) {
    final set = AppAreaScope.of(context);
    final today = AppTime.toZone(DateTime.now().toUtc());
    final groups = <String, List<ParentEventRow>>{};
    for (final e in events) {
      final s = e.startsAt;
      if (s == null) continue;
      groups.putIfAbsent(_dayLabel(AppTime.toZone(s), today), () => []).add(e);
    }
    return AppCard(
      title: 'pp_this_week'.tr,
      action: groups.isEmpty ? null : Flexible(flex: 0, child: AppStatusBadge(label: _dates(events.length), tone: AppTone.info)),
      child: groups.isEmpty
          ? Text('pp_week_empty'.tr, style: AppType.body(context))
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, g) in groups.entries.indexed) ...[
                // `.k-sc-row`: a dashed rule under every row but the last
                if (i > 0) PaDashedRule(color: context.colors.kit.line),
                Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : AppSpace.sm, bottom: AppSpace.xxs),
                  child: Text(g.key, style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: set.ink)),
                ),
                for (final (j, e) in g.value.indexed) ...[
                  if (j > 0) PaDashedRule(color: context.colors.kit.line),
                  ParentEventLine(event: e, showEnd: false),
                ],
              ],
            ]),
    );
  }
}

/// One dated event: the start and end times · a rail in the event's tone · the title and its line · a live tag
/// while it runs.
class ParentEventLine extends StatelessWidget {
  const ParentEventLine({super.key, required this.event, this.now, this.showEnd = true});

  /// The end time under the start (the all-children day); the week of one child shows the start only.
  final bool showEnd;

  final ParentEventRow event;

  /// The instant that decides "live" and "past" (default: now).
  final DateTime? now;

  static const double _timeWidth = AppSpace.xxxl;

  /// Below this width the live tag goes under the title.
  static const double _tagAtEndFrom = 280;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final set = AppAreaScope.of(context);
    final s = event.startsAt, e = event.endsAt;
    final at = now ?? DateTime.now().toUtc();
    final live = s != null && e != null && !at.isBefore(s) && at.isBefore(e);
    final past = e != null && !at.isBefore(e);
    final exam = event.source == 'exam' || event.kind == 'exam';
    final rail = exam ? kit.warn.color : (past ? c.divider : set.a);
    final sub = [
      if (event.mode == 'online') 'pa_remote'.tr,
      if (event.mode == 'offline') 'pa_in_person'.tr,
      if (event.subtitle.isNotEmpty) event.subtitle,
      if (event.location.isNotEmpty) event.location,
    ].join(paT('، ', ', '));
    const tabular = [FontFeature.tabularFigures()];
    return LayoutBuilder(builder: (context, box) {
      // the live tag stands at the end where there is room, under the title on a narrow card
      final tagAtEnd = box.maxWidth >= _tagAtEndFrom;
      return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            width: _timeWidth,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s == null ? '—' : AppTime.time(s), maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark, fontFeatures: tabular)),
              if (e != null && showEnd)
                Text(AppTime.time(e), maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: AppType.meta(context).copyWith(fontFeatures: tabular)),
            ]),
          ),
          Container(
            width: AppBorder.focus * 2,
            margin: const EdgeInsetsDirectional.only(end: AppSpace.sm),
            decoration: BoxDecoration(color: rail, borderRadius: BorderRadius.circular(AppRadius.pill)),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(event.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: AppType.row(context).copyWith(color: past ? c.textMedium : c.textDark, fontWeight: FontWeight.w600)),
              if (sub.isNotEmpty) Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              if (exam && !tagAtEnd)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.xxs),
                  child: AppStatusBadge(label: 'pp_exam_tag'.tr, tone: AppTone.warning, dense: true),
                ),
              if (live && !tagAtEnd)
                Padding(padding: const EdgeInsets.only(top: AppSpace.xxs), child: AppLiveTag(slap: false, label: showEnd ? null : 'pa_live_now'.tr)),
            ]),
          ),
          if (live && tagAtEnd) ...[
            const SizedBox(width: AppSpace.xs),
            Center(child: AppLiveTag(slap: false, label: showEnd ? null : 'pa_live_now'.tr)),
          ],
          if (exam && tagAtEnd) ...[
            const SizedBox(width: AppSpace.xs),
            Center(child: AppStatusBadge(label: 'pp_exam_tag'.tr, tone: AppTone.warning, dense: true)),
          ],
        ]),
      ),
    );
    });
  }
}

// ── the last six weeks ─────────────────────────────────────────────────────

/// "The last 6 weeks": attendance and the average mark as six bars each, side by side (one under the other on a
/// phone). Attendance in the ok tone, the marks in the child's own accent; the newest bar is the full colour.
class ParentSixWeeksCard extends StatelessWidget {
  const ParentSixWeeksCard({super.key, required this.pulse, this.childId});

  final ParentPulse pulse;

  /// The child whose accent the marks wear (null: the live tone).
  final int? childId;

  @override
  Widget build(BuildContext context) {
    final att = parentAttendanceSpark(pulse), grades = parentGradesSpark(pulse);
    final kit = context.colors.kit;
    final id = childId;
    final tiles = <Widget>[
      if (att.isNotEmpty)
        _Bars(label: 'pa_attendance'.tr, value: pulse.week.rate == null ? '—' : _pct(pulse.week.rate!), values: att, tone: kit.ok),
      if (grades.isNotEmpty)
        _Bars(
          label: 'pa_grade_avg'.tr,
          value: pulse.grades?.avg == null ? '—' : _pct(pulse.grades!.avg!),
          values: grades,
          tone: id == null ? kit.live : paKidTone(context, id),
        ),
    ];
    if (tiles.isEmpty) return const SizedBox.shrink();
    return AppCard(
      title: 'pa_six_weeks'.tr,
      child: LayoutBuilder(builder: (context, box) {
        // two side by side from a card wide enough for both (Pa2 `.k-g2`), one under the other on a phone
        if (!paWide(context)) return PaStack(gap: AppSpace.sm, children: tiles);
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < tiles.length; i++) ...[if (i > 0) const SizedBox(width: AppSpace.sm), Expanded(child: tiles[i])],
        ]);
      }),
    );
  }
}

class _Bars extends StatelessWidget {
  const _Bars({required this.label, required this.value, required this.values, required this.tone});

  final String label, value;
  final List<double> values;
  final KitTone tone;

  static const double _height = AppSpace.xxl + AppSpace.xs;

  /// The bars start at 55 % (Pa2 `.td-bars`): six weeks of 85–100 % would otherwise all look full.
  static double _factor(double v) => ((v - 55) * 2.2 / 100).clamp(.1, 1.0).toDouble();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = Radius.circular(AppSpace.xxs);
    const foot = Radius.circular(AppBorder.focus);
    return Semantics(
      label: '$label $value',
      child: Container(
        padding: const EdgeInsets.all(AppSpace.sm),
        decoration: BoxDecoration(
          color: c.kit.well,
          borderRadius: BorderRadius.circular(AppRadius.tile),
          border: Border.all(color: c.kit.line, width: AppBorder.strong),
        ),
        child: ExcludeSemantics(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            const SizedBox(height: AppSpace.xxs),
            Text(value, style: AppType.statFigure(context, wide: false).copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpace.xs),
            SizedBox(
              height: _height,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (var i = 0; i < values.length; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpace.xxs),
                  Expanded(
                    child: FractionallySizedBox(
                      heightFactor: _factor(values[i]),
                      alignment: Alignment.bottomCenter,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: i == values.length - 1 ? tone.color : tone.color.withValues(alpha: .85),
                          borderRadius: BorderRadius.only(topLeft: top, topRight: top, bottomLeft: foot, bottomRight: foot),
                        ),
                      ),
                    ),
                  ),
                ],
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

// ── the learning path as a ring ────────────────────────────────────────────

class ParentPathCard extends StatelessWidget {
  const ParentPathCard({super.key, required this.roadmap, this.childId});

  final PulseRoadmap roadmap;

  /// The child whose accent the ring wears (null: the area's).
  final int? childId;

  @override
  Widget build(BuildContext context) {
    final r = roadmap;
    final id = childId;
    final of = _fmt('pa_n_of_m', {'n': appDigits('${r.done}'), 'm': appDigits('${r.total}')});
    return AppCard(
      title: 'pa_learning_path'.tr,
      child: Row(children: [
        AppProgressRing(
          value: r.ratio,
          size: AppDashSize.ring,
          stroke: AppSpace.xs - AppBorder.hairline,
          tone: id == null ? null : paKidTone(context, id),
          label: of,
          semanticLabel: of,
          labelStyle: AppType.label(context).copyWith(color: context.colors.textDark, fontWeight: FontWeight.w700),
        ),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_fmt('pa_path_done', {'n': of}), style: AppType.tileTitle(context)),
            if (r.next.isNotEmpty)
              Text(_fmt('pa_path_next', {'name': r.next}), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
        ),
      ]),
    );
  }
}

// ── subjects ───────────────────────────────────────────────────────────────

/// A course's glyph by its subject (the course name's first part through the kit's subject map).
IconData parentSubjectIcon(String name) {
  var head = name.split(RegExp('[،,]')).first.trim();
  if (head.contains('لغتي') || head.contains('لغتنا')) return Icons.edit_outlined;
  if (subjectKeyFor(head) == 'other' && head.startsWith('ال')) head = head.substring(2);
  return switch (subjectKeyFor(head)) {
    'math' => Icons.calculate_outlined,
    'physics' => Icons.bolt_rounded,
    'chem' || 'bio' => Icons.science_outlined,
    'english' => Icons.translate_rounded,
    'arabic' => Icons.edit_outlined,
    'quran' || 'islamic' => Icons.menu_book_rounded,
    'code' => Icons.code_rounded,
    'qudurat' => Icons.psychology_outlined,
    _ => head.contains('علوم') || head.toLowerCase().contains('science') ? Icons.science_outlined : Icons.school_outlined,
  };
}

/// "Subjects": per course the child's average against the class average (a marker on the bar), the tone (strength /
/// needs focus), progress and missed classes, "Message the teacher"; a legend in the head (the child · the class
/// average, whose tooltip says the class figure is one pooled number). Two columns on a wide page.
class ParentSubjectsCard extends StatelessWidget {
  const ParentSubjectsCard({super.key, required this.subjects, this.onMessage, this.childId, this.childName = ''});

  final List<PulseSubject> subjects;

  /// "Message the teacher" of one course; null: not offered (switch off).
  final ValueChanged<PulseSubject>? onMessage;

  /// The child whose accent the bars wear, and the legend's name.
  final int? childId;
  final String childName;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final id = childId;
    final tone = id == null ? AppAreaScope.of(context).tone : paKidTone(context, id);
    final anyClass = subjects.any((s) => s.classAvg != null);
    final first = childName.trim().split(' ').first;
    final legend = Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xxs, alignment: WrapAlignment.end, crossAxisAlignment: WrapCrossAlignment.center, children: [
      if (first.isNotEmpty)
        Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: AppSpace.sm + AppBorder.focus,
            height: AppSpace.xs - AppBorder.focus,
            decoration: BoxDecoration(color: tone.color, borderRadius: BorderRadius.circular(AppRadius.pill)),
          ),
          const SizedBox(width: AppSpace.xxs),
          Flexible(child: Text(first, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600))),
        ]),
      if (anyClass)
        Tooltip(
          message: 'pp_subj_privacy'.tr,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: AppBorder.focus * 1.5,
              height: AppSpace.sm,
              decoration: BoxDecoration(color: c.kit.ink, borderRadius: BorderRadius.circular(AppBorder.focus)),
            ),
            const SizedBox(width: AppSpace.xxs),
            Flexible(child: Text('pa_class_avg'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600))),
          ]),
        ),
    ]);
    final rows = [
      for (final s in subjects)
        _SubjectRow(subject: s, tone: tone, onMessage: onMessage == null || s.teacher == null ? null : () => onMessage!(s)),
    ];
    return AppCard(
      title: 'pp_subjects'.tr,
      action: Flexible(child: Align(alignment: AlignmentDirectional.centerEnd, child: legend)),
      child: LayoutBuilder(builder: (context, box) {
        final two = paWide(context) && box.maxWidth >= Breakpoints.mobile;
        if (!two) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.kit.line),
              rows[i],
            ],
          ]);
        }
        final pairs = (rows.length / 2).ceil();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var r = 0; r < pairs; r++) ...[
            if (r > 0)
              Row(children: [
                Expanded(child: Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.kit.line)),
                const SizedBox(width: AppSpace.xl),
                Expanded(child: r * 2 + 1 < rows.length ? Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.kit.line) : const SizedBox(height: AppBorder.hairline)),
              ]),
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: rows[r * 2]),
                const SizedBox(width: AppSpace.xl),
                Expanded(child: r * 2 + 1 < rows.length ? rows[r * 2 + 1] : const SizedBox.shrink()),
              ]),
            ),
          ],
        ]);
      }),
    );
  }
}

class _SubjectRow extends StatelessWidget {
  const _SubjectRow({required this.subject, required this.tone, this.onMessage});
  final PulseSubject subject;
  final KitTone tone;
  final VoidCallback? onMessage;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = subject;
    final meta = [
      if (s.classAvg != null) _fmt('pp_subj_class', {'n': s.classAvg!.round()}),
      _fmt('pp_subj_progress', {'n': s.progress.round()}),
      _fmt('pa_subj_missed', {'n': appDigits('${s.missed}')}),
    ].join(paT('، ', ', '));
    final chat = onMessage;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        AppIconBox(icon: parentSubjectIcon(s.name), tone: tone),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(s.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
                  if (s.isStrength || s.isFocus)
                    AppStatusBadge(label: 'pp_subj_${s.tone}'.tr, tone: s.isFocus ? AppTone.warning : AppTone.success, dense: true),
                ]),
              ),
              const SizedBox(width: AppSpace.xs),
              Text(s.avg == null ? '—' : _pct(s.avg!),
                  style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()])),
            ]),
            const SizedBox(height: AppSpace.xs),
            PaMarkerBar(value: s.avg ?? 0, marker: s.classAvg, color: s.avg == null ? c.divider : tone.color),
            const SizedBox(height: AppSpace.xs),
            Text(s.avg == null ? '${'pp_subj_no_marks'.tr}${paT('، ', ', ')}$meta' : meta, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: AppType.meta(context)),
          ]),
        ),
        if (chat != null) ...[
          const SizedBox(width: AppSpace.sm),
          PaRoundIconButton(
            icon: Icons.chat_bubble_outline_rounded,
            tooltip: '${'pa_message_teacher'.tr} · ${s.teacher!.name}',
            onPressed: chat,
          ),
        ],
      ]),
    );
  }
}

// ── roadmap without a total ────────────────────────────────────────────────

class ParentRoadmapCard extends StatelessWidget {
  const ParentRoadmapCard({super.key, required this.roadmap, required this.childName});
  final PulseRoadmap roadmap;
  final String childName;

  @override
  Widget build(BuildContext context) {
    final r = roadmap;
    final set = AppAreaScope.of(context);
    return AppCard(
      title: 'pa_learning_path'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (r.field.isNotEmpty)
          Text(_fmt('pp_road_hint', {'name': childName.split(' ').first, 'field': r.field}), maxLines: 2, overflow: TextOverflow.ellipsis,
              style: AppType.body(context)),
        if (r.next.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          Row(children: [
            Icon(Icons.flag_rounded, size: AppIconSize.sm, color: set.ink),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(_fmt('pa_path_next', {'name': r.next}), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context))),
            if (r.nextProgress != null && r.nextProgress! > 0) ...[
              const SizedBox(width: AppSpace.xs),
              Text(_pct(r.nextProgress!), style: AppType.label(context).copyWith(fontWeight: FontWeight.w600)),
            ],
          ]),
        ],
      ]),
    );
  }
}
