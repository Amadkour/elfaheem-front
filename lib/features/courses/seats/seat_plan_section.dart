// lib/features/courses/seats/seat_plan_section.dart — the course form's "Seats" block (plain values, no provider):
// one switch, "Students join by request", and under it one card per mode the course offers (remote, the centre, home
// visits; the modes come from the delivery and place choices): "No limit | A set number" and a stepper when set, then
// how a request is accepted (at once while a seat is free, or by me; a home visit always by me). Remote: an empty
// number = no limit. A home visit always goes through a request, so the switch is on and fixed while one is offered.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

/// The bilingual text of the server's 422 `capacity_in_person_required` (and the wizard's own check, D-2470).
String seatInPersonRequiredText() => 'ip_seats_required'.tr;

/// The seat modes of a delivery choice and an in-person place: `online`, `in_person` (the centre), `home`.
List<String> seatPlanModes(String deliveryMode, String inPersonPlace) {
  final inPerson = deliveryMode != 'online';
  return [
    if (deliveryMode != 'in_person') 'online',
    if (inPerson && inPersonPlace != 'home') 'in_person',
    if (inPerson && inPersonPlace != 'center') 'home',
  ];
}

class CourseSeatPlanSection extends StatefulWidget {
  const CourseSeatPlanSection({
    super.key,
    required this.deliveryMode,
    required this.byRequest,
    required this.onByRequest,
    required this.capacityOnline,
    required this.capacityInPerson,
    required this.onCapacity,
    this.inPersonMissing = false,
    this.inPersonPlace = 'center',
    this.capacityHome,
    this.limited = const {},
    this.onLimited,
    this.autoAccept = false,
    this.onAutoAccept,
    this.inPersonElsewhere = false,
  });

  /// The in-person seats are asked with the place (the wizard's first step, D-2470): this block draws the remote card
  /// alone, and an in-person course has requests on and fixed (its set number turns them on).
  final bool inPersonElsewhere;

  /// online | in_person | both, and center | home | both: which seat cards are drawn.
  final String deliveryMode, inPersonPlace;
  final bool byRequest;
  final ValueChanged<bool> onByRequest;
  final int? capacityOnline, capacityInPerson, capacityHome;

  /// (mode, seats): null = the field was emptied.
  final void Function(String mode, int? seats) onCapacity;

  /// The save was refused for want of a number: a set-number field says so while it is empty.
  final bool inPersonMissing;

  /// Per mode: "a set number" chosen. A mode not in the map: in person = set, the others = no limit.
  final Map<String, bool> limited;

  /// Null: the "No limit | A set number" choice is not drawn (a plain number field, as before).
  final void Function(String mode, bool limited)? onLimited;

  /// Requests take a free seat at once. [onAutoAccept] null: the acceptance choice is not drawn.
  final bool autoAccept;
  final ValueChanged<bool>? onAutoAccept;

  @override
  State<CourseSeatPlanSection> createState() => _CourseSeatPlanSectionState();
}

class _CourseSeatPlanSectionState extends State<CourseSeatPlanSection> {
  late final _ctrl = {
    'online': TextEditingController(text: _text(widget.capacityOnline)),
    'in_person': TextEditingController(text: _text(widget.capacityInPerson)),
    'home': TextEditingController(text: _text(widget.capacityHome)),
  };

  static String _text(int? n) => n == null ? '' : '$n';

  int? _value(String mode) => switch (mode) {
        'in_person' => widget.capacityInPerson,
        'home' => widget.capacityHome,
        _ => widget.capacityOnline,
      };

  bool _limited(String mode) => widget.limited[mode] ?? mode == 'in_person';

  bool get _homeOffered => seatPlanModes(widget.deliveryMode, widget.inPersonPlace).contains('home');

  /// The switch is on and fixed: a home visit is always a request; with [inPersonElsewhere], so is every in-person
  /// course (its available seats are a set number).
  bool get _forced => _homeOffered || (widget.inPersonElsewhere && widget.deliveryMode != 'online');

  @override
  void didUpdateWidget(CourseSeatPlanSection old) {
    super.didUpdateWidget(old);
    // the course's detail arrived after the first build (an edit): show its numbers
    for (final m in _ctrl.keys) {
      final c = _ctrl[m]!;
      if (int.tryParse(c.text.trim()) != _value(m)) c.text = _text(_value(m));
    }
  }

  @override
  void dispose() {
    for (final c in _ctrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _label(String mode) => switch (mode) {
        'in_person' => widget.inPersonPlace == 'both' ? 'r2_seat_cap_center'.tr : 'seat_cap_in_person'.tr,
        'home' => 'r2_seat_cap_home'.tr,
        _ => 'seat_cap_online'.tr,
      };

  IconData _icon(String mode) => switch (mode) {
        'in_person' => Icons.storefront_outlined,
        'home' => Icons.directions_walk_rounded,
        _ => Icons.videocam_outlined,
      };

  /// The plain number field of the old block (no "No limit | A set number" choice).
  Widget _plainField(BuildContext context, String mode) {
    final inPerson = mode != 'online';
    final missing = inPerson && widget.inPersonMissing && _value(mode) == null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppNumberField.plain(
        key: ValueKey('course_seats.capacity.$mode'),
        controller: _ctrl[mode],
        label: _label(mode),
        hint: inPerson ? null : 'seat_cap_no_limit'.tr,
        min: 1,
        max: 100000,
        required: inPerson,
        unit: 'seat_unit'.tr,
        helper: inPerson ? null : 'seat_cap_online_help'.tr,
        onChanged: (v) => widget.onCapacity(mode, v == null || v < 1 ? null : v.toInt()),
      ),
      if (missing) _missingLine(context),
    ]);
  }

