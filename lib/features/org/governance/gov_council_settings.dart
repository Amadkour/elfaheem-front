// lib/features/org/governance/gov_council_settings.dart — a council's settings: the regular session (day of month,
// time, cut-off, voting deadline), the tally rules (quorum, tie, abstentions, non-voters), holidays, the chair,
// the timezone and the head's pre-processing rules (auto agenda). ONE object, saved whole with
// `PUT …/councils/{cid}/settings` (spec §5, D-057).
//
//   GovCouncilSettingsForm   presentational (plain values + callbacks) — tested by the layout harness
//   VoteRulePreview          the tally rules applied live to an editable sample (VoteTally.compute)
//   GovCouncilSettingsPage   the thin network page around the form
library;

import '../org_page_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/context_switcher.dart' show ContextExitButton;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import '../../admin/admin_common.dart' show asInt, asMap, t;
import '../org_page_header.dart' show OrgPushedPage, orgUsesDashboardHeader;
import '../org_v3.dart' show orgCall, orgDay, orgErrorText;
import 'gov_api.dart';
import 'gov_council_s2.dart';
import 'gov_council_ui.dart';
import 'gov_models.dart';

/// Which part of the settings a form shows: the session & tally rules, the head's auto-agenda rules, or both.
enum GovSettingsSection { all, session, rules }

String tieRuleHelp(String v) => switch (v) {
      'chair' => t('عند تساوي الأصوات يحسم صوت رئيس المجلس؛ إن لم يصوّت فالبند مرفوض.', "On a tie the chair's own vote decides; a chair who did not vote means rejected."),
      'postpone' => t('عند تساوي الأصوات يؤجَّل البند إلى الجلسة الدورية التالية.', 'On a tie the item is postponed to the next regular session.'),
      _ => t('عند تساوي الأصوات يُعدّ البند مرفوضاً.', 'On a tie the item counts as rejected.'),
    };

String holidayRuleHelp(String v) => v == 'next_week'
    ? t('إذا صادف موعد الجلسة عطلة تُعقد بعد أسبوع.', 'A session that falls on a holiday is held a week later.')
    : t('إذا صادف موعد الجلسة عطلة تُعقد في اليوم التالي.', 'A session that falls on a holiday is held the next day.');

class GovCouncilSettingsForm extends StatefulWidget {
  const GovCouncilSettingsForm({
    super.key,
    required this.settings,
    required this.onSave,
    this.members = const {},
    this.categories = const {},
    this.section = GovSettingsSection.all,
    this.busy = false,
    this.canEdit = true,
    this.headName,
    this.canChangeChair = true,
  });

  final CouncilSettings settings;
  final void Function(CouncilSettings) onSave;

  /// Chair candidates: user id → name (the council entity's team).
  final Map<int, String> members;

  /// Category id → name of the parent department (the auto-agenda rules).
  final Map<int, String> categories;
  final GovSettingsSection section;
  final bool busy, canEdit;

  /// The entity head — the chair when none is chosen.
  final String? headName;

  /// Changing the chair needs the roster right (`can.roster`, D-965): the secretary sends it back unchanged.
  final bool canChangeChair;

  @override
  State<GovCouncilSettingsForm> createState() => _GovCouncilSettingsFormState();
}

class _GovCouncilSettingsFormState extends State<GovCouncilSettingsForm> {
  late CouncilSettings _s = widget.settings.copy();
  late final _cutoff = TextEditingController(text: '${_s.cutoffDays}');
  late final _deadline = TextEditingController(text: '${_s.votingDeadlineHours}');
  late final _tz = TextEditingController(text: _s.timezone ?? '');

  bool get _session => widget.section != GovSettingsSection.rules;
  bool get _rules => widget.section != GovSettingsSection.session;

  @override
  void didUpdateWidget(covariant GovCouncilSettingsForm old) {
    super.didUpdateWidget(old);
    if (!identical(old.settings, widget.settings)) {
      _s = widget.settings.copy();
      _cutoff.text = '${_s.cutoffDays}';
      _deadline.text = '${_s.votingDeadlineHours}';
      _tz.text = _s.timezone ?? '';
    }
  }

