// lib/features/courses/seats/seat_plan_section.dart — the course form's "Seats" block (plain values, no provider):
// one switch, "Students join by request", and under it a seat count for each mode the course offers (the modes come
// from the delivery choice above it). Remote: empty = no limit. In person: a number is required.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart';

/// The bilingual text of the server's 422 `capacity_in_person_required` (and the wizard's own check).
String seatInPersonRequiredText() => 'seat_cap_in_person_required'.tr;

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
  });

  /// online | in_person | both: which seat fields are drawn.
  final String deliveryMode;
  final bool byRequest;
  final ValueChanged<bool> onByRequest;
  final int? capacityOnline, capacityInPerson;

  /// (mode, seats): null = the field was emptied.
  final void Function(String mode, int? seats) onCapacity;

  /// The save was refused for want of the in-person number: the field says so while it is empty.
  final bool inPersonMissing;

  @override
  State<CourseSeatPlanSection> createState() => _CourseSeatPlanSectionState();
}

class _CourseSeatPlanSectionState extends State<CourseSeatPlanSection> {
  late final _ctrl = {
    'online': TextEditingController(text: _text(widget.capacityOnline)),
    'in_person': TextEditingController(text: _text(widget.capacityInPerson)),
  };

  static String _text(int? n) => n == null ? '' : '$n';

  int? _value(String mode) => mode == 'in_person' ? widget.capacityInPerson : widget.capacityOnline;

  @override
  void didUpdateWidget(CourseSeatPlanSection old) {
    super.didUpdateWidget(old);
    // the course's detail arrived after the first build (an edit): show its numbers
    for (final m in kSeatModes) {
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

  Widget _field(BuildContext context, String mode) {
    final inPerson = mode == 'in_person';
    final missing = inPerson && widget.inPersonMissing && widget.capacityInPerson == null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppNumberField.plain(
        key: ValueKey('course_seats.capacity.$mode'),
        controller: _ctrl[mode],
        label: inPerson ? 'seat_cap_in_person'.tr : 'seat_cap_online'.tr,
        hint: inPerson ? null : 'seat_cap_no_limit'.tr,
        min: 1,
        max: 100000,
        required: inPerson,
        unit: 'seat_unit'.tr,
        helper: inPerson ? null : 'seat_cap_online_help'.tr,
        onChanged: (v) => widget.onCapacity(mode, v == null || v < 1 ? null : v.toInt()),
      ),
      if (missing)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: Text(seatInPersonRequiredText(), style: AppType.meta(context).copyWith(color: context.colors.danger)),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final modes = seatModesOf(widget.deliveryMode);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppSwitchTile(
        key: const ValueKey('course_seats.by_request'),
        icon: Icons.event_seat_outlined,
        title: 'seat_plan_switch'.tr,
        subtitle: 'seat_plan_switch_sub'.tr,
        value: widget.byRequest,
        onChanged: widget.onByRequest,
      ),
      if (widget.byRequest) ...[
        const SizedBox(height: AppSpace.sm),
        LayoutBuilder(builder: (context, box) {
          final fields = [for (final m in modes) _field(context, m)];
          if (fields.length < 2 || box.maxWidth < AppWidth.form.max) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < fields.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.md), fields[i]],
            ]);
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < fields.length; i++) ...[if (i > 0) const SizedBox(width: AppSpace.md), Expanded(child: fields[i])],
          ]);
        }),
        const SizedBox(height: AppSpace.sm),
        Text('seat_plan_note'.tr, style: AppType.meta(context)),
      ],
    ]);
  }
}
