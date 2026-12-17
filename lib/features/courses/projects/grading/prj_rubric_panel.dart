// lib/features/courses/projects/grading/prj_rubric_panel.dart — the rubric side of a team's review (D-2768, D-2769):
// one stepper + slider per criterion, the total in the figure role, «درجة واحدة للفريق كله» (a group of two or
// more), the per-member grid when it is off, the late line with its override, the team's feedback, a private note
// per student, and «احفظ · أعِد للتعديل · انشر الدرجة».
//
//   final draft = PrjGradeDraft.of(review);
//   PrjRubricPanel(draft: draft, rubric: review.rubric, lateDays: 2, onChanged: () => setState(() {}), onSave: …)
//
// [PrjGradeDraft] is the pure state (no widget): switching the team switch off copies the team's scores to every
// member not edited by hand; switching it back on keeps the team's scores as they were, and the members' own
// scores stay for the next time — nothing typed is ever lost by the switch. [toMembers] / [teamScores] are the
// body of `PUT …/teams/{tid}/grade`; the private note and a penalty override are sent every time (the server
// keeps a note it is not sent, but falls back to the automatic penalty without an override).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

import '../prj_models.dart';
import '../prj_texts.dart';

/// One line of the rubric: a criterion, or `total` for a project with no criteria (against `max_points`).
@immutable
class PrjGradeKey {
  const PrjGradeKey(this.key, this.title, this.points, {this.description});
  final String key;
  final String title;
  final String? description;
  final double points;
}

/// The server's late penalty (../back features/courses/projects/rules.py penalty), for the preview before a save.
double prjLatePenalty(double subtotal, double? pct, int days) {
  if (pct == null || pct <= 0 || days <= 0 || subtotal <= 0) return 0;
  final p = subtotal * (pct * days).clamp(0, 100) / 100;
  return _round2(p < subtotal ? p : subtotal);
}

double _round2(double v) => (v * 100).roundToDouble() / 100;

/// What the grader is typing for one team, before `PUT …/grade`.
class PrjGradeDraft {
  PrjGradeDraft._({
    required this.keys,
    required this.members,
    required this.same,
    required this.team,
    required this.perMember,
    required this.notes,
    required this.feedback,
    required this.overrides,
    required this.reasons,
  });

  /// From a review: the saved grades when there are any (one grade for all when every member has the same scores),
  /// else the project's default mode and zeros.
  factory PrjGradeDraft.of(PrjReview r) {
    final crit = [...r.rubric.criteria]..sort((a, b) => a.position.compareTo(b.position));
    final keys = crit.isEmpty
        ? [PrjGradeKey('total', t('الدرجة', 'Grade'), r.rubric.maxPoints)]
        : [for (final c in crit) PrjGradeKey('${c.id ?? 0}', c.title, c.points, description: c.description)];
    final members = r.team.members;
    Map<String, double> scoresOf(PrjGradeRow g) => crit.isEmpty
        ? {'total': g.subtotal}
        : {for (final k in keys) k.key: g.scores[int.tryParse(k.key) ?? -1] ?? 0};
    final per = <int, Map<String, double>>{};
    final notes = <int, String>{};
    final overrides = <int, double>{};
    final reasons = <int, String>{};
    var feedback = '';
    for (final m in members) {
      final g = r.gradeOf(m.id);
      if (g == null) continue;
      per[m.id] = scoresOf(g);
      if (g.privateNote.trim().isNotEmpty) notes[m.id] = g.privateNote;
      final why = g.penaltyOverrideReason?.trim() ?? '';
      if (why.isNotEmpty) {
        overrides[m.id] = g.penalty;
        reasons[m.id] = why;
      }
      if (feedback.isEmpty && g.feedback.trim().isNotEmpty) feedback = g.feedback;
    }
    final graded = per.isNotEmpty;
    final same = !graded
        ? r.rubric.gradeModeSame
        : per.length == members.length && per.values.every((s) => _sameScores(s, per.values.first, keys));
    final team = graded ? {...per.values.first} : {for (final k in keys) k.key: 0.0};
    return PrjGradeDraft._(
      keys: keys,
      members: members,
      same: same || members.length < 2,
      team: team,
      perMember: per,
      notes: notes,
      feedback: feedback,
      overrides: overrides,
      reasons: reasons,
    );
  }

