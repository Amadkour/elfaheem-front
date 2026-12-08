// lib/features/calendar/calendar_meeting.dart — create a meeting, see / answer / manage one, and turn a
// complaint into a meeting. Calls: calendar_api.dart.
//
//   showMeetingForm     quick-add sheet: title · day & time · online/offline · private or with people / departments /
//                       the person responsible / a course group; a live "who is busy then" check before sending;
//                       Repeat (RecurrencePicker, kill switch `calendar.recurring`) → POST …/series (D-1570);
//                       [courseId] → a course's repeating meeting (its students, D-1575)
//   showMeetingSheet    details: time, place, join (online, the live-session room), invitees with their answer;
//                       invitee: accept · decline · propose another time; organizer: accept a proposal, move, cancel
//   showComplaintMeetingSheet   one tap from a complaint: a meeting with its sender (both calendars + notification)
//   startQuickMeeting   "Meet now" (live-rooms-spec §7): POST …/meetings/quick → the pre-join page joins by itself
//   openMeetingRoom     the one way into a meeting's room (detail → PreJoinPage); a 402 live_plan_required offers the
//                       student live-meeting plan and retries once (§8)
//
// Students (a role outside the server's staff list) create online, private meetings only (§8).
library;

import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_share_sheet.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/live/live_lobby_sheets.dart' show showLobbySheet, showShareLinkSheet;
import 'package:flutter_education_app/features/home/student/home_live.dart' show studentMinutes;
import 'package:flutter_education_app/features/live/live_room.dart';
import 'package:flutter_education_app/features/live/room/join_args.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t, asMap, asMapList, asInt;
// [meeting-recording] the latest recording's card + the creator's Record right (docs/backend/live-rooms-spec.md §5)
import 'package:flutter_education_app/features/live/meeting_recording.dart' show MeetingRecording, RecordingQuality;
import 'package:flutter_education_app/features/live/meeting_recording_sheets.dart' show MeetingRecordingStatus, RecordingQualityField;
import 'package:flutter_education_app/features/payments/points/live_plan_sheet.dart' show showLivePlanSheet;
import 'package:flutter_education_app/features/payments/points/points_api.dart';
import 'package:flutter_education_app/features/calendar/calendar_api.dart';
import 'package:flutter_education_app/features/calendar/calendar_models.dart';
import 'package:flutter_education_app/design/app_username.dart';
import 'package:flutter_education_app/design/app_mentions.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_picker.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart';
import 'package:flutter_education_app/features/calendar/recurrence/series_actions.dart';

String _utcIso(DateTime wall) => AppTime.fromZone(wall).toUtc().toIso8601String();

DateTime? _parse(dynamic v) {
  final s = '${v ?? ''}'.trim();
  if (s.isEmpty || s == 'null') return null;
  final z = s.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(s);
  return DateTime.tryParse(z ? s : '${s}Z')?.toUtc();
}

String _range(DateTime s, DateTime e) {
  final sameDay = calDay(AppTime.toZone(s)) == calDay(AppTime.toZone(e));
  return sameDay
      ? '${AppTime.date(s, pattern: 'EEE d MMM')} · ${AppTime.time(s)} – ${AppTime.time(e)}'
      : '${AppTime.dateTime(s)} – ${AppTime.dateTime(e)}';
}

/// A sheet stands outside the page's tree: it keeps the caller's area or role accent.
Widget _scoped(BuildContext caller, Widget child) {
  final role = AppAreaScope.roleOf(caller), area = AppAreaScope.areaOf(caller);
  if (role != null) return AppAreaScope.role(role: role, child: child);
  return area != null ? AppAreaScope(area: area, child: child) : child;
}

/// Day + start/end picker row (wall clock of AppTime's zone).
class CalTimeFields extends StatelessWidget {
  const CalTimeFields({super.key, required this.start, required this.end, required this.onChanged, this.stacked = false});
  final DateTime start, end; // wall

  /// The teacher's form (Tea2Schedule new): the day, From and To one under another, the caption above each field.
  final bool stacked;
  final void Function(DateTime start, DateTime end) onChanged;

  String _clock(DateTime d) => AppTime.clockMinutes(d.hour * 60 + d.minute);

  static const double _rowFrom = 400;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Future<void> pickDay() async {
      final d = await showDatePicker(
          context: context,
          initialDate: start,
          firstDate: DateTime.now().subtract(const Duration(days: 365)),
          lastDate: DateTime.now().add(const Duration(days: 730)));
      if (d == null) return;
      final s = DateTime(d.year, d.month, d.day, start.hour, start.minute);
      onChanged(s, s.add(end.difference(start)));
    }

    Future<void> pickTime(bool isStart) async {
      final base = isStart ? start : end;
      final tod = await showTimePicker(context: context, initialTime: TimeOfDay(hour: base.hour, minute: base.minute));
      if (tod == null) return;
      if (isStart) {
        final s = DateTime(start.year, start.month, start.day, tod.hour, tod.minute);
        onChanged(s, s.add(end.difference(start)));
      } else {
        var e = DateTime(start.year, start.month, start.day, tod.hour, tod.minute);
        if (!e.isAfter(start)) e = start.add(const Duration(minutes: 30));
        onChanged(start, e);
      }
    }

    Widget box(IconData icon, String label, String value, VoidCallback onTap) => Material(
          color: c.inputBg,
          borderRadius: BorderRadius.circular(c.radiusMedium),
          child: InkWell(
            borderRadius: BorderRadius.circular(c.radiusMedium),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: 10),
              child: Row(children: [
                Icon(icon, size: 18, color: c.primary),
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(11, c: c.textLight)),
                    Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(14, w: FontWeight.w700, c: c.textDark)),
                  ]),
                ),
              ]),
            ),
          ),
        );

    if (stacked) {
      Widget field(IconData icon, String label, String value, VoidCallback onTap) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.xs),
              child: Text(label, style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: c.textDark)),
            ),
            Material(
              color: c.cardBg,
              shape: RoundedRectangleBorder(borderRadius: AppRadius.controlAll, side: BorderSide(color: c.divider, width: AppBorder.hairline)),
              child: InkWell(
                borderRadius: AppRadius.controlAll,
                onTap: onTap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: AppTouch.primary),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
                    child: Row(children: [
                      Icon(icon, size: AppIconSize.sm, color: AppAreaScope.of(context).ink),
                      const SizedBox(width: AppSpace.xs),
                      Expanded(child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.textDark))),
                    ]),
                  ),
                ),
              ),
            ),
          ]);
      final fields = [
        field(Icons.calendar_today_outlined, t('اليوم', 'Day'),
            AppTime.date(AppTime.fromZone(DateTime(start.year, start.month, start.day, 12)), pattern: 'EEEE d MMMM'), pickDay),
        field(Icons.schedule_rounded, t('من', 'From'), _clock(start), () => pickTime(true)),
        field(Icons.schedule_rounded, t('إلى', 'To'), _clock(end), () => pickTime(false)),
      ];
      // one row on a panel, one under another on a phone
      return LayoutBuilder(
        builder: (context, box) => box.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= _rowFrom
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final (i, w) in fields.indexed) ...[if (i > 0) const SizedBox(width: AppSpace.sm), Expanded(flex: i == 0 ? 4 : 3, child: w)],
              ])
            : Column(children: [
                for (final (i, w) in fields.indexed) ...[if (i > 0) const SizedBox(height: AppSpace.sm), w],
              ]),
      );
    }
    return Column(children: [
      box(Icons.calendar_today_rounded, t('اليوم', 'Day'),
          AppTime.date(AppTime.fromZone(DateTime(start.year, start.month, start.day, 12)), pattern: 'EEEE d MMMM y'), pickDay),
      const SizedBox(height: AppSpace.xs),
      Row(children: [
        Expanded(child: box(Icons.schedule_rounded, t('من', 'From'), _clock(start), () => pickTime(true))),
        const SizedBox(width: AppSpace.xs),
        Expanded(child: box(Icons.schedule_rounded, t('إلى', 'To'), _clock(end), () => pickTime(false))),
      ]),
    ]);
  }
}

/// A student's meeting (Stu2Schedule new): the day and the hour, then how long on one track (a length set elsewhere
/// is one more step of it).
class StuMeetingTime extends StatelessWidget {
  const StuMeetingTime({super.key, required this.start, required this.end, required this.onChanged});