  @override
  void dispose() {
    _cutoff.dispose();
    _deadline.dispose();
    _tz.dispose();
    super.dispose();
  }

  void _set(VoidCallback fn) {
    if (!widget.canEdit) return;
    setState(fn);
  }

  Future<void> _pickTime() async {
    final p = _s.sessionTime.split(':');
    final tm = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: int.tryParse(p[0]) ?? 10, minute: p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0),
    );
    if (tm == null || !mounted) return;
    _set(() => _s.sessionTime = '${tm.hour.toString().padLeft(2, '0')}:${tm.minute.toString().padLeft(2, '0')}');
  }

  Future<void> _addHoliday() async {
    final d = await showDatePicker(context: context, firstDate: DateTime.now().subtract(const Duration(days: 1)), lastDate: DateTime(2100), initialDate: DateTime.now());
    if (d == null || !mounted) return;
    final day = orgDay(DateTime.utc(d.year, d.month, d.day));
    _set(() => _s.holidays = {..._s.holidays, day}.toList()..sort());
  }

  CouncilSettings _collect() {
    _s.cutoffDays = (int.tryParse(_cutoff.text.trim()) ?? _s.cutoffDays).clamp(0, 30);
    _s.votingDeadlineHours = (int.tryParse(_deadline.text.trim()) ?? _s.votingDeadlineHours).clamp(1, 24 * 30);
    final tz = _tz.text.trim();
    _s.timezone = tz.isEmpty ? null : tz;
    return _s.copy();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (_session) ...[
        _Block(
          title: t('الجلسة الدورية', 'Regular session'),
          icon: Icons.event_repeat_rounded,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AppDropdown<int>(
              value: _s.sessionDay ?? 0,
              decoration: InputDecoration(labelText: t('يوم الجلسة في الشهر', 'Session day of the month')),
              items: [
                DropdownMenuItem(value: 0, child: Text(t('بدون جلسة دورية', 'No regular session'))),
                for (var d = 1; d <= 28; d++) DropdownMenuItem(value: d, child: Text(t('يوم $d من كل شهر', 'Day $d of every month'))),
              ],
              onChanged: widget.canEdit ? (v) => _set(() => _s.sessionDay = (v ?? 0) == 0 ? null : v) : null,
            ),
            const SizedBox(height: AppSpace.sm),
            _TapField(
              label: t('وقت الجلسة', 'Session time'),
              value: AppTime.clock(_s.sessionTime),
              icon: Icons.schedule_rounded,
              onTap: widget.canEdit ? _pickTime : null,
            ),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: OrgNumberField(controller: _cutoff, label: t('إقفال الجدول قبل (أيام)', 'Agenda cut-off (days before)'), gap: false)),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: OrgNumberField(controller: _deadline, label: t('مهلة التصويت (ساعات)', 'Voting deadline (hours)'), gap: false)),
            ]),
            Text(
              t('يُجمَّع جدول الأعمال قبل الجلسة بأيام الإقفال، ويُفتح التصويت في موعد الجلسة ويُغلق بعد المهلة تلقائياً.',
                  'The agenda is compiled the cut-off days before the session; voting opens at the session time and closes by itself after the deadline.'),
              style: AppType.meta(context).copyWith(color: c.textMedium),
            ),
            if (_s.sessionDay != null) ...[
              const SizedBox(height: AppSpace.xs),
              AppBanner(
                icon: Icons.event_available_rounded,
                text: t('الجلسة الدورية القادمة: ${govWhen(nextRegularDate(_s.sessionDay!, _s.sessionTime))}', 'Next regular session: ${govWhen(nextRegularDate(_s.sessionDay!, _s.sessionTime))}'),
              ),
            ],
          ]),
        ),
        _Block(
          title: t('طريقة الانعقاد', 'Meeting'),
          icon: Icons.meeting_room_rounded,
          child: GovMeetingStep(
            key: ValueKey('meeting.${identityHashCode(widget.settings)}'),
            mode: _s.meetingMode,
            location: _s.meetingLocation,
            link: _s.meetingLink,
            enabled: widget.canEdit,
            onChanged: (mode, location, link) {
              if (!widget.canEdit) return;
              final modeChanged = mode != _s.meetingMode;
              _s
                ..meetingMode = mode
                ..meetingLocation = location
                ..meetingLink = link;
              if (modeChanged) setState(() {});
            },
          ),
        ),
        _Block(
          title: t('قواعد الاحتساب', 'Tally rules'),
          icon: Icons.rule_rounded,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('النصاب: ${_s.quorumPct}% من الأعضاء', 'Quorum: ${_s.quorumPct}% of the members'), style: AppType.bodyStrong(context)),
            Slider(
              value: _s.quorumPct.toDouble(),
              min: 0,
              max: 100,
              divisions: 20,
              label: '${_s.quorumPct}%',
              onChanged: widget.canEdit ? (v) => _set(() => _s.quorumPct = v.round()) : null,
            ),
            Text(t('إن صوّت أقل من النصاب لا يُحتسب البند ويُرحَّل إلى الجلسة التالية.', 'When fewer than the quorum vote, the item is not counted and carries to the next session.'),
                style: AppType.meta(context).copyWith(color: c.textMedium)),
            const SizedBox(height: AppSpace.sm),
            _Choice(
              label: t('الأغلبية المطلوبة للموافقة', 'Majority needed to approve'),
              options: {
                '': t('أغلبية بسيطة', 'Simple majority'),
                '60': t('60٪', '60%'),
                '67': t('الثلثان', 'Two thirds'),
                '75': t('ثلاثة أرباع', 'Three quarters'),
              },
              value: _s.majorityPct == null ? '' : (const ['60', '67', '75'].contains('${_s.majorityPct}') ? '${_s.majorityPct}' : ''),
              help: _s.majorityPct == null
                  ? t('يُعتمد البند إذا زاد الموافقون على الرافضين.', 'Approved when approvals outnumber rejections.')
                  : t('يُعتمد البند إذا زاد الموافقون على الرافضين وبلغت نسبتهم ${_s.majorityPct}٪ على الأقل، وإلا يُرفض.',
                      'Approved when approvals outnumber rejections AND reach ${_s.majorityPct}%; otherwise rejected.'),
              onChanged: widget.canEdit ? (v) => _set(() => _s.majorityPct = v.isEmpty ? null : int.parse(v)) : null,
            ),
            const SizedBox(height: AppSpace.sm),
            _Choice(
              label: t('عند التعادل', 'On a tie'),
              options: {for (final r in tieRules) r: tieRuleLabel(r)},
              value: _s.tieRule,
              help: tieRuleHelp(_s.tieRule),
              onChanged: widget.canEdit ? (v) => _set(() => _s.tieRule = v) : null,
            ),
            AppSwitchTile(
              title: t('الامتناع يُحتسب في المقام', 'Abstentions count in the denominator'),
              subtitle: t('النسبة = الموافقون ÷ (موافق + رافض + ممتنع)', 'Percentage = approve ÷ (approve + reject + abstain)'),
              value: _s.abstainCounts,
              onChanged: widget.canEdit ? (v) => _set(() => _s.abstainCounts = v) : null,
            ),
            AppSwitchTile(
              title: t('من لم يصوّت يُعدّ ممتنعاً', 'Non-voters count as abstaining'),
              subtitle: _s.noVoteRule == 'abstain' ? noVoteRuleLabel('abstain') : noVoteRuleLabel('ignore'),
              value: _s.noVoteRule == 'abstain',
              onChanged: widget.canEdit ? (v) => _set(() => _s.noVoteRule = v ? 'abstain' : 'ignore') : null,
            ),
            const SizedBox(height: AppSpace.xs),
            VoteRulePreview(settings: _s),
          ]),
        ),
        _Block(
          title: t('العطلات', 'Holidays'),
          icon: Icons.beach_access_rounded,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              for (final h in _s.holidays)
                InputChip(
                  label: Text(h, textDirection: TextDirection.ltr, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600, color: context.colors.textDark)),
                  onDeleted: widget.canEdit ? () => _set(() => _s.holidays = [..._s.holidays]..remove(h)) : null,
                ),
              ActionChip(
                avatar: const Icon(Icons.add_rounded, size: AppIconSize.md),
                label: Text(t('إضافة تاريخ', 'Add a date'), style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600, color: context.colors.textDark)),
                onPressed: widget.canEdit ? _addHoliday : null,
              ),
            ]),
            if (_s.holidays.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.xs),
                child: Text(t('لا عطلات مسجّلة', 'No holidays yet'), style: AppType.meta(context).copyWith(color: c.textMedium)),
              ),
            const SizedBox(height: AppSpace.sm),
            _Choice(
              label: t('إذا صادفت الجلسة عطلة', 'When the session falls on a holiday'),
              options: {for (final r in holidayRules) r: holidayRuleLabel(r)},
              value: _s.holidayRule,
              help: holidayRuleHelp(_s.holidayRule),
              onChanged: widget.canEdit ? (v) => _set(() => _s.holidayRule = v) : null,
            ),
          ]),
        ),
        _Block(
          title: t('الرئاسة والمنطقة الزمنية', 'Chair and timezone'),
          icon: Icons.person_pin_rounded,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AppDropdown<int>(
              value: _s.chairUserId ?? 0,
              decoration: InputDecoration(labelText: t('رئيس المجلس', 'Council chair')),
              items: [
                DropdownMenuItem(value: 0, child: Text(widget.headName == null || widget.headName!.isEmpty ? t('رئيس الجهة', 'The entity head') : t('رئيس الجهة (${widget.headName})', 'The entity head (${widget.headName})'))),
                for (final e in widget.members.entries)
                  if (e.key != 0) DropdownMenuItem(value: e.key, child: Text(e.value)),
                if (_s.chairUserId != null && _s.chairUserId != 0 && !widget.members.containsKey(_s.chairUserId))
                  DropdownMenuItem(value: _s.chairUserId, child: Text(t('العضو #${_s.chairUserId}', 'Member #${_s.chairUserId}'))),
              ],
              onChanged: widget.canEdit && widget.canChangeChair ? (v) => _set(() => _s.chairUserId = (v ?? 0) == 0 ? null : v) : null,
            ),
            const SizedBox(height: AppSpace.sm),
            AppField(controller: _tz, label: t('المنطقة الزمنية', 'Timezone'), hint: t('فارغ = منطقة المؤسسة، مثل Africa/Cairo', 'Empty = the organization zone, e.g. Africa/Cairo'), ltr: true),
          ]),
        ),
      ],
      if (_rules)
        _Block(
          title: t('المعالجة المسبقة لرئيس القسم', "The head's pre-processing"),
          icon: Icons.auto_awesome_rounded,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AppSwitchTile(
              title: t('جدول الأعمال التلقائي', 'Automatic agenda'),
              subtitle: t('تُنشأ الجلسة الدورية ويُجمَّع جدولها ويُفتح التصويت ويُغلق تلقائياً', 'The regular session is created, its agenda compiled, voting opened and closed by itself'),
              value: _s.autoAgenda,
              onChanged: widget.canEdit ? (v) => _set(() => _s.autoAgenda = v) : null,
            ),
            const SizedBox(height: AppSpace.xs),
            AppBanner(
              icon: Icons.alt_route_rounded,
              text: t('المعاملات من هذه الأنواع أو التصنيفات التي تصل إلى القسم تُحال إلى المجلس للتصويت تلقائياً دون انتظار رئيس القسم.',
                  'Items of these types or categories that arrive at the department are routed to the council for a vote automatically, without waiting for the head.'),
            ),
            const SizedBox(height: AppSpace.sm),
            Text(t('الأنواع', 'Types'), style: AppType.label(context).copyWith(color: c.textLight)),
            const SizedBox(height: AppSpace.xs),
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              for (final ty in itemTypes)
                FilterChip(
                  label: Text(itemTypeLabel(ty), style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600, color: context.colors.textDark)),
                  selected: _s.autoAgendaTypes.contains(ty),
                  onSelected: widget.canEdit
                      ? (on) => _set(() => _s.autoAgendaTypes = on ? [..._s.autoAgendaTypes, ty] : ([..._s.autoAgendaTypes]..remove(ty)))
                      : null,
                ),
            ]),
            const SizedBox(height: AppSpace.sm),
            Text(t('التصنيفات', 'Categories'), style: AppType.label(context).copyWith(color: c.textLight)),
            const SizedBox(height: AppSpace.xs),
            if (widget.categories.isEmpty)
              Text(t('لا تصنيفات في القسم بعد — كل التصنيفات مشمولة', 'The department has no categories yet — every category is included'), style: AppType.meta(context).copyWith(color: c.textMedium))
            else
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                for (final e in widget.categories.entries)
                  FilterChip(
                    label: Text(e.value, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600, color: context.colors.textDark)),
                    selected: _s.autoAgendaCategoryIds.contains(e.key),
                    onSelected: widget.canEdit
                        ? (on) => _set(() => _s.autoAgendaCategoryIds = on ? [..._s.autoAgendaCategoryIds, e.key] : ([..._s.autoAgendaCategoryIds]..remove(e.key)))
                        : null,
                  ),
              ]),
            const SizedBox(height: AppSpace.xxs),
            Text(t('قائمة فارغة = لا قيد على هذا المحور', 'An empty list = no restriction on that axis'), style: AppType.meta(context).copyWith(color: c.textLight)),
          ]),
        ),
      if (widget.canEdit)
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.md, AppSpace.lg),
          child: AppPrimaryButton(
            label: t('حفظ الإعدادات', 'Save settings'),
            icon: Icons.save_rounded,
            busy: widget.busy,
            onPressed: widget.busy ? null : () => widget.onSave(_collect()),
          ),
        ),
    ]);
  }
}

