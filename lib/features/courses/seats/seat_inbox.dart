// lib/features/courses/seats/seat_inbox.dart — the teacher's seat requests, the "Seats" part of the one requests
// page (TeacherTransfersScreen):
//
//   SeatInboxController   the list, the two filters (waiting / accepted, remote / in person) and the three answers
//   SeatInboxSection      what the page draws: the filters, the seats of each course, the requests
//   SeatCourseSeats       one course's seats per mode: taken, left, waiting, "Full"        (plain values)
//   SeatRequestRow        one request: who, which course and mode, the note, the answers    (plain values)
//   SeatReasonBody        the optional reason of a decline or a release (a sheet's content)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/profile/student_open.dart';
import 'package:flutter_education_app/features/courses/seats/seat_contact_card.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart';
import 'package:flutter_education_app/features/sessions/teacher/students/course_students_logic.dart' show agoText;

String _seatsLeft(int n) => countText(n,
    ar1: 'مقعد واحد متاح', ar2: 'مقعدان متاحان', arFew: '{n} مقاعد متاحة', arMany: '{n} مقعدًا متاحًا', en1: '1 seat left', en: '{n} seats left');

String _waiting(int n) => countText(n,
    ar1: 'طلب واحد ينتظر', ar2: 'طلبان ينتظران', arFew: '{n} طلبات تنتظر', arMany: '{n} طلبًا ينتظر', en1: '1 request waiting', en: '{n} requests waiting');

String _acceptedText(int n) => countText(n,
    ar1: 'طالب واحد مقبول', ar2: 'طالبان مقبولان', arFew: '{n} طلاب مقبولون', arMany: '{n} طالبًا مقبولًا', en1: '1 student accepted', en: '{n} students accepted');

class SeatInboxController extends ChangeNotifier {
  SeatInboxController({SeatsApi? api, this.courseId}) : _api = api ?? SeatsApi();

  final SeatsApi _api;

  /// One course's requests only (the teacher's course page); null = every course.
  final int? courseId;

  SeatInbox? data;
  Object? error;
  bool loading = false;

  /// pending | accepted.
  String status = 'pending';

  /// null = both modes.
  String? mode;

  /// The requests being answered right now.
  final Set<int> busy = {};
  bool _disposed = false;

  int get pending => data?.pending ?? 0;

  Future<void> load() async {
    loading = true;
    error = null;
    _tell();
    try {
      data = await _api.inbox(status: status, mode: mode, courseId: courseId);
    } catch (e) {
      error = e;
    }
    loading = false;
    _tell();
  }

  void setStatus(String s) {
    if (s == status) return;
    status = s;
    load();
  }

  void setMode(String? m) {
    if (m == mode) return;
    mode = m;
    load();
  }

  /// accept | decline | release. Shows what went wrong (a full mode, a request answered meanwhile) and reloads either
  /// way, so the seats and the list are always the server's.
  Future<void> answer(SeatRequest r, String action, {String? reason}) async {
    if (!busy.add(r.id)) return;
    _tell();
    try {
      switch (action) {
        case 'accept':
          await _api.accept(r.id);
          showAppNotice('seat_inbox_accepted'.tr);
        case 'decline':
          await _api.decline(r.id, reason: reason);
          showAppNotice('seat_inbox_declined'.tr);
        default:
          await _api.release(r.id, reason: reason);
          showAppNotice('seat_inbox_released'.tr);
      }
    } catch (e) {
      showAppNotice(apiErrorText(ApiException.from(e)), error: true);
    }
    busy.remove(r.id);
    await load();
  }

  void _tell() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// The Seats part of the requests page: a list of widgets for the page's scroll.
class SeatInboxSection extends StatelessWidget {
  const SeatInboxSection({super.key, required this.controller});

  final SeatInboxController controller;