  final DateTime start, end; // wall
  final void Function(DateTime start, DateTime end) onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final length = end.difference(start).inMinutes;
    final lengths = {20, 40, 60, length}.toList()..sort();
    Widget field(String label, String value, VoidCallback onTap) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
          const SizedBox(height: AppSpace.xs),
          Material(
            color: c.cardBg,
            shape: RoundedRectangleBorder(borderRadius: AppRadius.controlAll, side: BorderSide(color: c.kit.line, width: AppBorder.strong)),
            child: InkWell(
              borderRadius: AppRadius.controlAll,
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppTouch.primary),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    heightFactor: 1,
                    child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.textDark)),
                  ),
                ),
              ),
            ),
          ),
        ]);
    final day = field(t('اليوم', 'Day'), AppTime.date(AppTime.fromZone(DateTime(start.year, start.month, start.day, 12)), pattern: 'EEEE d MMMM'), () async {
      final d = await showDatePicker(
          context: context,
          initialDate: start,
          firstDate: DateTime.now().subtract(const Duration(days: 365)),
          lastDate: DateTime.now().add(const Duration(days: 730)));
      if (d == null) return;
      final s = DateTime(d.year, d.month, d.day, start.hour, start.minute);
      onChanged(s, s.add(end.difference(start)));
    });
    final hour = field(t('الساعة', 'Time'), AppTime.clockMinutes(start.hour * 60 + start.minute), () async {
      final v = await showTimePicker(context: context, initialTime: TimeOfDay(hour: start.hour, minute: start.minute));
      if (v == null) return;
      final s = DateTime(start.year, start.month, start.day, v.hour, v.minute);
      onChanged(s, s.add(end.difference(start)));
    });
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      LayoutBuilder(
        builder: (context, box) => box.maxWidth < AppWidth.strip
            ? Column(children: [day, const SizedBox(height: AppSpace.sm), hour])
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: day), const SizedBox(width: AppSpace.sm), Expanded(child: hour)]),
      ),
      const SizedBox(height: AppSpace.sm),
      Text(t('المدة', 'Length'), style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
      const SizedBox(height: AppSpace.xs),
      AppTabs(
        expand: true,
        items: [for (final m in lengths) AppTabItem(appDigits(m == 60 ? 'c1_mt_hour'.tr : 'sa_home_minutes'.tr.replaceAll('{n}', '$m')))],
        index: lengths.indexOf(length),
        onChanged: (i) => onChanged(start, start.add(Duration(minutes: lengths[i]))),
      ),
    ]);
  }
}

/// Online / offline segmented choice.
class CalModeChoice extends StatelessWidget {
  const CalModeChoice({super.key, required this.mode, required this.onChanged, this.segmented = false});
  final String mode;
  final ValueChanged<String> onChanged;

  /// The teacher's form: one track, Online | In person, as the reference draws it.
  final bool segmented;

  @override
  Widget build(BuildContext context) => segmented ? _segments(context) : Wrap(spacing: 8, runSpacing: 8, children: [
        AppChoiceChip(
            label: t('حضوري', 'In person'),
            icon: Icons.place_rounded,
            selected: mode == 'offline',
            onTap: () => onChanged('offline')),
        AppChoiceChip(
            label: t('عبر الإنترنت', 'Online'),
            icon: Icons.videocam_rounded,
            selected: mode == 'online',
            onTap: () => onChanged('online')),
      ]);
}

extension on CalModeChoice {
  Widget _segments(BuildContext context) => AppTabs(
        expand: true,
        items: [AppTabItem(t('عن بُعد', 'Online')), AppTabItem(t('حضوري', 'In person'))],
        index: mode == 'online' ? 0 : 1,
        onChanged: (i) => onChanged(i == 0 ? 'online' : 'offline'),
      );
}

// ═════════════════════════════════════════════════════════════════════════════
//  Invitees
// ═════════════════════════════════════════════════════════════════════════════

class CalAudience {
  final users = <int, String>{};
  final depts = <int, String>{};
  final heads = <int, String>{};
  final courses = <int, String>{};

  bool get isEmpty => users.isEmpty && depts.isEmpty && heads.isEmpty && courses.isEmpty;

  Map<String, dynamic> toJson() => {
        'user_ids': users.keys.toList(),
        'dept_ids': depts.keys.toList(),
        'head_dept_ids': heads.keys.toList(),
        'course_ids': courses.keys.toList(),
      };
}

String _name(Map m) =>
    '${(AppConfig.lang == 'ar' ? (m['name_ar'] ?? m['name_en']) : (m['name_en'] ?? m['name_ar'])) ?? m['name'] ?? ''}';

Future<void> _pickAudience(BuildContext context, CalendarApi api, CalAudience aud, int? orgId) async {
  await showAppSheet<void>(context, (ctx) => _AudiencePicker(api: api, aud: aud, orgId: orgId));
}

class _AudiencePicker extends StatefulWidget {
  const _AudiencePicker({required this.api, required this.aud, this.orgId});
  final CalendarApi api;
  final CalAudience aud;
  final int? orgId;

  @override
  State<_AudiencePicker> createState() => _AudiencePickerState();
}

class _AudiencePickerState extends State<_AudiencePicker> {
  Map<String, dynamic>? _data;
  String? _error;
  Timer? _debounce;
  String _q = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await widget.api.people(orgId: widget.orgId, q: _q);
      if (mounted) setState(() { _data = asMap(r); _error = null; });
    } catch (e) {
      if (mounted) setState(() => _error = calErrorText(e));
    }
  }

  void _toggle(Map<int, String> m, int id, String name) => setState(() => m.containsKey(id) ? m.remove(id) : m[id] = name);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = _data;
    final a = widget.aud;
    Widget row(IconData icon, String title, String? sub, bool on, VoidCallback onTap, {Widget? avatar, String? username}) => ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
          leading: avatar ?? CircleAvatar(radius: 17, backgroundColor: c.primaryTint, child: Icon(icon, size: 18, color: c.primary)),
          title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(14, w: FontWeight.w600, c: c.textDark)),
          subtitle: username != null
              ? AppUsernameLine(username) // the search also matches @username (D-071 v2)
              : sub == null ? null : Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(12, c: c.textLight)),
          trailing: Icon(on ? Icons.check_circle_rounded : Icons.add_circle_outline_rounded, color: on ? c.success : c.textLight),
          onTap: onTap,
        );
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.78,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.md, AppSpace.sm),
        child: Column(children: [
          AppSheetHeader(t('مع من؟', 'Who is invited?'),
              trailing: TextButton(onPressed: () => Navigator.pop(context), child: Text(t('تم', 'Done')))),
          TextField(
            onChanged: (q) {
              _q = q;
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 350), _load);
            },
            decoration: InputDecoration(
                isDense: true, prefixIcon: const Icon(Icons.search_rounded), hintText: t('ابحث بالاسم أو @اسم المستخدم', 'Search by name or @username')),
          ),
          const SizedBox(height: AppSpace.xs),
          Expanded(
            child: d == null && _error == null
                ? const AppListSkeleton(items: 5)
                : _error != null
                    ? AppBanner(
                        icon: Icons.error_outline_rounded,
                        text: _error!,
                        color: c.danger,
                        action: IconButton(tooltip: t('أعد المحاولة', 'Try again'), onPressed: _load, icon: const Icon(Icons.refresh_rounded)))
                    : ListView(children: [
                        if (asMapList(d!['people']).isNotEmpty) AppSectionTitle(t('أشخاص', 'People')),
                        for (final p in asMapList(d['people']))
                          row(Icons.person_rounded, '${p['name']}', null, a.users.containsKey(asInt(p['id'])),
                              () => _toggle(a.users, asInt(p['id']), '${p['name']}'),
                              avatar: AppAvatar(name: '${p['name']}', url: p['image_url']?.toString(), size: 34),
                              username: usernameFrom(p)),
                        if (asMapList(d['departments']).isNotEmpty) AppSectionTitle(t('إدارات وأقسام', 'Departments')),
                        for (final dp in asMapList(d['departments'])) ...[
                          row(Icons.apartment_rounded, _name(dp), t('كل أعضاء الإدارة', 'Everyone in it'),
                              a.depts.containsKey(asInt(dp['id'])), () => _toggle(a.depts, asInt(dp['id']), _name(dp))),
                          if (asMapList(dp['heads']).isNotEmpty)
                            row(Icons.verified_user_rounded, '${t('المسؤول', 'Person in charge')} · ${_name(dp)}',
                                asMapList(dp['heads']).map((h) => '${h['name']}').join((AppConfig.lang == 'ar' ? '، ' : ', ')),
                                a.heads.containsKey(asInt(dp['id'])),
                                () => _toggle(a.heads, asInt(dp['id']), '${t('مسؤول', 'Head')} ${_name(dp)}')),
                        ],
                        if (asMapList(d['courses']).isNotEmpty) AppSectionTitle(t('مجموعات المقررات', 'Course groups')),
                        for (final co in asMapList(d['courses']))
                          row(Icons.school_rounded, _name(co), '${co['students'] ?? 0} ${t('طالب', 'students')}',
                              a.courses.containsKey(asInt(co['id'])), () => _toggle(a.courses, asInt(co['id']), _name(co))),
                        if (asMapList(d['people']).isEmpty && asMapList(d['departments']).isEmpty && asMapList(d['courses']).isEmpty)
                          AppEmpty(
                              icon: Icons.person_search_rounded,
                              title: t('لا نتائج', 'No results'),
                              message: t('يمكن دعوة أعضاء مؤسساتك فقط.', 'You can invite members of your organizations.')),
                      ]),
          ),
        ]),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  New meeting
// ═════════════════════════════════════════════════════════════════════════════

/// Quick-add sheet. Returns the created meeting (detail map) or null.
/// [repeat] opens with a weekly rule on; [courseId] makes it a course's meeting (its students are invited, the
/// audience pickers hide) and turns the repeat on.
/// [title] starts the title field (a course's meeting: the course name).
Future<Map<String, dynamic>?> showMeetingForm(BuildContext context,
        {required CalendarApi api, required DateTime start, int? orgId, int? deptId, int? courseId, bool repeat = false, String? title, bool? student}) =>
    showAppSheet<Map<String, dynamic>>(
        context,
        mode: AppSheetMode.side,
        (ctx) => _scoped(
            context,
            MeetingForm(
                api: api, start: start, orgId: orgId, deptId: deptId, courseId: courseId, repeat: repeat || courseId != null, title: title, student: student)));