  Widget _missingLine(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.xs),
        child: Text(seatInPersonRequiredText(), style: AppType.meta(context).copyWith(color: context.colors.danger)),
      );

  /// One mode's card: its name, "No limit | A set number" and the stepper while a number is set.
  Widget _modeCard(BuildContext context, String mode) {
    final c = context.colors;
    final limited = _limited(mode);
    final missing = mode != 'online' && limited && widget.inPersonMissing && _value(mode) == null;
    return Container(
      key: ValueKey('course_seats.mode.$mode'),
      padding: AppSpace.card,
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: missing ? c.danger : c.kit.line, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          ExcludeSemantics(child: Icon(_icon(mode), size: AppIconSize.md, color: c.primary)),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text(_label(mode), style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: AppSpace.sm),
        AppTabs(
          key: ValueKey('course_seats.limit.$mode'),
          expand: true,
          items: [AppTabItem('r2_seat_unlimited'.tr), AppTabItem('r2_seat_fixed'.tr)],
          index: limited ? 1 : 0,
          onChanged: (i) => widget.onLimited!(mode, i == 1),
        ),
        if (limited) ...[
          const SizedBox(height: AppSpace.sm),
          AppNumberField(
            key: ValueKey('course_seats.capacity.$mode'),
            controller: _ctrl[mode],
            label: 'r2_seat_count'.tr,
            hint: mode == 'online' ? 'seat_cap_no_limit'.tr : null,
            min: 1,
            max: 100000,
            required: mode != 'online',
            onChanged: (v) => widget.onCapacity(mode, v == null || v < 1 ? null : v.toInt()),
          ),
          if (missing) _missingLine(context),
        ],
      ]),
    );
  }

  /// "Acceptance": at once while a seat is free, or by me; a home visit is always by me (a fixed line).
  Widget _acceptance(BuildContext context, List<String> modes) {
    final c = context.colors;
    final others = modes.any((m) => m != 'home');
    return Column(key: const ValueKey('course_seats.acceptance'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Semantics(header: true, child: Text('r2_seat_accept_title'.tr, style: AppType.section(context))),
      const SizedBox(height: AppSpace.sm),
      if (others)
        AppTabs(
          key: const ValueKey('course_seats.auto_accept'),
          expand: true,
          items: [AppTabItem('r2_seat_accept_auto'.tr), AppTabItem('r2_seat_accept_me'.tr)],
          index: widget.autoAccept ? 0 : 1,
          onChanged: (i) => widget.onAutoAccept!(i == 0),
        ),
      if (others) ...[
        const SizedBox(height: AppSpace.xs),
        Text(widget.autoAccept ? 'r2_seat_accept_auto_sub'.tr : 'r2_seat_accept_me_sub'.tr, style: AppType.meta(context)),
      ],
      if (modes.contains('home')) ...[
        if (others) const SizedBox(height: AppSpace.sm),
        Row(key: const ValueKey('course_seats.home_fixed'), crossAxisAlignment: CrossAxisAlignment.start, children: [
          ExcludeSemantics(child: Icon(Icons.verified_user_outlined, size: AppIconSize.md, color: c.textMedium)),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text('r2_seat_home_always'.tr, style: AppType.meta(context))),
        ]),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final modes = seatPlanModes(widget.deliveryMode, widget.inPersonPlace);
    final cards = widget.inPersonElsewhere ? modes.where((m) => m == 'online').toList() : modes;
    final forced = _forced;
    final on = widget.byRequest || forced;
    final plain = widget.onLimited == null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppSwitchTile(
        key: const ValueKey('course_seats.by_request'),
        icon: Icons.event_seat_outlined,
        title: 'seat_plan_switch'.tr,
        subtitle: _homeOffered
            ? 'r2_seat_forced_home'.tr
            : forced
                ? 'ip_seat_forced_center'.tr
                : 'seat_plan_switch_sub'.tr,
        value: on,
        onChanged: forced ? null : widget.onByRequest,
      ),
      if (on) ...[
        if (cards.isNotEmpty) const SizedBox(height: AppSpace.sm),
        if (cards.isNotEmpty) LayoutBuilder(builder: (context, box) {
          final fields = [for (final m in cards) plain ? _plainField(context, m) : _modeCard(context, m)];
          if (fields.length < 2 || box.maxWidth < AppWidth.form.max) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < fields.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.md), fields[i]],
            ]);
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < fields.length; i++) ...[if (i > 0) const SizedBox(width: AppSpace.md), Expanded(child: fields[i])],
          ]);
        }),
        if (widget.onAutoAccept != null) ...[
          const SizedBox(height: AppSpace.lg),
          _acceptance(context, modes),
        ],
        const SizedBox(height: AppSpace.sm),
        Text('seat_plan_note'.tr, style: AppType.meta(context)),
      ],
    ]);
  }
}