  final List<PrjGradeKey> keys;
  final List<PrjMember> members;

  /// One grade for the whole team.
  bool same;
  final Map<String, double> team;
  final Map<int, Map<String, double>> perMember;
  final Map<int, String> notes;
  String feedback;

  /// A hand-set late penalty (the same for every member) and its reason.
  final Map<int, double> overrides;
  final Map<int, String> reasons;

  /// Members whose own scores were typed while the switch was off (the switch never overwrites them).
  final Set<int> _edited = {};
  bool dirty = false;

  bool get group => members.length > 1;
  double get maxPoints => keys.fold<double>(0, (a, k) => a + k.points);

  /// Switches «درجة واحدة للفريق كله» without losing a score: off → every member not edited by hand starts from the
  /// team's scores; on → the team's scores are what they were.
  void setSame(bool value) {
    if (value == same) return;
    if (!value) {
      for (final m in members) {
        if (!_edited.contains(m.id)) perMember[m.id] = {...team};
      }
    }
    same = value;
    dirty = true;
  }

  double scoreOf(String key, {int? student}) {
    final src = student == null || same ? team : (perMember[student] ?? team);
    return src[key] ?? 0;
  }

  /// Sets a score (clamped to the line's points, two decimals). [student] null = the team's.
  void setScore(String key, double value, {int? student}) {
    final k = keys.firstWhere((x) => x.key == key);
    final v = _round2(value.clamp(0, k.points).toDouble());
    if (student == null || same) {
      if (team[key] == v) return;
      team[key] = v;
    } else {
      final row = perMember.putIfAbsent(student, () => {...team});
      _edited.add(student);
      if (row[key] == v) return;
      row[key] = v;
    }
    dirty = true;
  }

  double subtotal({int? student}) => _round2(keys.fold<double>(0, (a, k) => a + scoreOf(k.key, student: student)));

  void setFeedback(String v) {
    if (v == feedback) return;
    feedback = v;
    dirty = true;
  }

  void setNote(int student, String v) {
    if ((notes[student] ?? '') == v) return;
    notes[student] = v;
    dirty = true;
  }

  /// The hand-set penalty of the team (null = the automatic one).
  double? get override => overrides.isEmpty ? null : overrides.values.first;
  String get overrideReason => reasons.isEmpty ? '' : reasons.values.first;

  void setOverride(double? value, {String? reason}) {
    if (value == null) {
      if (overrides.isEmpty) return;
      overrides.clear();
      reasons.clear();
    } else {
      for (final m in members) {
        overrides[m.id] = value < 0 ? 0 : value;
        reasons[m.id] = reason ?? reasons[m.id] ?? '';
      }
    }
    dirty = true;
  }

  /// The penalty one student gets: the override (never above the subtotal) or the server's rule.
  double penaltyOf({int? student, double? pct, int lateDays = 0}) {
    final sub = subtotal(student: student);
    final o = override;
    if (o != null) return o > sub ? sub : _round2(o);
    return prjLatePenalty(sub, pct, lateDays);
  }

  double finalOf({int? student, double? pct, int lateDays = 0}) {
    final f = subtotal(student: student) - penaltyOf(student: student, pct: pct, lateDays: lateDays);
    return f < 0 ? 0 : _round2(f);
  }

  /// A missing reason for an override (the server answers 422 without one).
  bool get needsReason => override != null && overrideReason.trim().isEmpty;

  Map<String, double>? get teamScores => same ? {...team} : null;

  List<PrjMemberGrade> toMembers() => [
        for (final m in members)
          PrjMemberGrade(
            studentId: m.id,
            scores: same ? null : {...(perMember[m.id] ?? team)},
            penaltyOverride: overrides[m.id],
            reason: overrides.containsKey(m.id) ? reasons[m.id]?.trim() : null,
            privateNote: notes[m.id]?.trim() ?? '',
          ),
      ];
}

bool _sameScores(Map<String, double> a, Map<String, double> b, List<PrjGradeKey> keys) =>
    keys.every((k) => ((a[k.key] ?? 0) - (b[k.key] ?? 0)).abs() < 0.005);

/// «الدرجة» line of the panel: «١٨ من ٢٠».
String prjOutOf(double got, double max) => t('${prjNum(got)} من ${prjNum(max)}', '${prjNum(got)} of ${prjNum(max)}');