/// A titled card of the form.
class _Block extends StatelessWidget {
  const _Block({required this.title, required this.icon, required this.child});
  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.xs),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, size: AppIconSize.md, color: c.primary),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(title, style: AppType.section(context))),
          ]),
          const SizedBox(height: AppSpace.sm),
          child,
        ]),
      ),
    );
  }
}

/// Field-looking row that opens a picker on tap.
class _TapField extends StatelessWidget {
  const _TapField({required this.label, required this.value, required this.icon, this.onTap});
  final String label, value;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.control),
        onTap: onTap,
        child: InputDecorator(
          isEmpty: value.isEmpty,
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: Icon(icon, color: c.textLight),
            suffixIcon: Icon(Icons.edit_rounded, color: c.textLight, size: AppIconSize.md),
            enabled: onTap != null,
          ),
          child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
        ),
      ),
    );
  }
}

/// One-of-N chips with an explanation of the chosen option under them.
class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.options, required this.value, required this.onChanged, this.help});
  final String label, value;
  final Map<String, String> options;
  final ValueChanged<String>? onChanged;
  final String? help;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: AppType.label(context).copyWith(color: c.textLight)),
        const SizedBox(height: AppSpace.xs),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final e in options.entries)
            AppChoiceChip(label: e.value, selected: e.key == value, onTap: () => onChanged?.call(e.key)),
        ]),
        if (help != null) ...[
          const SizedBox(height: AppSpace.xs),
          Text(help!, style: AppType.meta(context).copyWith(color: c.textMedium)),
        ],
      ]),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Rule preview
