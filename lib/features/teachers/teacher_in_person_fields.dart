// lib/features/teachers/teacher_in_person_fields.dart — where a teacher teaches in person (server 0227): the place
// students see on the profile (city / area) and the exact address, which only students whose seat request was
// accepted get. Plain values: the wizard owns the controllers.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';

class TeacherInPersonFields extends StatelessWidget {
  const TeacherInPersonFields({super.key, required this.place, required this.address, this.enabled = true});

  final TextEditingController place, address;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppField(
        key: const ValueKey('teacher.wizard.inperson_place'),
        controller: place,
        label: 'seat_tp_place'.tr,
        hint: 'seat_tp_place_hint'.tr,
        icon: Icons.place_outlined,
        maxLength: 160,
        enabled: enabled,
      ),
      const SizedBox(height: AppSpace.md),
      AppField(
        key: const ValueKey('teacher.wizard.inperson_address'),
        controller: address,
        label: 'seat_tp_address'.tr,
        hint: 'seat_tp_address_hint'.tr,
        helper: 'seat_tp_address_help'.tr,
        icon: Icons.lock_outline_rounded,
        maxLines: 2,
        maxLength: 300,
        enabled: enabled,
      ),
    ]);
  }
}