/// The width of a score field (stepper buttons included).
const double _kScoreField = 136;

/// The rubric panel from plain values. [onChanged] is called after every edit of [draft] (the parent redraws).
class PrjRubricPanel extends StatefulWidget {
  const PrjRubricPanel({
    super.key,
    required this.draft,
    required this.rubric,
    this.lateDays = 0,
    this.canGrade = true,
    this.published = false,
    this.graded = false,
    this.onChanged,
    this.onSave,
    this.onReturn,
    this.onPublish,
    this.saving = false,
  });

  final PrjGradeDraft draft;
  final PrjRubric rubric;

  /// Whole days the shown submission came in late.
  final int lateDays;

  /// False when the team has not submitted (nothing to grade yet).
  final bool canGrade;

  /// Every member's grade is published.
  final bool published;

  /// A grade is saved (publish needs one).
  final bool graded;
  final VoidCallback? onChanged;
  final AppAsyncCallback? onSave;
  final AppAsyncCallback? onReturn;
  final AppAsyncCallback? onPublish;
  final bool saving;

  @override
  State<PrjRubricPanel> createState() => _PrjRubricPanelState();
}

class _PrjRubricPanelState extends State<PrjRubricPanel> {
  final Map<String, TextEditingController> _num = {};
  final Map<int, TextEditingController> _notes = {};
  late TextEditingController _feedback;
  late TextEditingController _penalty;
  late TextEditingController _reason;
  bool _editPenalty = false;

  PrjGradeDraft get d => widget.draft;

  @override
  void initState() {
    super.initState();
    _bind();
  }

  void _bind() {
    _feedback = TextEditingController(text: d.feedback);
    _penalty = TextEditingController(text: d.override == null ? '' : prjNum(d.override!));
    _reason = TextEditingController(text: d.overrideReason);
    _editPenalty = d.override != null;
  }

  void _unbind() {
    for (final c in [..._num.values, ..._notes.values, _feedback, _penalty, _reason]) {
      c.dispose();
    }
    _num.clear();
    _notes.clear();
  }

  @override
  void didUpdateWidget(PrjRubricPanel old) {
    super.didUpdateWidget(old);
    if (!identical(old.draft, widget.draft)) {
      _unbind();
      _bind();
    }
  }

  @override
  void dispose() {
    _unbind();
    super.dispose();
  }

  TextEditingController _ctl(String key, int? student) {
    final id = '${student ?? 0}:$key';
    return _num.putIfAbsent(id, () => TextEditingController(text: prjNum(d.scoreOf(key, student: student))));
  }

  void _changed() {
    widget.onChanged?.call();
    setState(() {});
  }

  void _set(String key, double v, {int? student, bool fromSlider = false}) {
    d.setScore(key, v, student: student);
    if (fromSlider) _ctl(key, d.same ? null : student).text = prjNum(d.scoreOf(key, student: student));
    _changed();
  }

