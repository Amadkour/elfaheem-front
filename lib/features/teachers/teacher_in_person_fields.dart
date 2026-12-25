// lib/features/teachers/teacher_in_person_fields.dart — where a teacher teaches in person (server 0227): the place
// students see on the profile (city / area) and the exact address, which only students whose seat request was
// accepted get. Plain values: the wizard owns the controllers. The address is the default centre location of the
// teacher's new centre packages (package_wizard.dart), and can be picked on the map.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/map_picker/app_map_picker.dart' show showAppMapPicker;
import 'package:flutter_education_app/design/map_picker/maps_config.dart' show MapsConfig;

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
      ListenableBuilder(
        listenable: MapsConfig.instance,
        builder: (context, _) => AppField(
          key: const ValueKey('teacher.wizard.inperson_address'),
          controller: address,
          label: 'seat_tp_address'.tr,
          hint: 'seat_tp_address_hint'.tr,
          helper: 'seat_tp_address_help'.tr,
          icon: Icons.lock_outline_rounded,
          maxLines: 2,
          maxLength: 300,
          enabled: enabled,
          suffix: enabled && MapsConfig.instance.available
              ? IconButton(
                  key: const ValueKey('teacher.wizard.inperson_map'),
                  tooltip: 'pkg_pick_on_map'.tr,
                  constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
                  onPressed: () async {
                    final r = await showAppMapPicker(context, typed: address.text);
                    if (r != null && context.mounted) address.text = r.address;
                  },
                  icon: Icon(Icons.map_outlined, size: AppIconSize.md, color: context.colors.primary),
                )
              : null,
        ),
      ),
    ]);
  }
}
