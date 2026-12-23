// Grade Cam phone link (D-2866): what the phone draws. Plain values in, callbacks out (test/ui/gc_link_layout_test.dart).
//   GcLinkPhoneBanner  the line under the camera's counter: linked · sending · offline (the grades wait on the phone)
//   GcLinkPromptBody   «افتح الكاميرا لرصد الدرجات»: the computer asked this phone
//   GcLinkGetAppView   the link opened in a phone's browser: reading needs the app
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';

enum GcLinkPhoneState {
  /// Every cover is on the server.
  linked,

  /// Covers on their way.
  sending,

  /// No network: the covers wait on the phone.
  offline,

  /// The computer finished the session (or closed the link).
  ended,
}

class GcLinkPhoneBanner extends StatelessWidget {
  const GcLinkPhoneBanner({super.key, required this.state, this.unsent = 0});
  final GcLinkPhoneState state;
  final int unsent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = appNumber(unsent);
    final (icon, text, dot) = switch (state) {
      GcLinkPhoneState.linked => (Icons.computer_rounded, 'gc_link_phone_linked'.tr, c.success),
      GcLinkPhoneState.sending => (Icons.cloud_upload_outlined, 'gc_link_phone_sending'.tr.replaceAll('{n}', n), c.warning),
      GcLinkPhoneState.offline => (Icons.cloud_off_rounded, '${'gc_link_phone_no_network'.tr} ${'gc_link_unsent_changes'.tr.replaceAll('{n}', n)}', c.warning),
      GcLinkPhoneState.ended => (Icons.check_circle_outline_rounded, 'gc_link_phone_ended'.tr, c.onHero),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        key: ValueKey('gc.link.phone.${state.name}'),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
        decoration: BoxDecoration(color: c.heroShade.withValues(alpha: .75), borderRadius: BorderRadius.circular(AppRadius.hero)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: AppIconSize.sm, color: dot),
          const SizedBox(width: AppSpace.xs),
          Flexible(child: Text(text, maxLines: 2, textAlign: TextAlign.center, style: AppType.label(context).copyWith(color: c.onHero))),
        ]),
      ),
    );
  }
}

class GcLinkPromptBody extends StatelessWidget {
  const GcLinkPromptBody({super.key, required this.title, required this.onOpen, required this.onLater, this.busy = false});
  final String title;
  final VoidCallback onOpen, onLater;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: AppWidthBox(
          width: AppWidth.form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AppSpace.gapXl,
            Center(
              child: Container(
                padding: const EdgeInsets.all(AppSpace.md),
                decoration: BoxDecoration(color: appToneTint(context, AppTone.info), shape: BoxShape.circle),
                child: Icon(Icons.photo_camera_outlined, size: AppIconSize.hero, color: appToneInk(context, AppTone.info)),
              ),
            ),
            AppSpace.gapLg,
            Text('gc_link_open_the_camera_to_enter_grades'.tr, textAlign: TextAlign.center, style: AppType.headline(context).copyWith(color: c.textDark)),
            AppSpace.gapXs,
            Text('gc_link_prompt_line'.tr, textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: c.textMedium)),
            if (title.isNotEmpty) ...[
              AppSpace.gapSm,
              Text(title, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
            ],
            AppSpace.gapXl,
            AppButton.primary(
              key: const ValueKey('gc.link.prompt.open'),
              label: 'gc_link_open_the_camera'.tr,
              icon: Icons.photo_camera_outlined,
              size: AppButtonSize.lg,
              expand: true,
              busy: busy,
              onPressed: busy ? null : onOpen,
            ),
            AppSpace.gapSm,
            AppButton.ghost(key: const ValueKey('gc.link.prompt.later'), label: 'gc_link_not_now'.tr, expand: true, onPressed: busy ? null : onLater),
          ]),
        ),
      ),
    );
  }
}

class GcLinkGetAppView extends StatelessWidget {
  const GcLinkGetAppView({super.key, required this.onGetApp});
  final VoidCallback onGetApp;

  @override
  Widget build(BuildContext context) => AppEmpty(
        key: const ValueKey('gc.link.getapp'),
        icon: Icons.install_mobile_rounded,
        title: 'gc_link_needs_the_app'.tr,
        message: 'gc_link_needs_the_app_line'.tr,
        actionLabel: 'gc_link_get_the_app'.tr,
        onAction: onGetApp,
      );
}