  void _toggleSame(bool v) {
    d.setSame(v);
    // the member fields show the copied scores (a field already typed in keeps its own text: the draft kept it too)
    for (final m in d.members) {
      for (final k in d.keys) {
        final c = _num['${m.id}:${k.key}'];
        if (c != null) c.text = prjNum(d.scoreOf(k.key, student: m.id));
      }
    }
    _changed();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = widget.rubric;
    final late = widget.lateDays > 0;
    final pct = r.latePolicy == PrjLatePolicy.penalty ? r.latePenaltyPct : null;
    final enabled = widget.canGrade && !widget.saving;
    final children = <Widget>[
      if (!widget.canGrade)
        AppBanner(icon: Icons.hourglass_empty_rounded, text: t('الفريق للحين ما سلّم: التقييم بعد أول تسليم', 'The team has not submitted yet: grading starts after the first submission')),
      if (widget.published) ...[
        AppSpace.gapXs,
        AppBanner(
          icon: Icons.visibility_outlined,
          color: c.textMedium,
          text: t('الدرجة منشورة: أي حفظ يغيّر ما يراه الطلاب', 'The grade is published: saving changes what the students see'),
        ),
      ],
      if (d.group) ...[
        AppSwitchTile(
          key: const ValueKey('prj.grade.same'),
          title: t('درجة واحدة للفريق كله', 'One grade for the whole team'),
          subtitle: d.same
              ? t('تُنسخ الدرجة إلى كل أعضاء الفريق', 'The grade is copied to every member')
              : t('درجة لكل طالب، تبدأ من درجة الفريق', 'A grade per student, starting from the team\'s'),
          value: d.same,
          onChanged: enabled ? _toggleSame : null,
        ),
        AppSpace.gapXs,
      ],
      if (d.same) ...[
        for (final k in d.keys) _CriterionRow(
          gradeKey: k,
          value: d.scoreOf(k.key),
          controller: _ctl(k.key, null),
          enabled: enabled,
          onSlider: (v) => _set(k.key, v, fromSlider: true),
          onTyped: (v) => _set(k.key, v),
        ),
      ] else
        for (final m in d.members) _MemberGrid(
          member: m,
          keys: d.keys,
          draft: d,
          enabled: enabled,
          controller: (k) => _ctl(k, m.id),
          onTyped: (k, v) => _set(k, v, student: m.id),
        ),
      AppSpace.gapSm,
      _Total(draft: d, pct: pct, lateDays: widget.lateDays),
      if (late) ...[
        AppSpace.gapSm,
        _LateLine(
          lateDays: widget.lateDays,
          policy: r.latePolicy,
          pct: pct,
          penalty: d.penaltyOf(pct: pct, lateDays: widget.lateDays),
          editing: _editPenalty,
          enabled: enabled && r.latePolicy == PrjLatePolicy.penalty,
          penaltyField: _penalty,
          reasonField: _reason,
          missingReason: d.needsReason,
          onEdit: () => setState(() => _editPenalty = true),
          onReset: () {
            _penalty.clear();
            _reason.clear();
            d.setOverride(null);
            _editPenalty = false;
            _changed();
          },
          onPenalty: (v) {
            d.setOverride(v?.toDouble(), reason: _reason.text);
            _changed();
          },
          onReason: (s) {
            if (d.override != null) d.setOverride(d.override, reason: s);
            _changed();
          },
        ),
      ],
      AppSpace.gapMd,
      AppField(
        key: const ValueKey('prj.grade.feedback'),
        controller: _feedback,
        label: t('ملاحظات للفريق', 'Feedback for the team'),
        hint: t('الطلاب يشوفونها مع الدرجة بعد ما تنتشر', 'The students see it with the grade once published'),
        maxLines: 4,
        enabled: enabled,
        onChanged: (s) {
          d.setFeedback(s);
          widget.onChanged?.call();
        },
      ),
      AppSpace.gapSm,
      for (final m in d.members) Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.xs),
        child: AppField(
          key: ValueKey('prj.grade.note.${m.id}'),
          controller: _notes.putIfAbsent(m.id, () => TextEditingController(text: d.notes[m.id] ?? '')),
          label: d.group ? t('ملاحظة خاصة — ${m.name}', 'Private note — ${m.name}') : t('ملاحظة خاصة', 'Private note'),
          helper: t('للمعلمين بس، الطالب ما يشوفها', 'Staff only: the student never sees it'),
          maxLines: 2,
          enabled: enabled,
          onChanged: (s) {
            d.setNote(m.id, s);
            widget.onChanged?.call();
          },
        ),
      ),
      AppSpace.gapSm,
      _Actions(
        canGrade: widget.canGrade,
        dirty: d.dirty,
        graded: widget.graded,
        published: widget.published,
        busy: widget.saving,
        blocked: d.needsReason,
        onSave: widget.onSave,
        onReturn: widget.onReturn,
        onPublish: widget.onPublish,
      ),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: children);
  }
}

/// One criterion with a slider and a stepper (the team's score).
class _CriterionRow extends StatelessWidget {
  const _CriterionRow({
    required this.gradeKey,
    required this.value,
    required this.controller,
    required this.enabled,
    required this.onSlider,
    required this.onTyped,
  });

  final PrjGradeKey gradeKey;
  final double value;
  final TextEditingController controller;
  final bool enabled;
  final ValueChanged<double> onSlider;
  final ValueChanged<double> onTyped;

