// lib/features/courses/seats/seat_request_sheet.dart — the student's side of a course that is joined by request:
//
//   showSeatRequestSheet(context, courseId:, courseTitle:)   loads the plan and shows ONE of three states:
//       ask       the class times (the course's weekly schedule), pick remote or in person (only the offered modes;
//                 a full one says "Full" and cannot be picked), an optional short note, Next: the student's details
//                 (name + phone on every mode, the address too for a home visit, D-2910), Send
//       waiting   the request, when it was sent, Cancel
//       accepted  "Your seat is ready", the in-person address when there is one, Continue (and "Give up my seat")
//   It resolves true when the student may go on to the course's EXISTING enrol / payment flow: the request is
//   accepted and they tapped Continue, or the course is no longer joined by request. Anything else resolves false.
//
//   SeatRequestBody   the three states from plain values (what the layout harness draws)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart' show MyAuthProvider;
import 'package:flutter_education_app/features/courses/course_price_tag.dart' show coursePriceLabel;
import 'package:flutter_education_app/features/courses/course_space/course_space_parts.dart' show CourseScheduleChips;
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart' show CourseSchedule;
import 'package:flutter_education_app/features/courses/seats/seat_contact_form.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrencyX;
import 'package:provider/provider.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart';

/// See the file header. False when the kill switch is off is never needed: the caller asks only while it is on.
Future<bool> showSeatRequestSheet(BuildContext context,
    {required Object courseId, required String courseTitle, SeatsApi? api, List<CourseSchedule> schedules = const []}) async {
  final go = await showAppSheet<bool>(context,
      (_) => _SeatRequestSheet(courseId: courseId, courseTitle: courseTitle, api: api ?? SeatsApi(), schedules: schedules));
  return go == true;
}

class _SeatRequestSheet extends StatefulWidget {
  const _SeatRequestSheet({required this.courseId, required this.courseTitle, required this.api, this.schedules = const []});

  final Object courseId;
  final String courseTitle;
  final SeatsApi api;
  final List<CourseSchedule> schedules;

  @override
  State<_SeatRequestSheet> createState() => _SeatRequestSheetState();
}