/// The first sensible start for a new meeting from [nowWall] (D-1661): the next full hour while it falls in the
/// working day (08:00 – 21:00), else 10:00 the same morning (before 08:00) or the next one. A meeting made at
/// 23:30 no longer starts at midnight.
DateTime calNextSensibleSlot(DateTime nowWall) {
  final next = DateTime(nowWall.year, nowWall.month, nowWall.day, nowWall.hour + 1);
  if (next.day == nowWall.day && next.hour >= 8 && next.hour <= 21) return next;
  final day = nowWall.hour < 8 ? nowWall : DateTime(nowWall.year, nowWall.month, nowWall.day + 1);
  return DateTime(day.year, day.month, day.day, 10);
}

/// Is the signed-in person a "student" for meetings (online + private only, free time without the plan)?
bool calIsStudent(BuildContext context) {
  try {
    return isStudentForMeetings(context.read<MyAuthProvider>().currentUser?.role);
  } catch (_) {
    return false; // no auth provider above (tests / previews)
  }
}

class MeetingForm extends StatefulWidget {
  const MeetingForm(
      {super.key, required this.api, required this.start, this.orgId, this.deptId, this.student, this.courseId, this.repeat = false, this.title});
  final CalendarApi api;

  /// The title field's first text (null = empty).
  final String? title;
  final DateTime start; // wall
  final int? orgId, deptId;

  /// A course's meeting: sent as `course_id`, the course's students are the invitees (D-1575).
  final int? courseId;

  /// Open with a weekly repeat on.
  final bool repeat;

  /// Online + "Only me" forced, the mode and audience pickers hidden. Null → from the signed-in role.
  final bool? student;

  @override
  State<MeetingForm> createState() => _MeetingFormState();
}

class _MeetingFormState extends State<MeetingForm> {
  late final _title = TextEditingController(text: widget.title?.trim() ?? '');
  final _place = TextEditingController();
  final _notes = TextEditingController();
  final _aud = CalAudience();
  late DateTime _s = widget.start, _e = widget.start.add(const Duration(minutes: 30));
  String _mode = 'offline';
  RecordingQuality _recordQuality = RecordingQuality.p720;
  bool _private = true, _saving = false, _checking = false, _student = false;
  List<Map<String, dynamic>> _busy = const [];

  /// The times everyone is free, as the refused save gave them (UTC).
  List<(DateTime, DateTime)> _free = const [];
  String? _error;
  Timer? _debounce;
  int _check = 0;

  /// The repeat rule (null = a single meeting) and the reminder lead time (contract §4).
  RecurrenceRule? _rule;
  int _reminder = kRecurrenceReminderDefault;

  bool get _course => widget.courseId != null;
  bool get _repeatOn => _rule != null && !AppConfig.disableList.contains(kRecurringFeatureKey);

  @override
  void initState() {
    super.initState();
    _student = widget.student ?? calIsStudent(context);
    if (_student) _mode = 'online';
    if (_course) {
      _private = false;
      _mode = 'online'; // a course's meeting is a live one by default (D-1724); In person stays one tap away
    }
    if (widget.repeat) _rule = RecurrenceRule.from(_s, end: _e);
    _scheduleCheck();
  }

  /// The form's day and from–to are the rule's first date and clock.
  void _syncRule() {
    final r = _rule;
    if (r == null) return;
    final day = DateTime(_s.year, _s.month, _s.day);
    final oldDay = recurrenceWeekdayOf(r.startDate), newDay = recurrenceWeekdayOf(day);
    _rule = r.copyWith(
      startDate: day,
      startTime: _s.hour * 60 + _s.minute,
      endTime: _e.hour * 60 + _e.minute,
      allDay: false,
      // a weekly rule that only held the old first day follows the new one
      weekdays: r.unit == RecurrenceUnit.weeks && r.weekdays.length == 1 && r.weekdays.first == oldDay ? [newDay] : null,
      clearEnd: r.endDate != null && r.endDate!.isBefore(day),
    );
  }

  Map<String, dynamic> get _audienceJson => _private || _course ? CalAudience().toJson() : _aud.toJson();