  @override
  Widget build(BuildContext context) {
    final k = gradeKey;
    final steps = (k.points * 2).round();
    final desc = k.description?.trim() ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(k.title, style: AppType.label(context), maxLines: 2, overflow: TextOverflow.ellipsis)),
          AppSpace.gapXs,
          Text(prjOutOf(value, k.points), style: AppType.meta(context)),
        ]),
        if (desc.isNotEmpty) Text(desc, style: AppType.meta(context), maxLines: 3, overflow: TextOverflow.ellipsis),
        Row(children: [
          Expanded(
            child: Semantics(
              label: k.title,
              child: Slider(
                key: ValueKey('prj.grade.slider.${k.key}'),
                value: value.clamp(0, k.points).toDouble(),
                max: k.points <= 0 ? 1 : k.points,
                divisions: steps > 0 && steps <= 200 ? steps : null,
                label: prjNum(value),
                onChanged: enabled && k.points > 0 ? onSlider : null,
              ),
            ),
          ),
          SizedBox(
            width: _kScoreField,
            child: AppNumberField(
              key: ValueKey('prj.grade.score.${k.key}'),
              controller: controller,
              min: 0,
              max: k.points,
              step: 0.5,
              decimals: 2,
              enabled: enabled,
              onChanged: (v) {
                if (v != null) onTyped(v.toDouble());
              },
            ),
          ),
        ]),
      ]),
    );
  }
}

/// One member's own scores (the switch is off).
class _MemberGrid extends StatelessWidget {
  const _MemberGrid({
    required this.member,
    required this.keys,
    required this.draft,
    required this.enabled,
    required this.controller,
    required this.onTyped,
  });

  final PrjMember member;
  final List<PrjGradeKey> keys;
  final PrjGradeDraft draft;
  final bool enabled;
  final TextEditingController Function(String key) controller;
  final void Function(String key, double v) onTyped;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.sm),
        child: AppCard(
          key: ValueKey('prj.grade.member.${member.id}'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              AppAvatar(name: member.name, url: member.avatar, size: AppIconSize.xl),
              AppSpace.gapXs,
              Expanded(child: Text(member.name, style: AppType.label(context), maxLines: 1, overflow: TextOverflow.ellipsis)),
              AppSpace.gapXs,
              Text(prjOutOf(draft.subtotal(student: member.id), draft.maxPoints), style: AppType.label(context)),
            ]),
            AppSpace.gapXs,
            for (final k in keys) Padding(
              padding: const EdgeInsets.only(top: AppSpace.xxs),
              child: Row(children: [
                Expanded(
                  child: Text('${k.title} (${prjNum(k.points)})', style: AppType.meta(context), maxLines: 2, overflow: TextOverflow.ellipsis),
                ),
                AppSpace.gapXs,
                SizedBox(
                  width: _kScoreField,
                  child: AppNumberField(
                    key: ValueKey('prj.grade.score.${member.id}.${k.key}'),
                    controller: controller(k.key),
                    min: 0,
                    max: k.points,
                    step: 0.5,
                    decimals: 2,
                    enabled: enabled,
                    onChanged: (v) {
                      if (v != null) onTyped(k.key, v.toDouble());
                    },
                  ),
                ),
              ]),
            ),
          ]),
        ),
      );
}

/// The total in the figure role (the team's, or each member's final when the grades differ).
class _Total extends StatelessWidget {
  const _Total({required this.draft, required this.pct, required this.lateDays});
  final PrjGradeDraft draft;
  final double? pct;
  final int lateDays;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = draft;
    final Widget value;
    if (d.same) {
      value = Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Text(prjNum(d.finalOf(pct: pct, lateDays: lateDays)), key: const ValueKey('prj.grade.total'), style: AppType.figure(context)),
        AppSpace.gapXs,
        Flexible(child: Text(t('من ${prjNum(d.maxPoints)}', 'of ${prjNum(d.maxPoints)}'), style: AppType.meta(context))),
      ]);
    } else {
      value = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (final m in d.members) Row(children: [
          Expanded(child: Text(m.name, style: AppType.row(context), maxLines: 1, overflow: TextOverflow.ellipsis)),
          Text(prjOutOf(d.finalOf(student: m.id, pct: pct, lateDays: lateDays), d.maxPoints), style: AppType.label(context)),
        ]),
      ]);
    }
    return DecoratedBox(
      decoration: BoxDecoration(color: c.cardBg2, borderRadius: AppRadius.cardAll),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(t('الدرجة النهائية', 'Final grade'), style: AppType.meta(context)),
          value,
        ]),
      ),
    );
  }
}