  Future<void> _withReason(BuildContext context, SeatRequest r, String action) async {
    final reason = await showAppSheet<String>(
        context,
        (_) => SeatReasonBody(
              title: action == 'decline' ? 'seat_decline_title'.tr : 'seat_release_title'.tr,
              confirmLabel: action == 'decline' ? 'seat_decline'.tr : 'seat_release'.tr,
              studentName: r.studentName,
              quickReasons: action == 'decline' ? seatDeclineReasons() : const [],
            ));
    if (reason == null) return; // closed without an answer
    await controller.answer(r, action, reason: reason);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final p = controller;
        final d = p.data;
        final c = context.colors;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            AppChoiceChip(
                key: const ValueKey('seat_inbox.status.pending'),
                label: 'seat_inbox_waiting'.tr,
                selected: p.status == 'pending',
                count: d == null || d.pending == 0 ? null : d.pending,
                onTap: () => p.setStatus('pending')),
            AppChoiceChip(
                key: const ValueKey('seat_inbox.status.accepted'),
                label: 'seat_inbox_accepted_tab'.tr,
                selected: p.status == 'accepted',
                onTap: () => p.setStatus('accepted')),
          ]),
          if (p.courseId == null) ...[
          const SizedBox(height: AppSpace.xs),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            AppChoiceChip(
                key: const ValueKey('seat_inbox.mode.all'), label: 'seat_inbox_all_modes'.tr, selected: p.mode == null, onTap: () => p.setMode(null)),
            for (final m in kSeatInboxModes)
              AppChoiceChip(
                  key: ValueKey('seat_inbox.mode.$m'),
                  label: seatModeLabel(m),
                  icon: seatModeIcon(m),
                  selected: p.mode == m,
                  onTap: () => p.setMode(m)),
          ]),
          ],
          const SizedBox(height: AppSpace.md),
          if (d == null && p.error != null)
            AppErrorState(message: apiErrorText(ApiException.from(p.error!)), onRetry: p.load)
          else if (d == null)
            const AppListSkeleton(items: 3, padding: EdgeInsets.zero)
          else if (d.courses.isEmpty)
            AppEmpty(icon: Icons.event_seat_outlined, title: 'seat_inbox_no_courses'.tr, message: 'seat_inbox_no_courses_sub'.tr)
          else ...[
            for (final course in d.courses)
              if (p.courseId == null || course.id == p.courseId) ...[SeatCourseSeats(course: course), const SizedBox(height: AppSpace.sm)],
            const SizedBox(height: AppSpace.xs),
            if (d.items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.lg),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.task_alt_rounded, size: AppIconSize.xl, color: c.textMedium),
                  const SizedBox(height: AppSpace.sm),
                  Text(p.status == 'pending' ? 'seat_inbox_empty'.tr : 'seat_inbox_empty_accepted'.tr,
                      textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: c.textMedium)),
                ]),
              )
            else
              for (final r in d.items) ...[
                SeatRequestRow(
                  key: ValueKey('seat_inbox.row.${r.id}'),
                  request: r,
                  busy: p.busy.contains(r.id),
                  onAccept: () => p.answer(r, 'accept'),
                  onDecline: () => _withReason(context, r, 'decline'),
                  onRelease: () => _withReason(context, r, 'release'),
                ),
                const SizedBox(height: AppSpace.sm),
              ],
          ],
        ]);
      },
    );
  }
}

/// One course's seats: a line per mode.
class SeatCourseSeats extends StatelessWidget {
  const SeatCourseSeats({super.key, required this.course});

  final SeatCourse course;

  String _line(SeatMode m) {
    final accepted = m.accepted ?? 0;
    final paid = m.paid ?? accepted; // D-2910: a seat counts once its student paid
    final parts = <String>[
      if (m.capacity == null) ...['seat_cap_no_limit'.tr, if (accepted > 0) _acceptedText(accepted)]
      else ...[
        '${appDigits('$paid')} / ${appDigits('${m.capacity}')} ${'bkr_seats_paid'.tr}',
        if (accepted > paid) _acceptedText(accepted),
        if (!m.full) _seatsLeft(m.left ?? 0),
      ],
      if (m.pending > 0) _waiting(m.pending),
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(course.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
        for (final m in course.modes) ...[
          const SizedBox(height: AppSpace.sm),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(seatModeIcon(m.mode), size: AppIconSize.md, color: c.textMedium),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(seatModeLabel(m.mode), style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
                Text(_line(m), style: AppType.meta(context)),
              ]),
            ),
            if (m.full) ...[
              const SizedBox(width: AppSpace.sm),
              AppStatusBadge(label: 'seat_full'.tr, tone: AppTone.danger, dense: true),
            ],
          ]),
        ],
      ]),
    );
  }
}

/// One request. Waiting: Accept and Decline. Accepted: "Release the seat".
class SeatRequestRow extends StatelessWidget {
  const SeatRequestRow({
    super.key,
    required this.request,
    required this.onAccept,
    required this.onDecline,
    required this.onRelease,
    this.busy = false,
    this.now,
  });

  final SeatRequest request;
  final VoidCallback onAccept, onDecline, onRelease;
  final bool busy;