  @override
  void dispose() {
    _debounce?.cancel();
    _title.dispose();
    _place.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _scheduleCheck() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), _runCheck);
  }

  Future<void> _runCheck() async {
    final n = ++_check;
    if (mounted) setState(() => _checking = true);
    try {
      final r = await widget.api.busy({
        'starts_at': _utcIso(_s),
        'ends_at': _utcIso(_e),
        'audience': _audienceJson,
        'org_id': ?widget.orgId,
      });
      if (!mounted || n != _check) return;
      setState(() { _busy = asMapList(asMap(r)['busy']); _free = const []; _checking = false; });
    } catch (_) {
      if (mounted && n == _check) setState(() => _checking = false); // the check is a hint; saving checks again
    }
  }

  Future<void> _save() async {
    final titleError = calMeetingTitleError(_title.text, _mode);
    if (titleError != null) {
      setState(() => _error = titleError);
      return;
    }
    if (!_student && !_private && !_course && _aud.isEmpty) {
      setState(() => _error = t('اختر المدعوين أو اجعله خاصاً', 'Pick who is invited, or make it private'));
      return;
    }
    setState(() { _saving = true; _error = null; });
    final othersBusy = _busy.where((b) => asInt(asMap(b['user'])['id']) != _me).isNotEmpty;
    try {
      final body = {
        ...calMeetingBody(
          title: _title.text, // blank + online → left out: the server names it after its start
          notes: _notes.text,
          startsAt: _utcIso(_s),
          endsAt: _utcIso(_e),
          mode: _mode,
          location: _place.text,
          recordQuality: _recordQuality.wire,
          orgId: widget.orgId,
          deptId: widget.deptId,
          audience: _audienceJson,
          emptyAudience: CalAudience().toJson(),
          student: _student,
          force: othersBusy, // the warning was on screen: sending is a decision
        ),
        'reminder_minutes': _reminder,
        'course_id': ?widget.courseId,
      };
      // a rule set → the series (its first 8 dates are checked for clashes); the 409 / force flow is the same
      // a series takes `course_id`; a single meeting (`MeetingIn`) has no such field, so the course's students are
      // invited through the audience (D-1641)
      final r = _repeatOn
          ? await widget.api.createSeries({...body, 'rule': _rule!.toJson()})
          : await widget.api.create(calSingleCourseMeetingBody(body, widget.courseId));
      if (mounted) Navigator.pop(context, asMap(r));
    } catch (e) {
      final busy = calBusyOf(e);
      if (!mounted) return;
      setState(() {
        _saving = false;
        if (busy.isNotEmpty) {
          _busy = busy;
          _free = calFreeSlotsOf(e);
        } else {
          _error = calErrorText(e);
        }
      });
    }
  }

  Widget get _recordQualityField => RecordingQualityField(
        key: const ValueKey('meeting_form.record_quality'),
        value: _recordQuality,
        label: t('جودة التسجيل', 'Recording quality'),
        onChanged: (q) => setState(() => _recordQuality = q),
      );

  int? get _me {
    try {
      return context.read<MyAuthProvider>().currentUser?.id;
    } catch (_) {
      return null; // no auth provider above (tests / previews)
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mine = _busy.where((b) => asInt(asMap(b['user'])['id']) == _me).toList();
    final others = _busy.where((b) => asInt(asMap(b['user'])['id']) != _me).toList();
    final chips = [
      for (final e in _aud.users.entries) (e.key, e.value, Icons.person_rounded, _aud.users),
      for (final e in _aud.depts.entries) (e.key, e.value, Icons.apartment_rounded, _aud.depts),
      for (final e in _aud.heads.entries) (e.key, e.value, Icons.verified_user_rounded, _aud.heads),
      for (final e in _aud.courses.entries) (e.key, e.value, Icons.school_rounded, _aud.courses),
    ];
    return AppSheetContent(
      title: _course ? 'cal_recur_course_meeting'.tr : t('اجتماع جديد', 'New meeting'),
      icon: Icons.calendar_month_outlined,
      footer: Row(children: [
        Expanded(
          child: AppButton.primary(
            key: const ValueKey('meeting_form.save'),
            label: others.isNotEmpty ? t('أرسل رغم ذلك', 'Send anyway') : (_student ? 'c1_mt_save'.tr : _private ? t('حفظ', 'Save') : t('إرسال الدعوات', 'Send invitations')),
            icon: _student ? null : _private ? Icons.check_rounded : Icons.send_rounded,
            expand: true,
            busy: _saving,
            onPressed: _saving ? null : _save,
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        AppButton.secondary(label: 'cancel'.tr, onPressed: () => Navigator.maybePop(context)),
      ]),
      children: [
        if (_student) ...[
          AppField(
              key: const ValueKey('meeting_form.title_optional'),
              controller: _title,
              label: 'c1_mt_name'.tr,
              hint: t('اختياري، يُستخدم التاريخ', 'Optional, the date is used')),
          const SizedBox(height: AppSpace.sm),
          StuMeetingTime(
              start: _s,
              end: _e,
              onChanged: (s, e) {
                setState(() {
                  _s = s;
                  _e = e;
                  _syncRule();
                });
                _scheduleCheck();
              }),
        ] else ...[
        _mode == 'online'
            ? AppField(
                key: const ValueKey('meeting_form.title_optional'),
                controller: _title,
                label: t('العنوان (اختياري)', 'Title (optional)'),
                hint: t('اختياري، يُستخدم التاريخ', 'Optional, the date is used'))
            : AppField(controller: _title, label: t('العنوان', 'Title'), hint: t('مثال: متابعة المشروع', 'e.g. Project check-in')),
        const SizedBox(height: AppSpace.md),
        CalTimeFields(
            stacked: true,
            start: _s,
            end: _e,
            onChanged: (s, e) {
              setState(() {
                _s = s;
                _e = e;
                _syncRule();
              });
              _scheduleCheck();
            }),
        ],
        const SizedBox(height: AppSpace.md),
        if (_student) ...[
          AppBanner(
              key: const ValueKey('meeting_form.student_note'),
              icon: Icons.videocam_rounded,
              text: t('يمكن للطلاب إنشاء اجتماعات خاصة عبر الإنترنت؛ شارك الرابط لدعوة الآخرين',
                  'Students can create online private meetings; share the link to invite people'),
              color: c.primary),
          const SizedBox(height: 10),
          _recordQualityField,
        ] else ...[
          AppFieldLabel(t('أين؟', 'Where?')),
        CalModeChoice(segmented: true, mode: _mode, onChanged: (m) => setState(() => _mode = m)),
        const SizedBox(height: 10),
        if (_mode == 'offline')
          AppField(controller: _place, label: t('المكان', 'Location'), hint: t('قاعة، مكتب، مبنى…', 'Room, office, building…'))
        else
          Text(t('يُجهَّز رابط القاعة تلقائيًا ويُرسل مع الدعوة.', 'The room link is made by itself and sent with the invitation.'),
              style: AppType.meta(context)),
        const SizedBox(height: AppSpace.md),
          AppFieldLabel(t('مَن المدعوون؟', 'Who is invited?')),
        if (_course)
          AppBanner(
              key: const ValueKey('meeting_form.course_note'),
              icon: Icons.school_rounded,
              text: 'cal_recur_course_note'.tr,
              color: c.primary)
        else
        Wrap(spacing: 8, runSpacing: 8, children: [
          AppChoiceChip(
              label: t('خاص بي', 'Only me'),
              icon: Icons.lock_rounded,
              selected: _private,
              onTap: () {
                setState(() => _private = true);
                _scheduleCheck();
              }),
          AppChoiceChip(
              label: t('مع آخرين', 'With others'),
              icon: Icons.group_add_rounded,
              selected: !_private,
              onTap: () async {
                setState(() => _private = false);
                await _pickAudience(context, widget.api, _aud, widget.orgId);
                if (mounted) setState(() {});
                _scheduleCheck();
              }),
        ]),
        if (!_private && !_course) ...[
          const SizedBox(height: AppSpace.xs),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final (id, label, icon, map) in chips)
              InputChip(
                avatar: Icon(icon, size: 16, color: c.primary),
                label: Text(label, overflow: TextOverflow.ellipsis, style: appText(12, c: c.textDark)),
                onDeleted: () {
                  setState(() => map.remove(id));
                  _scheduleCheck();
                },
              ),
            ActionChip(
              avatar: Icon(Icons.add_rounded, size: 16, color: c.primary),
              label: Text(t('إضافة', 'Add'), style: appText(12, w: FontWeight.w700, c: c.primary)),
              onPressed: () async {
                await _pickAudience(context, widget.api, _aud, widget.orgId);
                if (mounted) setState(() {});
                _scheduleCheck();
              },
            ),
          ]),
        ],
        ],
        if (_checking || mine.isNotEmpty || others.isNotEmpty) const SizedBox(height: AppSpace.sm),
        if (_checking && mine.isEmpty && others.isEmpty)
          Text(t('نتحقق من التوفر…', 'Checking availability…'), style: appText(12, c: c.textLight)),
        if (mine.isNotEmpty)
          AppBanner(
              icon: Icons.event_busy_rounded,
              color: c.warning,
              text: '${t('لديك في هذا الوقت', 'You already have')}: ${asMapList(mine.first['items']).map((i) => i['title']).join((AppConfig.lang == 'ar' ? '، ' : ', '))}'),
        if (others.isNotEmpty) ...[
          if (mine.isNotEmpty) const SizedBox(height: AppSpace.xs),
          _BusyCard(
            busy: others,
            free: _free,
            onPick: (s, e) {
              setState(() {
                _s = AppTime.toZone(s);
                _e = AppTime.toZone(e);
                _free = const [];
                _syncRule();
              });
              _scheduleCheck();
            },
          ),
        ],
        // a student's meeting is one private online room (Stu2Schedule new): no repeat rule and no reminder choice
        if (!_student || _course) ...[
          const SizedBox(height: AppSpace.md),
          RecurrencePicker(
            rule: _rule,
            start: _s,
            end: _e,
            withDateTime: false, // the day and from–to above are the rule's first date and clock
            onChanged: (r) => setState(() {
              _rule = r;
              _syncRule();
            }),
          ),
          const SizedBox(height: AppSpace.sm),
          RecurrenceReminderField(minutes: _reminder, onChanged: (m) => setState(() => _reminder = m)),
        ],
        if (!_student && _mode == 'online') ...[const SizedBox(height: AppSpace.sm), _recordQualityField],
        const SizedBox(height: AppSpace.md),
        // "@" suggests the people of my organizations; only the invitees are told (D-075)
        Mentions(
          controller: _notes,
          source: MentionApi.source('meeting', item: widget.orgId),
          child: AppField(controller: _notes, label: t('ملاحظات (اختياري)', 'Notes (optional)'), maxLines: 3),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          AppBanner(icon: Icons.error_outline_rounded, text: _error!, color: c.danger),
        ],
      ],
    );
  }
}

/// Who is busy at the chosen time and with what (Tea2Schedule new `.ts-busy`).
class _BusyCard extends StatelessWidget {
  const _BusyCard({required this.busy, this.free = const [], this.onPick});
  final List<Map<String, dynamic>> busy;

  /// The times everyone is free (UTC), each a chip that moves the meeting there.
  final List<(DateTime, DateTime)> free;
  final void Function(DateTime start, DateTime end)? onPick;

  static const int _most = 4;

  @override
  Widget build(BuildContext context) {
    final warn = context.colors.kit.warn;
    final ink = AppType.label(context).copyWith(color: warn.ink);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: warn.tint,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: warn.color.withValues(alpha: .4), width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.warning_amber_rounded, size: AppIconSize.md, color: warn.ink),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Text(
              countText(busy.length,
                  ar1: 'شخص مشغول في هذا الوقت', ar2: 'شخصان مشغولان في هذا الوقت', arFew: '{n} أشخاص مشغولون في هذا الوقت', arMany: '{n} شخصًا مشغولون في هذا الوقت', en1: '1 person is busy at this time', en: '{n} people are busy at this time'),
              style: ink.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ]),
        for (final b in busy.take(_most))
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.sm),
            child: Row(children: [
              AppAvatar(name: '${asMap(b['user'])['name'] ?? ''}', url: asMap(b['user'])['image_url']?.toString(), size: AppSpace.lg + AppSpace.xxs),
              const SizedBox(width: AppSpace.xs),
              Expanded(
                child: Text(
                  [
                    '${asMap(b['user'])['name'] ?? ''}',
                    for (final i in asMapList(b['items']).take(1)) ...[
                      '${i['title'] ?? ''}',
                      if ((_parse(i['starts_at']), _parse(i['ends_at'])) case (final DateTime a, final DateTime b)) '${AppTime.time(a)} – ${AppTime.time(b)}',
                    ],
                  ].where((x) => x.isNotEmpty).join(t('، ', ', ')),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ink,
                ),
              ),
            ]),
          ),
        if (busy.length > _most) Padding(padding: const EdgeInsets.only(top: AppSpace.xs), child: Text(appDigits('+${busy.length - _most}'), style: ink)),
        if (free.isNotEmpty && onPick != null) ...[
          const SizedBox(height: AppSpace.sm),
          Text('w3_free_slots'.tr, style: ink),
          const SizedBox(height: AppSpace.xs),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final (i, f) in free.indexed)
              AppChoiceChip(
                key: ValueKey('meeting_form.free.$i'),
                label: AppTime.dateTime(f.$1),
                selected: false,
                onTap: () => onPick!(f.$1, f.$2),
              ),
          ]),
        ],
      ]),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Meeting details
// ═════════════════════════════════════════════════════════════════════════════

/// Details + actions. Returns true when something changed (the calendar reloads).
/// [seriesId] / [occurrenceDate]: the meeting is one date of a repeating meeting, so moving or cancelling it asks
/// "This meeting only / This and following" (the detail's own `series_id` / `occurrence_date` win).
Future<bool> showMeetingSheet(BuildContext context,
        {required CalendarApi api, required int meetingId, int? seriesId, String? occurrenceDate, bool student = false}) async =>
    await showAppSheet<bool>(
        context, (ctx) => _scoped(context, MeetingSheet(api: api, meetingId: meetingId, seriesId: seriesId, occurrenceDate: occurrenceDate, student: student))) ??
    false;

class MeetingSheet extends StatefulWidget {
  const MeetingSheet({super.key, required this.api, required this.meetingId, this.initial, this.seriesId, this.occurrenceDate, this.student = false});