// ═════════════════════════════════════════════════════════════════════════════

/// The tally rules on an editable sample: eligible · approve · reject · abstain (+ the chair's vote for the chair
/// tie rule) → quorum, percentage and outcome, exactly as the server will count (VoteTally.compute).
class VoteRulePreview extends StatefulWidget {
  const VoteRulePreview({super.key, required this.settings, this.eligible = 9, this.approve = 4, this.reject = 3, this.abstain = 1});
  final CouncilSettings settings;
  final int eligible, approve, reject, abstain;

  @override
  State<VoteRulePreview> createState() => _VoteRulePreviewState();
}

class _VoteRulePreviewState extends State<VoteRulePreview> {
  late int _eligible = widget.eligible, _approve = widget.approve, _reject = widget.reject, _abstain = widget.abstain;
  String? _chair;

  int get _voted => _approve + _reject + _abstain;

  Widget _stepper(String label, int value, ValueChanged<int> set, {int min = 0, int? max, Color? color}) {
    final c = context.colors;
    return Row(children: [
      Expanded(child: Text(label, style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: color))),
      IconButton(tooltip: t('تقليل', 'Decrease'), 
        visualDensity: VisualDensity.compact,
        onPressed: value > min ? () => set(value - 1) : null,
        icon: const Icon(Icons.remove_circle_outline_rounded, size: AppIconSize.md),
      ),
      SizedBox(width: 26, child: Text('$value', textAlign: TextAlign.center, style: AppType.bodyStrong(context).copyWith(color: c.textDark))),
      IconButton(tooltip: t('زيادة', 'Increase'), 
        visualDensity: VisualDensity.compact,
        onPressed: max == null || value < max ? () => set(value + 1) : null,
        icon: const Icon(Icons.add_circle_outline_rounded, size: AppIconSize.md),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = widget.settings;
    final tally = VoteTally.compute(approve: _approve, reject: _reject, abstain: _abstain, eligible: _eligible, s: s, chairVote: _chair);
    final col = agendaStatusColor(context, tally.outcome);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: c.primaryWash,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: c.primary.withValues(alpha: 0.18)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.science_rounded, size: AppIconSize.md, color: c.primary),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text(t('معاينة القواعد', 'Rule preview'), style: AppType.bodyStrong(context))),
        ]),
        Text(t('جرّب عيّنة لترى ما ستكون عليه النتيجة بهذه القواعد', 'Try a sample to see what these rules produce'), style: AppType.meta(context).copyWith(color: c.textMedium)),
        const SizedBox(height: AppSpace.xs),
        _stepper(t('الأعضاء المؤهلون', 'Eligible members'), _eligible, (v) => setState(() {
              _eligible = v;
              if (_voted > v) {
                _abstain = (v - _approve - _reject).clamp(0, v);
                if (_approve + _reject > v) _reject = (v - _approve).clamp(0, v);
                if (_approve > v) _approve = v;
              }
            }), min: 1),
        _stepper(voteLabel('approve'), _approve, (v) => setState(() => _approve = v), max: _eligible - _reject - _abstain, color: c.success),
        _stepper(voteLabel('reject'), _reject, (v) => setState(() => _reject = v), max: _eligible - _approve - _abstain, color: c.danger),
        _stepper(voteLabel('abstain'), _abstain, (v) => setState(() => _abstain = v), max: _eligible - _approve - _reject, color: c.textMedium),
        if (s.tieRule == 'chair') ...[
          const SizedBox(height: AppSpace.xs),
          Text(t('صوت الرئيس (في العيّنة)', "The chair's vote (in the sample)"), style: AppType.meta(context).copyWith(color: c.textLight)),
          const SizedBox(height: AppSpace.xxs),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            AppChoiceChip(label: t('لم يصوّت', 'Did not vote'), selected: _chair == null, onTap: () => setState(() => _chair = null)),
            AppChoiceChip(label: voteLabel('approve'), selected: _chair == 'approve', onTap: () => setState(() => _chair = 'approve')),
            AppChoiceChip(label: voteLabel('reject'), selected: _chair == 'reject', onTap: () => setState(() => _chair = 'reject')),
          ]),
        ],
        const SizedBox(height: AppSpace.sm),
        Divider(color: c.divider, height: 1),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          AppBadgePill(voteOutcomeLabel(tally.outcome), color: col, icon: tally.quorumMet ? Icons.gavel_rounded : Icons.hourglass_empty_rounded),
          AppBadgePill(
            tally.quorumMet ? t('النصاب مكتمل: $_voted من ${tally.needed}', 'Quorum met: $_voted of ${tally.needed}') : t('النصاب غير مكتمل: $_voted من ${tally.needed}', 'No quorum: $_voted of ${tally.needed}'),
            color: tally.quorumMet ? c.success : c.warning,
          ),
          AppBadgePill(t('${tally.approvePct.toStringAsFixed(0)}% موافقة', '${tally.approvePct.toStringAsFixed(0)}% approve'), color: c.primary),
        ]),
        const SizedBox(height: AppSpace.xs),
        AppProgressBar(value: tally.approvePct, color: col),
      ]),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Page
