// showAppTimePicker: Material's time picker, with the dial's numbers in the person's digits (D-2020). Use it for every
// clock instead of `showTimePicker`, which draws «8:30» in Latin digits next to an Arabic page.
//
// The typed mode keeps Latin digits: Material reads its fields back with `int.tryParse`.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/app_locale.dart';
import 'package:flutter_education_app/design/app_tokens.dart';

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
        child: Builder(builder: (ctx) => _NarrowTimePicker(typed: !onDial, child: builder == null ? child! : builder(ctx, child))),
      ),
    ),
  );
}

/// The typed mode needs 280 px inside the dialog, more than Material's margins leave on a phone narrower than 360: AM / PM
/// was cut off. There the dialog takes smaller margins. The widgets are the same at every width, so turning the phone or
/// changing the mode never rebuilds the picker from its start.
class _NarrowTimePicker extends StatelessWidget {
  const _NarrowTimePicker({required this.typed, required this.child});

  final bool typed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final narrow = typed && width < 360;
    final theme = TimePickerTheme.of(context);
    return OverflowBox(
      minWidth: narrow ? width + AppSpace.md : width,
      maxWidth: narrow ? width + AppSpace.md : width,
      child: TimePickerTheme(
        data: narrow ? theme.copyWith(padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.lg)) : theme,
        child: child,
      ),
    );
  }
}