  /// A student's own schedule (Stu2Schedule meet): one-tap other times and the three answers in one row.
  final bool student;
  final CalendarApi api;
  final int meetingId;
  final Map<String, dynamic>? initial;
  final int? seriesId;
  final String? occurrenceDate;

  @override
  State<MeetingSheet> createState() => _MeetingSheetState();
}

class _MeetingSheetState extends State<MeetingSheet> {
  /// From this width the sheet's Join and Change time stand side by side.
  static const double _footRowFrom = 480;

  /// From this width Join and Change time share a row.
  static const double _footPairFrom = 300;

  Map<String, dynamic>? _m;
  String? _error;
  bool _busy = false, _changed = false;

  // [meeting-recording] bumped when the room closes, so the recording card reloads
  int _recordingRefresh = 0;

  /// The creator may record an online meeting: the server's `can_record`; an older server (no field) → is_owner.
  bool get _canRecord {
    final m = _m;
    if (m == null) return false;
    final v = m['can_record'];
    if (v is bool) return v;
    return m['is_owner'] == true && m['mode'] == 'online';
  }

  @override
  void initState() {
    super.initState();
    _m = widget.initial;
    if (_m == null) _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final r = await widget.api.meeting(widget.meetingId);
      if (mounted) setState(() => _m = asMap(r));
    } catch (e) {
      if (mounted) setState(() => _error = calErrorText(e));
    }
  }

  Future<void> _act(Future<dynamic> Function() fn, {String? ok, bool close = false}) async {
    setState(() => _busy = true);
    try {
      final r = await fn();
      _changed = true;
      if (ok != null) appToast(ok);
      if (!mounted) return;
      if (close) return Navigator.pop(context, true);
      setState(() {
        _busy = false;
        if (r is Map && r['id'] != null) _m = asMap(r);
      });
    } catch (e) {
      final busy = calBusyOf(e);
      if (!mounted) return;
      setState(() => _busy = false);
      if (busy.isNotEmpty) {
        final names = busy.map((b) => asMap(b['user'])['name']).join((AppConfig.lang == 'ar' ? '، ' : ', '));
        final go = await appConfirm(context,
            message: '${t('مشغولون في هذا الوقت', 'Busy at this time')}: $names', confirmLabel: t('انقل رغم ذلك', 'Move anyway'));
        if (go && mounted) await _move(force: true);
      } else {
        appToast(calErrorText(e), error: true);
      }
    }
  }

  DateTime? _pendingS, _pendingE;

  /// The series of this meeting (a date of a repeating meeting), null for a single meeting.
  int? get _seriesId => int.tryParse('${_m?['series_id'] ?? ''}') ?? widget.seriesId;
  String? get _occurrenceDate {
    final d = '${_m?['occurrence_date'] ?? widget.occurrenceDate ?? ''}';
    if (d.length >= 10) return d.substring(0, 10);
    final s = _parse(_m?['starts_at']);
    return s == null ? null : recurrenceDateWire(AppTime.toZone(s));
  }

  Future<void> _move({bool force = false}) async {
    if (!force) {
      final m = _m!;
      final s = AppTime.toZone(_parse(m['starts_at'])!), e = AppTime.toZone(_parse(m['ends_at'])!);
      final picked = await showAppSheet<(DateTime, DateTime)>(context, (ctx) => _TimePickSheet(
          title: t('موعد جديد', 'New time'), start: s, end: e, action: t('نقل الاجتماع', 'Move meeting')));
      if (picked == null) return;
      _pendingS = picked.$1;
      _pendingE = picked.$2;
      final series = _seriesId, date = _occurrenceDate;
      if (series != null && date != null && mounted) {
        // one date of a repeating meeting: this one only, or the series from today on (series_actions.dart)
        final ok = await seriesMove(context, widget.api,
            seriesId: series, date: date, startUtc: AppTime.fromZone(picked.$1).toUtc(), endUtc: AppTime.fromZone(picked.$2).toUtc());
        if (ok && mounted) {
          _changed = true;
          unawaited(_load());
        }
        return;
      }
    }
    if (_pendingS == null) return;
    await _act(() => widget.api.update(widget.meetingId,
        {'starts_at': _utcIso(_pendingS!), 'ends_at': _utcIso(_pendingE!), 'force': force}), ok: t('تم النقل وإبلاغ المدعوين', 'Moved — invitees notified'));
  }

  /// The suggested time a student picked (Stu2Schedule meet).
  int? _other;

  String _stuWhen(DateTime s, {bool short = false}) =>
      [AppTime.date(s, pattern: short ? 'EEEE' : 'EEEE d MMMM'), AppTime.time(s)].join(short ? ' ' : (AppConfig.lang == 'ar' ? '، ' : ', '));

  /// A student's three answers in one row: accept, propose (the picked time, else the time sheet), decline.
  Widget _stuAnswers(String my, DateTime? s, DateTime? e) {
    final accept = AppButton.primary(
      key: const ValueKey('meeting.accept'),
      label: 'c1_mt_accept'.tr,
      expand: true,
      onPressed: _busy || my == 'accepted'
          ? null
          : () => _act(() => widget.api.respond(widget.meetingId, {'status': 'accepted'}), ok: t('تم القبول', 'Accepted')),
    );
    final propose = AppButton.ghost(
      key: const ValueKey('meeting.propose'),
      label: 'c1_mt_propose'.tr,
      onPressed: _busy ? null : _propose,
    );
    final decline = AppButton.danger(
      key: const ValueKey('meeting.decline'),
      label: 'c1_mt_decline'.tr,
      dangerOutline: true,
      onPressed: _busy || my == 'declined'
          ? null
          : () => _act(() => widget.api.respond(widget.meetingId, {'status': 'declined'}), ok: t('تم الاعتذار', 'Declined')),
    );
    return LayoutBuilder(builder: (context, box) {
      final tight = box.maxWidth < AppWidth.strip - AppSpace.xxl * 2 || MediaQuery.textScalerOf(context).scale(1) > 1.15;
      if (tight) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          accept,
          const SizedBox(height: AppSpace.sm),
          Wrap(alignment: WrapAlignment.center, spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: [propose, decline]),
        ]);
      }
      return Row(children: [Expanded(child: accept), const SizedBox(width: AppSpace.xs), propose, const SizedBox(width: AppSpace.xs), decline]);
    });
  }

  Future<void> _propose() async {
    final m = _m!;
    final i = _other;
    if (i != null) {
      final s = AppTime.toZone(_parse(m['starts_at'])!), e = AppTime.toZone(_parse(m['ends_at'])!);
      final d = stuOtherTimes(s)[i];
      return _act(() => widget.api.respond(widget.meetingId,
          {'status': 'proposed', 'proposed_start': _utcIso(d), 'proposed_end': _utcIso(d.add(e.difference(s)))}), ok: t('أُرسل اقتراحك', 'Proposal sent'));
    }
    final s = AppTime.toZone(_parse(m['starts_at'])!), e = AppTime.toZone(_parse(m['ends_at'])!);
    final picked = await showAppSheet<(DateTime, DateTime)>(context, (ctx) => _TimePickSheet(
        title: t('اقترح موعداً آخر', 'Propose another time'), start: s, end: e, action: t('إرسال الاقتراح', 'Send proposal')));
    if (picked == null) return;
    await _act(() => widget.api.respond(widget.meetingId,
        {'status': 'proposed', 'proposed_start': _utcIso(picked.$1), 'proposed_end': _utcIso(picked.$2)}), ok: t('أُرسل اقتراحك', 'Proposal sent'));
  }

  Future<void> _join() async {
    await openMeetingRoom(context, api: widget.api, meeting: {...?_m, 'id': widget.meetingId}, canRecord: _canRecord);
    // [meeting-recording] back from the room: the latest recording (and the detail) may have changed
    if (!mounted) return;
    setState(() => _recordingRefresh++);
    unawaited(_load());
  }

  /// The meeting's member link (D-307, `https://nextbrain.site/s/meeting/<id>`): invitees open it after signing in.
  Widget _sharePill(BuildContext context) => ParentComponent(
        featureKey: kShareLinksKey,
        child: AppPill(
          key: const ValueKey('meeting.share_member_link'),
          icon: Icons.ios_share_rounded,
          label: t('مشاركة الاجتماع', 'Share meeting'),
          onTap: () => shareAppLink(context, AppLink.meeting(widget.meetingId),
              title: '${_m?['title'] ?? ''}',
              subtitle: _parse(_m?['starts_at']) == null ? null : AppTime.dateTime(_parse(_m?['starts_at'])!),
              hint: t('يفتحه المدعوون بعد تسجيل الدخول. للضيوف بلا حساب استخدم «رابط المشاركة».',
                  'Invitees open it after signing in. For guests without an account, use "Share link".')),
        ),
      );

  /// Owner of an online meeting: the share link and the admission lobby (kill switches `live.share_link` / `live.lobby`).
  Widget _hostActions(BuildContext context) {
    final ref = LiveRoomRef.meeting(widget.meetingId);
    final title = '${_m?['title'] ?? ''}';
    return Wrap(spacing: 8, runSpacing: 8, children: [
      _sharePill(context),
      ParentComponent(
        featureKey: kLiveShareLinkFeatureKey,
        child: AppPill(
          key: const ValueKey('meeting.share_link'),
          icon: Icons.link_rounded,
          label: t('رابط المشاركة', 'Share link'),
          onTap: _busy ? null : () => showShareLinkSheet(context, ref, title: title),
        ),
      ),
      ParentComponent(
        featureKey: kLiveLobbyFeatureKey,
        child: AppPill(
          key: const ValueKey('meeting.lobby'),
          icon: Icons.meeting_room_rounded,
          label: t('غرفة الانتظار والقبول', 'Lobby & admission'),
          onTap: _busy ? null : () => showLobbySheet(context, ref),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final m = _m;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) Navigator.pop(context, _changed);
      },
      child: m == null
          ? Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.md, AppSpace.lg),
              child: _error == null
                  ? const SizedBox(height: 260, child: AppListSkeleton(items: 3))
                  : AppBanner(
                      icon: Icons.error_outline_rounded,
                      text: _error!,
                      color: c.danger,
                      action: IconButton(tooltip: t('أعد المحاولة', 'Try again'), onPressed: _load, icon: const Icon(Icons.refresh_rounded))),
            )
          : _body(context, m),
    );
  }

  Widget _body(BuildContext context, Map<String, dynamic> m) {
    final c = context.colors;
    final s = _parse(m['starts_at']), e = _parse(m['ends_at']);
    final owner = m['is_owner'] == true;
    final my = '${m['my_status'] ?? ''}';
    final counts = asMap(m['counts']);
    final attendees = asMapList(m['attendees']);
    final online = m['mode'] == 'online';
    final ended = m['status'] == 'ended';
    final dept = asMap(m['dept']), org = asMap(m['org']);
    final canMove = owner && m['status'] == 'scheduled';
    return AppSheetContent(
      title: '${m['title']}',
      icon: Icons.groups_outlined,
      tone: AppTone.info,
      footer: m['can_join'] == true || canMove ? _foot(context, join: m['can_join'] == true, move: canMove) : null,
      children: [
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          if (widget.student && m['visibility'] == 'private') AppStatusBadge(label: 'c1_mt_private'.tr, accent: AppAccent.pink, dense: true),
          if (ended) AppTag(t('انتهى', 'Ended'), c.textMedium, icon: Icons.task_alt_rounded) else if (!widget.student || owner) AppTag(calStatusLabel(my), calStatusColor(c, my), icon: calStatusIcon(my)),
          AppTag(online ? t('عبر الإنترنت', 'Online') : t('حضوري', 'In person'), c.primary,
              icon: online ? Icons.videocam_rounded : Icons.place_rounded),
          if (!widget.student && m['visibility'] == 'private') AppTag(t('خاص', 'Private'), c.accent, icon: Icons.lock_rounded),
          if (_seriesId != null) AppTag('cal_recur_tag'.tr, c.textMedium, icon: Icons.repeat_rounded),
          if (m['source_type'] == 'complaint') AppTag(t('من شكوى / طلب', 'From a request'), c.warning, icon: Icons.support_agent_rounded),
        ]),
        const SizedBox(height: AppSpace.sm),
        if (s != null && e != null) _Info(label: t('الموعد', 'When'), value: widget.student ? _stuWhen(s) : _range(s, e)),
        if (s != null && e != null && e.isAfter(s))
          _Info(label: t('المدة', 'Length'), value: appDigits(studentMinutes(e.difference(s).inMinutes))),
        if (online) _Info(label: t('المكان', 'Where'), value: t('عن بُعد', 'Online')),
        if (!online && '${m['location'] ?? ''}'.isNotEmpty)
          _Info(label: t('المكان', 'Where'), value: '${m['location']}'),
        _Info(
            label: widget.student && !owner ? 'c1_mt_from'.tr : t('المنظّم', 'Organizer'),
            value: '${asMap(m['owner'])['name'] ?? ''}',
            avatar: widget.student ? '${asMap(m['owner'])['image_url'] ?? ''}' : null),
        if (dept.isNotEmpty || org.isNotEmpty)
          _Info(
              label: t('الجهة', 'Unit'),
              value: [if (org.isNotEmpty) _name(org), if (dept.isNotEmpty) _name(dept)].join(' · ')),
        if ('${m['notes'] ?? ''}'.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          MentionText('${m['notes']}', style: appText(13, c: c.textMedium, h: 1.5)),
        ],
        if (online && m['status'] != 'cancelled' && !ended)
          if (MeetingTimeLimit.parse(m['time_limit']) case final limit?)
            if (!(owner && m['owner_plan_active'] == true)) ...[
              const SizedBox(height: AppSpace.sm),
              AppBanner(
                key: const ValueKey('meeting.free_time'),
                icon: Icons.timer_outlined,
                color: c.warning,
                text: meetingFreeNote(limit, DateTime.now().toUtc(), owner: owner),
                action: owner
                    ? ParentComponent(
                        featureKey: kPointsFeatureKey,
                        child: TextButton(
                          onPressed: _busy
                              ? null
                              : () async {
                                  // Under the daily cap with nothing left today (§14), the sheet says so up front.
                                  final usedUp = limit.hasDailyCap &&
                                      limit.windowMinutes <= 0 &&
                                      limit.minutesLeft(DateTime.now().toUtc()) <= 0;
                                  if (await showLivePlanSheet(context, reason: usedUp ? kDailyLimitReason : null) && mounted) {
                                    unawaited(_load());
                                  }
                                },
                          child: Text(t('ترقية', 'Upgrade')),
                        ),
                      )
                    : null,
              ),
            ],

        // [meeting-recording] the latest recording: status while it is made, the drive link when done
        if (online) ...[
          const SizedBox(height: AppSpace.sm),
          MeetingRecordingStatus(
            key: ValueKey('meeting_recording.${widget.meetingId}'),
            meetingId: widget.meetingId,
            initial: MeetingRecording.latestOf(m),
            refreshKey: _recordingRefresh,
            gap: 0,
          ),
        ],
        if (ended) ...[
          // a closed meeting: nothing to share or to answer any more, its record (above) and invitees stay
        ] else if (owner && online && m['status'] != 'cancelled') ...[
          const SizedBox(height: 10),
          _hostActions(context),
        ] else if (online && m['status'] != 'cancelled') ...[
          const SizedBox(height: 10),
          Align(alignment: AlignmentDirectional.centerStart, child: _sharePill(context)),
        ],
        if (!owner && my.isNotEmpty && !ended) ...[
          const SizedBox(height: AppSpace.md),
          // Stu2Schedule meet: the answer as a tinted note, then the three answers at the foot (accept first)
          _AnswerNote(text: 'sp_mt_your_answer'.tr.replaceAll('{s}', my == 'pending' ? 'sc2_not_answered'.tr : calStatusLabel(my))),
          if (widget.student && s != null && e != null && my != 'accepted') ...[
            const SizedBox(height: AppSpace.md),
            Text('c1_mt_other'.tr, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
            const SizedBox(height: AppSpace.xs),
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              for (final (i, d) in stuOtherTimes(AppTime.toZone(s)).indexed)
                AppChoiceChip(
                    key: ValueKey('meeting.other.$i'),
                    label: _stuWhen(AppTime.fromZone(d), short: true),
                    selected: _other == i,
                    onTap: () => setState(() => _other = _other == i ? null : i)),
            ]),
          ],
          const SizedBox(height: AppSpace.md),
          if (widget.student)
            _stuAnswers(my, s, e)
          else ...[
          AppButton.primary(
            key: const ValueKey('meeting.accept'),
            label: t('قبول', 'Accept'),
            icon: Icons.check_rounded,
            expand: true,
            onPressed: _busy || my == 'accepted'
                ? null
                : () => _act(() => widget.api.respond(widget.meetingId, {'status': 'accepted'}), ok: t('تم القبول', 'Accepted')),
          ),
          const SizedBox(height: AppSpace.sm),
          Row(children: [
            Expanded(
              child: AppButton.secondary(
                key: const ValueKey('meeting.propose'),
                label: t('اقترح موعداً', 'Propose a time'),
                icon: Icons.schedule_send_rounded,
                expand: true,
                onPressed: _busy ? null : _propose,
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: AppButton.danger(
                key: const ValueKey('meeting.decline'),
                label: t('اعتذار', 'Decline'),
                dangerOutline: true,
                expand: true,
                onPressed: _busy || my == 'declined'
                    ? null
                    : () => _act(() => widget.api.respond(widget.meetingId, {'status': 'declined'}), ok: t('تم الاعتذار', 'Declined')),
              ),
            ),
          ]),
          ],
        ],
        // a proposal from an invitee, as one card the organizer answers (Tea2Schedule meet); each row keeps its own
        if (owner && !ended)
          if (attendees.where((a) => '${a['status']}' == 'proposed' && _parse(a['proposed_start']) != null).firstOrNull
              case final p?) ...[
            const SizedBox(height: AppSpace.md),
            T2bProposalCard(
              name: '${asMap(p['user'])['name'] ?? ''}',
              when: _range(_parse(p['proposed_start'])!, _parse(p['proposed_end']) ?? _parse(p['proposed_start'])!),
              onAccept: _busy
                  ? null
                  : () => _act(() => widget.api.acceptProposal(widget.meetingId, asInt(p['id'])),
                      ok: t('نُقل الاجتماع للموعد المقترح', 'Moved to the proposed time')),
              onIgnore: _busy
                  ? null
                  : () => _act(() => widget.api.ignoreProposal(widget.meetingId, asInt(p['id'])), ok: 'w3_proposal_ignored'.tr),
            ),
          ],
        if (attendees.isNotEmpty) ...[
          const SizedBox(height: AppSpace.md),
          AppSectionTitle(appDigits('${t('المدعوون', 'Invitees')} (${attendees.length})'),
              subtitle: [
                for (final k in ['accepted', 'pending', 'proposed', 'declined'])
                  if (asInt(counts[k]) > 0) appDigits('${asInt(counts[k])} ${calStatusLabel(k)}'),
              ].join(t('، ', ', '))),
          for (final a in attendees) _attendee(context, a, owner),
        ],
      ],
    );
  }

  /// The sheet's actions, pinned at its foot (Tea2Schedule meet): Join now, Change time, then Cancel meeting; one row
  /// on a panel.
  Widget _foot(BuildContext context, {required bool join, required bool move}) => LayoutBuilder(builder: (context, box) {
        final a = [
          if (join) AppButton.primary(label: t('انضم الآن', 'Join now'), icon: Icons.videocam_outlined, expand: true, onPressed: _busy ? null : _join),
          if (move) AppButton.secondary(label: t('تغيير الموعد', 'Change time'), expand: true, onPressed: _busy ? null : () => _move()),
        ];
        final cancel = move
            ? AppButton.danger(
                key: const ValueKey('meeting.cancel'),
                label: t('إلغاء الاجتماع', 'Cancel meeting'),
                dangerOutline: true,
                expand: true,
                onPressed: _busy ? null : () => _cancel(context),
              )
            : null;
        Widget row(List<Widget> w) => Row(children: [
              for (final (i, x) in w.indexed) ...[if (i > 0) const SizedBox(width: AppSpace.sm), Expanded(child: x)],
            ]);
        final width = box.maxWidth / MediaQuery.textScalerOf(context).scale(1);
        if (width >= _footRowFrom) return row([...a, ?cancel]);
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (width >= _footPairFrom) row(a) else for (final (i, x) in a.indexed) ...[if (i > 0) const SizedBox(height: AppSpace.xs), x],
          if (cancel != null) ...[const SizedBox(height: AppSpace.xs), cancel],
        ]);
      });

  Future<void> _cancel(BuildContext context) async {
    final series = _seriesId, date = _occurrenceDate;
    if (series != null && date != null) {
      if (await seriesCancel(context, widget.api, seriesId: series, date: date) && context.mounted) Navigator.pop(context, true);
      return;
    }
    if (await appConfirm(context, message: t('إلغاء الاجتماع وإبلاغ المدعوين؟', 'Cancel the meeting and notify invitees?'), danger: true)) {
      await _act(() => widget.api.cancel(widget.meetingId), ok: t('أُلغي الاجتماع', 'Meeting cancelled'), close: true);
    }
  }

  Widget _attendee(BuildContext context, Map<String, dynamic> a, bool owner) {
    final c = context.colors;
    final st = '${a['status']}';
    final u = asMap(a['user']);
    final ps = _parse(a['proposed_start']), pe = _parse(a['proposed_end']);
    // one row per invitee (Tea2Schedule meet): the avatar, the name, and the answer as a pill at the end
    final tone = switch (st) {
      'accepted' => AppTone.success,
      'proposed' => AppTone.warning,
      'declined' => AppTone.danger,
      _ => AppTone.neutral,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        AppAvatar(name: ('${u['name'] ?? ''}').replaceFirst(RegExp(r'^\s*[أا]\.\s*'), ''), url: u['image_url']?.toString(), size: AppDashSize.avatarSm - AppSpace.sm),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${u['name'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
            if (ps != null && pe != null) Text(_range(ps, pe), style: AppType.meta(context)),
            if ('${a['note'] ?? ''}'.isNotEmpty) Text('${a['note']}', style: AppType.meta(context).copyWith(color: c.textLight)),
          ]),
        ),
        const SizedBox(width: AppSpace.xs),
        Flexible(child: AppStatusBadge(label: calStatusLabel(st), tone: tone, dense: true)),
        if (owner && st == 'proposed' && ps != null)
          TextButton(
            onPressed: _busy
                ? null
                : () => _act(() => widget.api.acceptProposal(widget.meetingId, asInt(a['id'])),
                    ok: t('نُقل الاجتماع للموعد المقترح', 'Moved to the proposed time')),
            child: Text(t('اعتماد', 'Use it')),
          ),
      ]),
    );
  }
}