class _SeatRequestSheetState extends State<_SeatRequestSheet> {
  final _note = TextEditingController();
  SeatPlan? _plan;
  Object? _error;
  String? _mode;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final plan = await widget.api.plan(widget.courseId);
      if (!mounted) return;
      // not by request any more (the teacher or the platform switched it off), or already inside: the usual flow
      if (!plan.enabled || plan.enrolled) return Navigator.of(context).pop(true);
      final free = [for (final m in plan.modes) if (!m.soldOut) m.mode];
      setState(() {
        _plan = plan;
        _mode = free.length == 1 ? free.first : (free.contains(_mode) ? _mode : null);
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _run(Future<void> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await job();
    } catch (e) {
      showAppNotice(apiErrorText(ApiException.from(e)), error: true);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await _load(); // a refusal (the mode just filled, the request was just answered) shows the fresh state
  }

  /// The account's own name and phone, to prefill the home-visit form (nothing when there is no signed-in user).
  (String, String, String?) _me() {
    try {
      final u = Provider.of<MyAuthProvider>(context, listen: false).currentUser;
      return (u?.name ?? '', u?.phone ?? '', u?.country);
    } catch (_) {
      return ('', '', null);
    }
  }

  Future<void> _send() async {
    final needs = _plan?.modes.any((m) => m.mode == _mode && m.needsContact) ?? false;
    // every request carries the student's details (D-2910): name + phone, and the address for a home visit
    final me = _me();
    final contact = await showSeatContactForm(context,
        prefillName: me.$1, prefillPhone: me.$2, country: me.$3, subtitle: widget.courseTitle, addressRequired: needs);
    if (contact == null || !mounted) return; // closed the form: nothing is sent
    var goOn = false;
    await _run(() async {
      final r = await widget.api.send(widget.courseId, mode: _mode!, note: _note.text, contact: contact);
      // taken at once (auto-accept): straight on to the course's join / payment step
      goOn = r.accepted;
      showAppNotice((goOn ? 'r2_seat_taken_notice' : 'seat_sent_notice').tr);
    });
    if (goOn && mounted) Navigator.of(context).pop(true);
  }

  /// The student edits their home-visit details while the request is open.
  Future<void> _editContact() async {
    final mine = _plan?.myRequest;
    if (mine == null) return;
    final me = _me();
    final next = await showSeatContactForm(context,
        initial: mine.contact,
        prefillName: me.$1,
        prefillPhone: me.$2,
        country: me.$3,
        subtitle: widget.courseTitle,
        editing: true,
        addressRequired: mine.mode == 'home');
    if (next == null || !mounted) return;
    await _run(() async {
      await widget.api.updateContact(widget.courseId, next);
      showAppNotice('r2_seat_contact_saved'.tr);
    });
  }

  Future<void> _cancel() async {
    final accepted = _plan?.myRequest?.accepted ?? false;
    if (!await appConfirm(context,
        message: accepted ? 'seat_giveup_confirm'.tr : 'seat_cancel_confirm'.tr, danger: true, confirmLabel: 'seat_cancel_yes'.tr, cancelLabel: 'ds_back'.tr)) {
      return;
    }
    await _run(() async {
      await widget.api.cancel(widget.courseId);
      _note.clear();
      showAppNotice('seat_cancelled_notice'.tr);
    });
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    if (plan == null) {
      return AppSheetContent(
        title: 'seat_sheet_title'.tr,
        subtitle: widget.courseTitle,
        icon: Icons.event_seat_outlined,
        children: [
          if (_error != null)
            AppErrorState(message: apiErrorText(ApiException.from(_error!)), onRetry: _load, compact: true)
          else
            const AppListSkeleton(items: 2, withAvatar: false, padding: EdgeInsets.zero),
          const SizedBox(height: AppSpace.md),
        ],
      );
    }
    return SeatRequestBody(
      courseTitle: widget.courseTitle,
      plan: plan,
      mode: _mode,
      note: _note,
      busy: _busy,
      onMode: (m) => setState(() => _mode = m),
      onSend: _send,
      onCancel: _cancel,
      onContinue: () => Navigator.of(context).pop(true),
      onEditContact: _editContact,
      schedules: widget.schedules,
    );
  }
}

/// The sheet's three states from plain values.
class SeatRequestBody extends StatelessWidget {
  const SeatRequestBody({
    super.key,
    required this.courseTitle,
    required this.plan,
    required this.mode,
    required this.note,
    required this.onMode,
    required this.onSend,
    required this.onCancel,
    required this.onContinue,
    this.onEditContact,
    this.busy = false,
    this.schedules = const [],
  });

  final String courseTitle;

  /// The course's weekly class times, shown while the student asks (empty = none set).
  final List<CourseSchedule> schedules;
  final SeatPlan plan;

  /// The mode picked (the ask state).
  final String? mode;
  final TextEditingController note;
  final ValueChanged<String> onMode;
  final VoidCallback onSend, onCancel, onContinue;

  /// A home-visit request edits its details from the waiting / accepted states; null hides the button.
  final VoidCallback? onEditContact;
  final bool busy;

  Widget _editButton() => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.sm),
        child: AppButton.secondary(
            key: const ValueKey('seat_request.edit_contact'), label: 'r2_seat_edit_contact'.tr, expand: true, onPressed: busy ? null : onEditContact),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mine = plan.myRequest;
    if (mine != null && mine.accepted) {
      final addr = mine.address;
      return AppSheetContent(
        title: 'seat_accepted_title'.tr,
        subtitle: courseTitle,
        icon: Icons.check_circle_outline_rounded,
        tone: AppTone.success,
        footer: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          AppButton.primary(
              key: const ValueKey('seat_request.continue'), label: 'seat_accepted_continue'.tr, expand: true, onPressed: busy ? null : onContinue),
          const SizedBox(height: AppSpace.xs),
          AppButton.ghost(key: const ValueKey('seat_request.giveup'), label: 'seat_giveup'.tr, expand: true, busy: busy, onPressed: busy ? null : onCancel),
        ]),
        children: [
          Text('seat_accepted_body'.tr, style: AppType.body(context)),
          const SizedBox(height: AppSpace.md),
          _Fact(icon: seatModeIcon(mine.mode), label: 'seat_fact_mode'.tr, value: seatModeLabel(mine.mode)),
          if (mine.mode == 'in_person' && (plan.place ?? '').isNotEmpty)
            _Fact(icon: Icons.map_outlined, label: 'seat_fact_place'.tr, value: plan.place!),
          if (addr != null) _Fact(icon: Icons.home_work_outlined, label: 'seat_fact_address'.tr, value: addr),
          if (mine.mode == 'home' && mine.contact != null)
            _Fact(icon: Icons.home_work_outlined, label: 'seat_fact_address'.tr, value: mine.contact!.address),
          if ((mine.mode == 'home' || mine.contact != null) && onEditContact != null) _editButton(),
          const SizedBox(height: AppSpace.sm),
        ],
      );
    }
    if (mine != null && mine.pending) {
      final at = mine.createdAt;
      return AppSheetContent(
        title: 'seat_waiting_title'.tr,
        subtitle: courseTitle,
        icon: Icons.hourglass_top_rounded,
        tone: AppTone.warning,
        footer: AppButton.danger(
            key: const ValueKey('seat_request.cancel'), label: 'seat_cancel_request'.tr, expand: true, busy: busy, onPressed: busy ? null : onCancel),
        children: [
          Text('seat_waiting_body'.tr, style: AppType.body(context)),
          const SizedBox(height: AppSpace.md),
          _Fact(icon: seatModeIcon(mine.mode), label: 'seat_fact_mode'.tr, value: seatModeLabel(mine.mode)),
          if (at != null) _Fact(icon: Icons.schedule_rounded, label: 'seat_fact_sent'.tr, value: AppTime.dateTime(at)),
          if (mine.note != null) _Fact(icon: Icons.notes_rounded, label: 'seat_fact_note'.tr, value: mine.note!),
          if (mine.mode == 'home' && mine.contact != null)
            _Fact(icon: Icons.home_work_outlined, label: 'seat_fact_address'.tr, value: mine.contact!.address),
          if ((mine.mode == 'home' || mine.contact != null) && onEditContact != null) _editButton(),
          const SizedBox(height: AppSpace.sm),
        ],
      );
    }
    final allFull = plan.modes.isNotEmpty && plan.modes.every((m) => m.soldOut);
    final currency = AppCurrencyX.fromCode(plan.currency);
    final closed = mine == null
        ? null
        : switch (mine.status) {
            'declined' => 'seat_last_declined'.tr,
            'released' => 'seat_last_released'.tr,
            _ => null,
          };
    return AppSheetContent(
      title: 'seat_sheet_title'.tr,
      subtitle: courseTitle,
      icon: Icons.event_seat_outlined,
      footer: AppButton.primary(
        key: const ValueKey('seat_request.send'),
        label: 'r2_seat_next'.tr,
        expand: true,
        busy: busy,
        onPressed: busy || mode == null || allFull ? null : onSend,
      ),
      children: [
        if (closed != null) ...[
          AppBanner(icon: Icons.info_outline_rounded, color: c.warning, text: mine?.reason == null ? closed : '$closed\n${mine!.reason}'),
          const SizedBox(height: AppSpace.md),
        ],
        if (schedules.isNotEmpty) ...[
          Semantics(header: true, child: Text('bkr_schedule_title'.tr, style: AppType.section(context))),
          const SizedBox(height: AppSpace.xs),
          CourseScheduleChips(key: const ValueKey('seat_request.schedule'), schedules: schedules),
          const SizedBox(height: AppSpace.md),
        ],
        Text(allFull ? 'seat_all_full'.tr : 'seat_pick_mode'.tr, style: AppType.body(context)),
        const SizedBox(height: AppSpace.sm),
        for (final (i, m) in plan.modes.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpace.sm),
          SeatModeOption(
            key: ValueKey('seat_request.mode.${m.mode}'),
            mode: m,
            place: plan.place,
            selected: mode == m.mode && !m.soldOut,
            priceLabel: m.price == null ? null : (m.isFree || m.price == 0 ? 'free'.tr : coursePriceLabel(currency, m.price!)),
            onTap: m.soldOut || busy ? null : () => onMode(m.mode),
          ),
        ],
        if (!allFull) ...[
          const SizedBox(height: AppSpace.md),
          AppField(
            key: const ValueKey('seat_request.note'),
            controller: note,
            label: 'seat_note_label'.tr,
            hint: 'seat_note_hint'.tr,
            maxLines: 2,
            maxLength: 300,
            enabled: !busy,
          ),
        ],
        const SizedBox(height: AppSpace.sm),
      ],
    );
  }
}