/// «متأخر يومين — خصم ٢» with «عدّل الخصم» (a value and the reason the server requires).
class _LateLine extends StatelessWidget {
  const _LateLine({
    required this.lateDays,
    required this.policy,
    required this.pct,
    required this.penalty,
    required this.editing,
    required this.enabled,
    required this.penaltyField,
    required this.reasonField,
    required this.missingReason,
    required this.onEdit,
    required this.onReset,
    required this.onPenalty,
    required this.onReason,
  });

  final int lateDays;
  final PrjLatePolicy policy;
  final double? pct;
  final double penalty;
  final bool editing;
  final bool enabled;
  final TextEditingController penaltyField;
  final TextEditingController reasonField;
  final bool missingReason;
  final VoidCallback onEdit;
  final VoidCallback onReset;
  final ValueChanged<num?> onPenalty;
  final ValueChanged<String> onReason;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final late = prjLateDaysLabel(lateDays);
    final line = policy == PrjLatePolicy.penalty
        ? t('$late — خصم ${prjNum(penalty)}${pct == null ? '' : ' (${prjNum(pct!)}٪ لكل يوم)'}',
            '$late — penalty ${prjNum(penalty)}${pct == null ? '' : ' (${prjNum(pct!)}% a day)'}')
        : t('$late — بدون خصم', '$late — no penalty');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppBanner(
        icon: Icons.schedule_rounded,
        color: c.accent,
        text: line,
        action: enabled && !editing
            ? AppButton.ghost(key: const ValueKey('prj.grade.penalty.edit'), label: t('عدّل الخصم', 'Change'), size: AppButtonSize.sm, onPressed: onEdit)
            : null,
      ),
      if (editing && enabled) ...[
        AppSpace.gapXs,
        AppNumberField.plain(
          key: const ValueKey('prj.grade.penalty'),
          controller: penaltyField,
          label: t('الخصم', 'Penalty'),
          min: 0,
          decimals: 2,
          onChanged: onPenalty,
        ),
        AppSpace.gapXs,
        AppField(
          key: const ValueKey('prj.grade.penalty.reason'),
          controller: reasonField,
          label: t('سبب التعديل', 'Reason'),
          required: true,
          errorText: missingReason ? t('اذكر سبب تعديل الخصم', 'Give a reason for the change') : null,
          onChanged: onReason,
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.ghost(
            key: const ValueKey('prj.grade.penalty.reset'),
            label: t('ارجع إلى الخصم التلقائي', 'Back to the automatic penalty'),
            size: AppButtonSize.sm,
            onPressed: onReset,
          ),
        ),
      ],
    ]);
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.canGrade,
    required this.dirty,
    required this.graded,
    required this.published,
    required this.busy,
    required this.blocked,
    this.onSave,
    this.onReturn,
    this.onPublish,
  });

  final bool canGrade;
  final bool dirty;
  final bool graded;
  final bool published;
  final bool busy;
  final bool blocked;
  final AppAsyncCallback? onSave;
  final AppAsyncCallback? onReturn;
  final AppAsyncCallback? onPublish;

  @override
  Widget build(BuildContext context) {
    final save = AppButton.primary(
      key: const ValueKey('prj.grade.save'),
      label: t('احفظ', 'Save'),
      icon: Icons.check_rounded,
      busy: busy,
      expand: true,
      onPressed: canGrade && (dirty || !graded) && !blocked ? onSave : null,
    );
    final publish = AppButton.tonal(
      key: const ValueKey('prj.grade.publish'),
      label: published && !dirty ? t('منشورة', 'Published') : t('انشر الدرجة', 'Publish the grade'),
      icon: Icons.campaign_outlined,
      expand: true,
      onPressed: canGrade && (graded || dirty) && !(published && !dirty) && !blocked ? onPublish : null,
    );
    final back = AppButton.secondary(
      key: const ValueKey('prj.grade.return'),
      label: t('أعِد للتعديل', 'Send back'),
      icon: Icons.undo_rounded,
      expand: true,
      onPressed: canGrade ? onReturn : null,
    );
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < AppWidth.control) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          save,
          AppSpace.gapXs,
          publish,
          AppSpace.gapXs,
          back,
        ]);
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [Expanded(child: save), AppSpace.gapXs, Expanded(child: publish)]),
        AppSpace.gapXs,
        back,
      ]);
    });
  }
}