/// Three other times a student can propose with one tap: an hour later, the next day and the one after at the same
/// clock time.
List<DateTime> stuOtherTimes(DateTime wall) => [
      DateTime(wall.year, wall.month, wall.day, wall.hour + 1, wall.minute),
      DateTime(wall.year, wall.month, wall.day + 1, wall.hour, wall.minute),
      DateTime(wall.year, wall.month, wall.day + 2, wall.hour, wall.minute),
    ];

/// "Your answer: not answered yet": the tinted note above the answers (Stu2Schedule `.sd-ans`).
class _AnswerNote extends StatelessWidget {
  const _AnswerNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final set = AppAreaScope.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md - 2, vertical: AppSpace.sm),
      decoration: BoxDecoration(color: set.tint, borderRadius: BorderRadius.circular(AppRadius.control)),
      child: Row(children: [
        Icon(Icons.schedule_rounded, size: AppIconSize.md, color: set.ink),
        const SizedBox(width: AppSpace.sm),
        Expanded(child: Text(text, style: AppType.label(context).copyWith(color: set.ink, fontWeight: FontWeight.w700))),
      ]),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.label, required this.value, this.avatar});

  /// A person's picture before the value ('' = the initial); null = no picture.
  final String? avatar;
  final String label, value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // a label at the start, the value at the end, a hairline under the row (Tea2Schedule meet)
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline))),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Flexible(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
        const SizedBox(width: AppSpace.md),
        Flexible(
          flex: 2,
          child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.end, children: [
            if (avatar != null) ...[
              AppAvatar(name: value.replaceFirst(RegExp(r'^\s*[أا]\.\s*'), ''), url: avatar!.isEmpty ? null : avatar, size: AppSpace.lg + AppSpace.xxs),
              const SizedBox(width: AppSpace.xs),
            ],
            Flexible(
              child: Text(value,
                  textAlign: TextAlign.end, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _TimePickSheet extends StatefulWidget {
  const _TimePickSheet({required this.title, required this.start, required this.end, required this.action});
  final String title, action;
  final DateTime start, end;

  @override
  State<_TimePickSheet> createState() => _TimePickSheetState();
}

class _TimePickSheetState extends State<_TimePickSheet> {
  late DateTime _s = widget.start, _e = widget.end;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.md, AppSpace.md + AppSpace.xxs),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppSheetHeader(widget.title),
          CalTimeFields(start: _s, end: _e, onChanged: (s, e) => setState(() { _s = s; _e = e; })),
          const SizedBox(height: AppSpace.md),
          AppPrimaryButton(label: widget.action, icon: Icons.check_rounded, onPressed: () => Navigator.pop(context, (_s, _e))),
        ]),
      );
}

// ═════════════════════════════════════════════════════════════════════════════
//  Into the room: a meeting's join · "Meet now"
// ═════════════════════════════════════════════════════════════════════════════

DateTime? calParseUtc(dynamic v) => _parse(v);

/// The creator may record an online meeting: the server's `can_record`; an older server (no field) → is_owner.
bool meetingCanRecord(Map<String, dynamic> m) {
  final v = m['can_record'];
  if (v is bool) return v;
  return m['is_owner'] == true && m['mode'] == 'online';
}

/// POST …/meetings/{id}/join with the student plan (live-rooms-spec §8): a 402 `live_plan_required` (the owner of a
/// student meeting over its free time) opens the plan sheet and, once subscribed, joins again (once); closing the
/// sheet stops with [LivePlanDeclined]. A 403 `meeting_time_limit` becomes a [LiveJoinMessage] with a clear text.
/// 200 → the room; 202 waiting → PreJoinPage shows "Waiting for the host…" (§4).
Future<JoinOutcome> joinMeetingWithPlan(BuildContext context, CalendarApi api, int id) async {
  try {
    return JoinOutcome.parse(await api.join(id));
  } catch (e) {
    final code = pointsErrorCode(e);
    if (code == 'meeting_time_limit') throw LiveJoinMessage(pointsCodeText(code)!);
    if (code != 'live_plan_required' || !context.mounted) rethrow;
    // `reason: daily_limit` (§14): today's free minutes are used up — the sheet's header says so.
    final reason = pointsErrorDetail(e)['reason'];
    if (!await showLivePlanSheet(context, reason: reason == null ? null : '$reason')) throw const LivePlanDeclined();
    try {
      return JoinOutcome.parse(await api.join(id));
    } catch (e2) {
      final c2 = pointsErrorCode(e2);
      if (pointsCodeText(c2) case final text?) throw LiveJoinMessage(text);
      rethrow;
    }
  }
}

/// The pre-join page of a meeting (its detail map: id, title, starts_at, owner, is_owner, mode, can_record).
/// The person presses Join there (D-106: never by itself, the quick meeting included).
Future<void> openMeetingRoom(BuildContext context,
    {required CalendarApi api, required Map<String, dynamic> meeting, bool? canRecord, bool? isHost}) async {
  final auth = context.read<MyAuthProvider>();
  final id = asInt(meeting['id']);
  // D-310: who hosts the room now (`is_host`, after a handover not always the owner); older servers: the owner.
  final owner = isHost ?? (meeting['is_host'] ?? meeting['is_owner']) == true;
  await Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => deferredPreJoin(
      args: JoinArgs(
        sessionId: -id, // not a course session: keeps the course-session calls of the room away from real ones
        roomRef: LiveRoomRef.meeting(id),
        isHost: owner, // the host runs the lobby (share link, admission) without being a "teacher"
        isOwner: meeting['is_owner'] == true || isHost == true,
        courseId: 0,
        isTeacher: false,
        canRecord: canRecord ?? meetingCanRecord(meeting), // [meeting-recording]
        userId: auth.currentUser?.id ?? -1,
        userName: auth.currentUser?.name ?? '--',
        sessionName: '${meeting['title'] ?? ''}',
        apiClient: ApiClient(),
        startsAt: _parse(meeting['starts_at']),
        endsAt: _parse(meeting['ends_at']),
        hostName: _strOrNull(asMap(meeting['owner'])['name']),
        onStart: () => joinMeetingWithPlan(context, api, id),
        onEnd: () async {},
      ),
    ),
  ));
}

