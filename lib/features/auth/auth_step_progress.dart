// lib/features/auth/auth_step_progress.dart
//
// The sign-up's step bar (Stu1Auth register / study / verify): [of] equal slim segments, the first [step] of them
// filled, then "خطوة ٢ من ٣" and, on a step that can be skipped, a "تخطَّ" link at the end of the row. Plain values
// (no provider), so the layout harness pumps it. The register page, the study step and the verification page draw it
// at the top of their card; the one number [step] is 1-based.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppEase;
import 'package:flutter_education_app/design/app_tokens.dart';

class AuthStepProgress extends StatelessWidget {
  const AuthStepProgress({super.key, required this.step, required this.of, this.onSkip, this.last = false});

  /// The current step (1-based) and how many there are.
  final int step, of;

  /// Shows a "Skip" link after the counter.
  final VoidCallback? onSkip;

  /// The last step: the counter reads "الخطوة الأخيرة" instead of the numbers.
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final done = step.clamp(0, of);
    final counter = last
        ? 'sa_step_last'.tr
        : appDigits('s7l_step_of'.tr.replaceAll('{n}', '$step').replaceAll('{m}', '$of'));
    return Semantics(
      container: true,
      label: counter,
      child: Row(
        children: [
          Expanded(
            child: ExcludeSemantics(
              child: Row(
                children: [
                  for (var i = 0; i < of; i++)
                    Expanded(
                      child: AnimatedContainer(
                        duration: AppMotion.of(context).slow,
                        curve: AppEase.out,
                        margin: EdgeInsetsDirectional.only(end: i < of - 1 ? AppSpace.xs : 0),
                        height: AppSpace.xxs + AppBorder.focus,
                        decoration: BoxDecoration(
                          color: i < done ? c.primaryFill : c.kit.track,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Flexible(
            child: ExcludeSemantics(
              child: Text(counter,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.meta(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w700)),
            ),
          ),
          if (onSkip != null)
            Flexible(
              child: TextButton(
                key: const ValueKey('auth.step_skip'),
                onPressed: onSkip,
                style: TextButton.styleFrom(minimumSize: const Size(AppTouch.min, AppTouch.min), padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs)),
                child: Text('sa_step_skip'.tr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.meta(context).copyWith(color: c.primary, fontWeight: FontWeight.w700)),
              ),
            ),
        ],
      ),
    );
  }
}