// ═════════════════════════════════════════════════════════════════════════════

/// Loads the council, its team (chair candidates) and the parent department's categories, shows the form and
/// saves the whole object. [orgId] is only needed when no `OrgSession` sits above the page.
class GovCouncilSettingsPage extends StatefulWidget {
  const GovCouncilSettingsPage({super.key, required this.councilId, this.section = GovSettingsSection.all, this.orgId, this.embedded = false});
  final int councilId;
  final GovSettingsSection section;
  final int? orgId;

  /// Inside a tab (no app bar / BasePage of its own).
  final bool embedded;

  @override
  State<GovCouncilSettingsPage> createState() => _GovCouncilSettingsPageState();
}

class _GovCouncilSettingsPageState extends State<GovCouncilSettingsPage> {
  Council? _council;
  CouncilRoster? _roster;
  bool _rosterBusy = false;
  // UX v3: the roster save's error, its field marks and what was sent (the "add as member" fix re-sends it)
  ApiException? _rosterError;
  (Map<int, int>?, int?) _rosterSent = (null, null);
  final _rosterErrors = FieldErrors(
      aliases: const {'secretary_user_id': 'secretary', 'members': 'members', 'member_ids': 'members'},
      codes: const {'secretary_not_member': 'secretary', 'not_staff_member': 'members', 'weight_cap': 'members'});