String? _strOrNull(dynamic v) {
  final s = '${v ?? ''}'.trim();
  return s.isEmpty || s == 'null' ? null : s;
}

/// "Meet now" (live-rooms-spec §7): creates an online, private meeting that starts now (no title: the server names
/// it after its start) and opens its pre-join page, where the creator (the host) presses Join (D-106). Returns the
/// meeting (null when it could not be created — the person was told).
/// [courseId]: "Meet now" on a course page (D-1723) — the course's students are invited and told.
Future<Map<String, dynamic>?> startQuickMeeting(BuildContext context,
    {int? orgId, int? courseId, CalendarApi api = const RemoteCalendarApi()}) async {
  final Map<String, dynamic> m;
  try {
    m = asMap(await api.quick(orgId: orgId, courseId: courseId));
  } catch (e) {
    appToast(pointsErrorText(e), error: true);
    return null;
  }
  if (asInt(m['id']) <= 0 || !context.mounted) return m.isEmpty ? null : m;
  await openMeetingRoom(context, api: api, meeting: m, canRecord: true, isHost: true);
  return m;
}

/// The "Meet now" button (kill switch `live.quick_meeting`); [onDone] runs after the room (reload a list).
class QuickMeetingButton extends StatefulWidget {
  const QuickMeetingButton(
      {super.key, this.orgId, this.api = const RemoteCalendarApi(), this.onDone, this.fab = false, this.icon = false});
  final int? orgId;
  final CalendarApi api;
  final VoidCallback? onDone;