/// One mode as a radio card: its icon and name, one line (the place of the in-person mode), and "Full" when it has
/// no seat left (then it cannot be picked).
class SeatModeOption extends StatelessWidget {
  const SeatModeOption({super.key, required this.mode, required this.selected, required this.onTap, this.place, this.priceLabel});

  final SeatMode mode;
  final bool selected;
  final VoidCallback? onTap;
  final String? place;

  /// The price in this place, already formatted; null = not sent (an older server).
  final String? priceLabel;

  static String _few(int? n) => n == null
      ? 'r2_seat_few'.tr
      : countText(n,
          ar1: 'باقي مقعد واحد', ar2: 'باقي مقعدين', arFew: 'باقي {n} مقاعد', arMany: 'باقي {n} مقعد', en1: '1 seat left', en: '{n} seats left');

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final full = mode.soldOut;
    final sub = switch (mode.mode) {
      'in_person' => (place ?? '').isNotEmpty ? place! : 'seat_mode_in_person_sub'.tr,
      'home' => 'r2_seat_mode_home_sub'.tr,
      _ => 'seat_mode_online_sub'.tr,
    };
    final radius = BorderRadius.circular(AppRadius.tile);
    return Semantics(
      button: true,
      selected: selected,
      enabled: !full,
      inMutuallyExclusiveGroup: true,
      child: Material(
          color: selected ? Color.lerp(c.cardBg, set.tint, .5) : c.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: selected ? set.a : c.kit.line, width: AppBorder.strong),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: AppSpace.card,
                child: Row(children: [
                  Icon(seatModeIcon(mode.mode), size: AppIconSize.lg, color: selected ? set.a : (full ? c.kit.line : c.textMedium)),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(seatModeCardLabel(mode.mode),
                          style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700, color: full ? c.textMedium : null)),
                      const SizedBox(height: AppSpace.xxs),
                      Text(sub, style: AppType.meta(context)),
                      if (priceLabel != null) ...[
                        const SizedBox(height: AppSpace.xxs),
                        Text(priceLabel!, style: AppType.bodyStrong(context).copyWith(color: full ? c.textMedium : c.textDark)),
                      ],
                    ]),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  if (full)
                    AppStatusBadge(label: 'seat_full'.tr, tone: AppTone.danger, dense: true)
                  else ...[
                    if (mode.availability != null)
                      Flexible(
                        child: AppStatusBadge(
                            label: mode.chip == 'few' ? _few(mode.left) : 'r2_seat_open'.tr,
                            tone: mode.chip == 'few' ? AppTone.warning : AppTone.success,
                            dense: true),
                      ),
                    const SizedBox(width: AppSpace.xs),
                    Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                        size: AppIconSize.lg, color: selected ? set.a : c.kit.line),
                  ],
                ]),
              ),
            ),
          ),
      ),
    );
  }
}

/// "Label: value" with a small icon; the value wraps.
class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label, value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: AppIconSize.md, color: c.textMedium),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: AppType.meta(context)),
            Text(value, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
          ]),
        ),
      ]),
    );
  }
}