  @override
  void dispose() {
    _rosterErrors.dispose();
    super.dispose();
  }
  Map<int, String> _members = const {};
  Map<int, String> _categories = const {};
  bool _failed = false, _missing = false, _busy = false;

  int? get _orgId => govOrgId(context, widget.orgId);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final oid = _orgId;
    if (oid == null) {
      setState(() => _failed = true);
      return;
    }
    final api = GovApi(oid);
    final r = await orgCall(() => api.council(widget.councilId), quiet: true);
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _failed = true;
        _missing = r.endpointMissing;
      });
      return;
    }
    final council = r.data as Council;
    final team = await GovTeamApi(oid).team(council.dept.id) ?? const <Map<String, dynamic>>[];
    final rr = await orgCall(() => api.councilMembers(council.id), quiet: true);   // D-965 (an older server: none)
    var cats = const <Category>[];
    if (council.parentDept != null) {
      final cr = await orgCall(() => api.categories(council.parentDept!.id), quiet: true);
      if (cr.ok) cats = (cr.data as List).cast<Category>();
    }
    if (!mounted) return;
    setState(() {
      _council = council;
      _roster = rr.ok ? rr.data as CouncilRoster : null;
      _failed = false;
      _members = {for (final m in team) asInt(asMap(m['user'])['id']): '${asMap(m['user'])['name'] ?? ''}'};
      _categories = {for (final c in cats) c.id: c.name};
    });
  }

  Future<void> _save(CouncilSettings s) async {
    final oid = _orgId;
    if (oid == null) return;
    setState(() => _busy = true);
    final r = await orgCall(() => GovApi(oid).saveCouncilSettings(widget.councilId, s), ok: t('تم حفظ الإعدادات', 'Settings saved'));
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.ok) _load();
  }

  Future<void> _saveRoster(Map<int, int>? weights, int? secretary, {Map<String, dynamic>? body}) async {
    final oid = _orgId, roster = _roster;
    if (oid == null || roster == null) return;
    setState(() {
      _rosterBusy = true;
      _rosterSent = (weights, secretary);
    });
    final r = await orgCall(() => GovApi(oid).saveCouncilMembers(widget.councilId, body ?? rosterBody(weights: weights, secretaryUserId: secretary)), quiet: true);
    if (!mounted) return;
    setState(() {
      _rosterBusy = false;
      _rosterError = null;
      _rosterErrors.clear();
    });
    if (r.ok) {
      showAppNotice(t('تم حفظ الأعضاء والأمين', 'Members and secretary saved'));
      _load();
    } else if (r.code == 'weight_cap') {
      final d = r.detail;
      showAppNotice(weightCapText(roster, d['user_id'] == null ? null : asInt(d['user_id']), capPct: d['cap_pct'] == null ? null : asInt(d['cap_pct'])), error: true);
    } else {
      final e = r.error!;
      final marked = _rosterErrors.take(e, text: orgErrorText(e));
      setState(() => _rosterError = e);
      if (marked) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _rosterErrors.revealFirst());
      } else {
        showAppError(context, e, text: orgErrorText(e));
      }
    }
  }

  /// The `add_member` fix: the secretary joins the members (weight 1) and the roster is saved again.
  void _rosterAddMemberFix() {
    final e = _rosterError, roster = _roster;
    if (e == null || roster == null) return;
    final (weights, secretary) = _rosterSent;
    final uid = rosterFixUserId(asMap(e.detail), secretary);
    if (uid == null) return;
    _saveRoster(weights, secretary, body: rosterAddMemberBody(roster, weights: weights, userId: uid, secretaryUserId: secretary));
  }

  Widget? _rosterErrorBox() {
    final e = _rosterError;
    if (e == null) return null;
    final canFix = rosterCanAddMemberFix(e.code, e.fixAction) && rosterFixUserId(asMap(e.detail), _rosterSent.$2) != null;
    return AppErrorBox(
      error: e,
      text: orgErrorText(e),
      busy: _rosterBusy,
      onFix: canFix ? _rosterAddMemberFix : null,
      fixLabel: t('أضفه عضواً وتابع', 'Add as member and continue'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final council = _council;
    final Widget body;
    if (_missing) {
      body = const GovNeedsServer();
    } else if (council == null) {
      body = _failed
          ? AppEmpty(icon: Icons.error_outline_rounded, title: t('تعذّر التحميل', 'Could not load'), actionLabel: t('إعادة المحاولة', 'Retry'), onAction: _load)
          : const AppListSkeleton(items: 4, withAvatar: false);
    } else {
      final canEdit = council.can['manage'] || govIsOrgAdmin(context);
      body = SingleChildScrollView(
        padding: const EdgeInsets.only(top: AppSpace.xs, bottom: AppSpace.lg),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!canEdit)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.md, AppSpace.xs),
              child: AppBanner(icon: Icons.lock_outline_rounded, text: t('للاطلاع فقط — يعدّل الإعدادات رئيس المجلس أو مدير المؤسسة', 'Read-only — the chair or the organization admin edits these settings')),
            ),
          GovCouncilSettingsForm(
            settings: council.settings ?? CouncilSettings(),
            onSave: _save,
            members: _members,
            categories: _categories,
            section: widget.section,
            busy: _busy,
            canEdit: canEdit,
            headName: council.chair?.name,
            canChangeChair: _roster?.canEdit ?? true,
          ),
          if (_roster != null && widget.section != GovSettingsSection.rules)
            _Block(
              title: t('الأعضاء والأوزان والأمين', 'Members, weights and secretary'),
              icon: Icons.groups_rounded,
              child: CouncilRosterCard(
                  roster: _roster!, busy: _rosterBusy, onSave: (w, s) => _saveRoster(w, s), errors: _rosterErrors, errorBox: _rosterErrorBox()),
            ),
        ]),
      );
    }
    if (widget.embedded) return body;
    // staff of this organization: the dashboard's header (Back · council · "Council settings"); Save stays in the
    // form. Without the organization loaded: the screen's own app bar
    if (orgUsesDashboardHeader(context, _orgId)) {
      return OrgPushedPage(helpPageId: 'org.governance', 
        title: council?.name ?? t('إعدادات المجلس', 'Council settings'),
        subtitle: council == null ? null : t('إعدادات المجلس', 'Council settings'),
        maxWidth: AppWidth.reading.max,
        child: body,
      );
    }
    return BasePage(
      useWebCard: true,
      maxWith: 900,
      appBar: ScreenAppBar(title: council?.name ?? t('إعدادات المجلس', 'Council settings'), actions: const [ContextExitButton()]),
      child: OrgHeroPage(
        title: council?.name ?? t('إعدادات المجلس', 'Council settings'),
        subtitle: council == null ? null : t('إعدادات المجلس', 'Council settings'),
        child: body,
      ),
    );
  }
}