  /// A floating action button instead of a compact pill (lists).
  final bool fab;

  /// An icon button with a tooltip (the phone schedule's header: one floating button only, H10).
  final bool icon;

  @override
  State<QuickMeetingButton> createState() => _QuickMeetingButtonState();
}

class _QuickMeetingButtonState extends State<QuickMeetingButton> {
  bool _busy = false;

  Future<void> _go() async {
    setState(() => _busy = true);
    final m = await startQuickMeeting(context, orgId: widget.orgId, api: widget.api);
    if (!mounted) return;
    setState(() => _busy = false);
    if (m != null) widget.onDone?.call();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = t('اجتمع الآن', 'Meet now');
    return ParentComponent(
      featureKey: kQuickMeetingFeatureKey,
      child: widget.icon
          ? IconButton(
              key: const ValueKey('calendar.meet_now'),
              tooltip: label,
              onPressed: _busy ? null : _go,
              icon: _busy
                  ? SizedBox(width: AppIconSize.md, height: AppIconSize.md, child: CircularProgressIndicator(strokeWidth: 2, color: c.primary))
                  : Icon(Icons.video_call_rounded, color: appInk(context, c.primary)),
            )
          : widget.fab
          ? FloatingActionButton.extended(
              key: const ValueKey('calendar.meet_now'),
              heroTag: 'cal_meet_now',
              onPressed: _busy ? null : _go,
              // the secondary action: a light surface with the primary ink (the soft accent made white text unreadable)
              backgroundColor: c.cardBg,
              foregroundColor: c.primary,
              icon: _busy
                  ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: c.primary))
                  : const Icon(Icons.video_call_rounded),
              label: Text(label, style: appText(14, w: FontWeight.w800, c: c.primary)),
            )
          : AppPill(
              key: const ValueKey('meetings.meet_now'),
              icon: Icons.video_call_rounded,
              label: label,
              onTap: _busy ? null : _go,
            ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Complaint / request → meeting
// ═════════════════════════════════════════════════════════════════════════════

/// One tap from a complaint thread. Returns true when the meeting was created (reload the thread).
Future<bool> showComplaintMeetingSheet(BuildContext context,
        {required int orgId, required int complaintId, required String subject, CalendarApi api = const RemoteCalendarApi()}) async =>
    await showAppSheet<bool>(
        context, mode: AppSheetMode.side, (ctx) => _ComplaintMeetingForm(api: api, orgId: orgId, complaintId: complaintId, subject: subject)) ??
    false;

class _ComplaintMeetingForm extends StatefulWidget {
  const _ComplaintMeetingForm({required this.api, required this.orgId, required this.complaintId, required this.subject});
  final CalendarApi api;
  final int orgId, complaintId;
  final String subject;

  @override
  State<_ComplaintMeetingForm> createState() => _ComplaintMeetingFormState();
}

class _ComplaintMeetingFormState extends State<_ComplaintMeetingForm> {
  late DateTime _s = _nextSlot(), _e = _nextSlot().add(const Duration(minutes: 30));
  String _mode = 'offline';
  final _place = TextEditingController();
  final _note = TextEditingController();
  bool _saving = false;
  String? _error;

  static DateTime _nextSlot() {
    final n = AppTime.toZone(DateTime.now().toUtc()).add(const Duration(days: 1));
    return DateTime(n.year, n.month, n.day, 10);
  }

  @override
  void dispose() {
    _place.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() { _saving = true; _error = null; });
    try {
      await widget.api.complaintMeeting(widget.orgId, widget.complaintId, {
        'starts_at': _utcIso(_s),
        'ends_at': _utcIso(_e),
        'mode': _mode,
        if (_mode == 'offline' && _place.text.trim().isNotEmpty) 'location': _place.text.trim(),
        if (_note.text.trim().isNotEmpty) 'note': _note.text.trim(),
      });
      appToast(t('حُدّد الاجتماع وأُبلغ صاحب الطلب', 'Meeting set — the sender was notified'));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() { _saving = false; _error = calErrorText(e); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.md, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppSheetHeader(t('تحويل إلى اجتماع', 'Turn into a meeting')),
        Text(widget.subject, maxLines: 2, overflow: TextOverflow.ellipsis, style: appText(13, c: c.textMedium)),
        const SizedBox(height: AppSpace.sm),
        CalTimeFields(start: _s, end: _e, onChanged: (s, e) => setState(() { _s = s; _e = e; })),
        const SizedBox(height: AppSpace.sm),
        CalModeChoice(mode: _mode, onChanged: (m) => setState(() => _mode = m)),
        const SizedBox(height: 10),
        if (_mode == 'offline') AppField(controller: _place, label: t('المكان', 'Location')),
        if (_mode == 'offline') const SizedBox(height: 10),
        AppField(controller: _note, label: t('رسالة لصاحب الطلب (اختياري)', 'Message to the sender (optional)'), maxLines: 2),
        if (_error != null) ...[
          const SizedBox(height: 10),
          AppBanner(icon: Icons.error_outline_rounded, text: _error!, color: c.danger),
        ],
        const SizedBox(height: AppSpace.md),
        AppPrimaryButton(label: t('تحديد الاجتماع', 'Set the meeting'), icon: Icons.event_available_rounded, busy: _saving, onPressed: _saving ? null : _save),
      ]),
    );
  }
}

/// An invitee's proposed time as one card on the meeting sheet (Tea2Schedule meet): a clock, "name proposes when",
/// and the organizer's "Use this time".
class T2bProposalCard extends StatelessWidget {
  const T2bProposalCard({super.key, required this.name, required this.when, this.onAccept, this.onIgnore});

  final String name, when;
  final VoidCallback? onAccept, onIgnore;

  @override
  Widget build(BuildContext context) {
    final set = AppAreaScope.of(context);
    return Container(
      key: const ValueKey('meeting.proposal'),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: set.tint,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: set.ink.withValues(alpha: .25), width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.schedule_rounded, size: AppIconSize.md, color: set.ink),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: name, style: AppType.body(context).copyWith(color: set.ink, fontWeight: FontWeight.w700)),
                TextSpan(text: ' ${'t2_sch_proposes'.tr.replaceAll('{when}', when)}'),
              ]),
              style: AppType.body(context).copyWith(color: set.ink),
            ),
          ),
        ]),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppButton.primary(label: 't2_sch_use_proposal'.tr, size: AppButtonSize.sm, onPressed: onAccept),
          AppButton.secondary(
              key: const ValueKey('meeting.proposal.ignore'), label: 'w3_proposal_ignore'.tr, size: AppButtonSize.sm, onPressed: onIgnore),
        ]),
      ]),
    );
  }
}