  /// The clock "x ago" is measured from (tests pin it).
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = request;
    final name = r.studentName.isEmpty ? 'seat_inbox_student'.tr : r.studentName;
    final at = r.createdAt;
    final meta = [if (r.courseName.isNotEmpty) r.courseName, if (at != null) agoText(at, now ?? DateTime.now().toUtc())].join(' · ');
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          StudentTap(
              id: r.studentId,
              name: name,
              imageUrl: r.studentAvatar,
              courseId: r.courseId,
              child: AppAvatar(name: name, url: r.studentAvatar, size: AppTouch.min)),
          const SizedBox(width: AppSpace.sm),
          // the name opens the student's profile and statistics too, to read before deciding (D-2910)
          Expanded(
            child: StudentTap(
              id: r.studentId,
              name: name,
              imageUrl: r.studentAvatar,
              courseId: r.courseId,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
                if (meta.isNotEmpty) Text(meta, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              ]),
            ),
          ),
        ]),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppStatusBadge(label: seatModeLabel(r.mode), icon: seatModeIcon(r.mode), tone: switch (r.mode) { 'in_person' => AppTone.brand, 'home' => AppTone.warning, _ => AppTone.info }),
          if (r.accepted) AppStatusBadge(label: 'seat_status_accepted'.tr, tone: AppTone.success),
        ]),
        if (r.note != null) ...[
          const SizedBox(height: AppSpace.sm),
          Text(r.note!, style: AppType.body(context).copyWith(color: c.textDark)),
        ],
        if (r.contact != null) ...[
          const SizedBox(height: AppSpace.sm),
          SeatContactCard(contact: r.contact!, title: r.mode == 'home' ? null : 'bkr_contact_card_title'.tr),
        ] else if ((r.studentPhone ?? '').isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          SeatContactCard(contact: SeatContact(name: name, phone: r.studentPhone!), title: 'bkr_contact_card_title'.tr),
        ],
        const SizedBox(height: AppSpace.md),
        if (r.pending)
          Row(children: [
            Expanded(
              child: AppButton.secondary(
                  key: ValueKey('seat_inbox.decline.${r.id}'), label: 'seat_decline'.tr, expand: true, onPressed: busy ? null : onDecline),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: AppButton.primary(
                  key: ValueKey('seat_inbox.accept.${r.id}'), label: 'seat_accept'.tr, expand: true, busy: busy, onPressed: busy ? null : onAccept),
            ),
          ])
        else if (r.accepted)
          AppButton.ghost(
              key: ValueKey('seat_inbox.release.${r.id}'), label: 'seat_release'.tr, expand: true, busy: busy, onPressed: busy ? null : onRelease),
      ]),
    );
  }
}

/// The ready reasons of a decline: one tap fills the field, so a teacher rarely types (fx1228).
List<String> seatDeclineReasons() => ['tq_reason_times'.tr, 'tq_reason_full'.tr, 'tq_reason_far'.tr, 'tq_reason_subject'.tr];

/// The reason of a decline or a release: optional. Pops the text ('' = no reason), or null on Cancel.
class SeatReasonBody extends StatefulWidget {
  const SeatReasonBody({super.key, required this.title, required this.confirmLabel, this.studentName, this.quickReasons = const []});

  final String title, confirmLabel;
  final String? studentName;

  /// Ready reasons above the field (a decline); a tap writes one, a second tap clears it.
  final List<String> quickReasons;

  @override
  State<SeatReasonBody> createState() => _SeatReasonBodyState();
}

class _SeatReasonBodyState extends State<SeatReasonBody> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetContent(
      title: widget.title,
      subtitle: (widget.studentName ?? '').isEmpty ? null : widget.studentName,
      icon: Icons.event_seat_outlined,
      tone: AppTone.danger,
      footer: Row(children: [
        Expanded(child: AppButton.secondary(label: 'cancel'.tr, expand: true, onPressed: () => Navigator.pop(context))),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: AppButton.danger(
            key: const ValueKey('seat_inbox.reason_confirm'),
            label: widget.confirmLabel,
            expand: true,
            onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
          ),
        ),
      ]),
      children: [
        if (widget.quickReasons.isNotEmpty) ...[
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final (i, r) in widget.quickReasons.indexed)
              AppChoiceChip(
                key: ValueKey('seat_inbox.reason.quick.$i'),
                label: r,
                selected: _ctrl.text.trim() == r,
                onTap: () => setState(() => _ctrl.text = _ctrl.text.trim() == r ? '' : r),
              ),
          ]),
          const SizedBox(height: AppSpace.md),
        ],
        AppField(
          key: const ValueKey('seat_inbox.reason'),
          controller: _ctrl,
          label: 'seat_reason_label'.tr,
          hint: 'seat_reason_hint'.tr,
          maxLines: 3,
          maxLength: 300,
        ),
        const SizedBox(height: AppSpace.sm),
      ],
    );
  }
}
