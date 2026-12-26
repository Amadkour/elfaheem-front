// showAppTimePicker: Material's time picker, with the dial's numbers in the person's digits (D-2020). Use it for every
// clock instead of `showTimePicker`, which draws «8:30» in Latin digits next to an Arabic page.
//
// The typed mode keeps Latin digits: Material reads its fields back with `int.tryParse`.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/app_locale.dart';

Future<TimeOfDay?> showAppTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
  String? helpText,
  TransitionBuilder? builder,
}) async {
  final dial = ValueNotifier<bool>(true);
  return showTimePicker(
    context: context,
    initialTime: initialTime,
    helpText: helpText,
    onEntryModeChanged: (mode) => dial.value = mode == TimePickerEntryMode.dial || mode == TimePickerEntryMode.dialOnly,
    builder: (ctx, child) => ValueListenableBuilder<bool>(
      valueListenable: dial,
      child: child,
      builder: (ctx, onDial, child) => Localizations.override(
        context: ctx,
        delegates: [if (onDial) appClockLocalizations],
        child: Builder(builder: (ctx) => builder == null ? child! : builder(ctx, child)),
      ),
    ),
  );
}
