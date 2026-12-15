// lib/features/auth/biometric_widgets.dart
// ─────────────────────────────────────────────────────────────────────────────
// The fingerprint / Face ID sign-in UI (D-082), in the auth design language (auth_widgets.dart). Everything below
// the flow helpers takes plain values, so the layout harness and the visual renders can pump it:
//   BiometricGlyph          the hero-gradient disc with the fingerprint / face mark (the offer, the login button)
//   AuthAccountAvatar       the remembered account's photo (or initials) in a hero-gradient ring
//   BiometricQuickSignIn    the login card for a remembered account: who · the round button · password · "not you?"
//   BiometricOfferSheetBody "Sign in with your fingerprint next time?" after a password sign-in
//   maybeOfferBiometric     shows the offer once per account and phone, then enrolls (biometric.dart)
//   biometricOutcomeNotice  the toast for a sign-in / enrolment that did not go through
// ─────────────────────────────────────────────────────────────────────────────
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/app_config.dart';
import '../../config/theme/theme_config_provider.dart';
import '../../design/app_area.dart' show AppAreaScope;
import '../../design/app_charts.dart' show appInk;
import '../../design/app_kit.dart' show showAppSheet;
import '../../design/app_notice.dart';
import '../../utils/widget/app_network_image.dart';
import 'auth_provider.dart';
import 'auth_shell.dart' show authGap, authSubtitle, authTitle;
import '../../design/app_tokens.dart';
import 'auth_widgets.dart';
import 'biometric.dart';

// ── Flow helpers ─────────────────────────────────────────────────────────────

/// After a successful sign-in (password, its second step, Google): offers fingerprint sign-in once per account on
/// this phone, and enrolls when accepted. [identifier] is what the person typed (prefilled next time).
Future<void> maybeOfferBiometric(BuildContext context, MyAuthProvider auth, {String? identifier}) async {
  final bio = BiometricAuth.instance;
  final user = auth.currentUser;
  if (user == null || user.id <= 0) return;
  if (!bio.loaded) await bio.load();
  final declined = await bio.declined(user.id);
  final offer = shouldOfferBiometric(
    supported: bio.supported,
    featureOn: bio.featureOn,
    hasEnrollToken: bio.enrollToken != null,
    userId: user.id,
    enrolledUserId: bio.record?.userId,
    declined: declined,
  );
  if (!offer || !context.mounted) return;
  final yes = await showAppSheet<bool>(
    context,
    (ctx) => BiometricOfferSheetBody(
      kind: bio.kind,
      onEnable: () => Navigator.of(ctx).pop(true),
      onLater: () => Navigator.of(ctx).pop(false),
    ),
  );
  if (yes != true) {
    await bio.setDeclined(user.id, true); // asked once; the Security switch stays available
    return;
  }
  final typed = identifier?.trim();
  final r = await bio.enroll(
    userId: user.id,
    name: user.name,
    identifier: (typed != null && typed.isNotEmpty) ? typed : (user.username != null ? '@${user.username}' : user.gmail),
    imageUrl: user.imageUrl,
  );
  biometricEnrollNotice(r);
}

/// The toast after an enrolment (nothing for a cancelled prompt).
void biometricEnrollNotice(BiometricEnrollResult r) {
  switch (r.outcome) {
    case BiometricEnrollOutcome.enabled:
      showAppNotice('bio_enabled_notice'.tr);
    case BiometricEnrollOutcome.lockout:
      showAppNotice('bio_lockout_notice'.tr, error: true);
    case BiometricEnrollOutcome.unavailable:
      showAppNotice('bio_unavailable_notice'.tr, error: true);
    case BiometricEnrollOutcome.failed:
    case BiometricEnrollOutcome.needsPassword:
      showAppNotice(r.message ?? 'bio_failed_notice'.tr, error: true);
    case BiometricEnrollOutcome.cancelled:
      break;
  }
}

/// The toast for a fingerprint sign-in that did not open a session (null = say nothing: cancelled).
String? biometricOutcomeNotice(BiometricOutcome o, {String? message}) => switch (o) {
      BiometricOutcome.lockout => 'bio_lockout_notice'.tr,
      BiometricOutcome.unavailable => 'bio_unavailable_notice'.tr,
      BiometricOutcome.gone => 'bio_gone_notice'.tr,
      BiometricOutcome.failed => message ?? 'bio_failed_notice'.tr,
      _ => null,
    };

// ── Pieces ───────────────────────────────────────────────────────────────────

/// The hero-gradient disc with the fingerprint / face mark and a soft brand halo.
class BiometricGlyph extends StatelessWidget {
  const BiometricGlyph({super.key, required this.kind, this.size = 56, this.halo = true});

  final BiometricKind kind;
  final double size;

  /// A faint ring around the disc (the offer's illustration).
  final bool halo;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final disc = Container(
      width: size,
      height: size,
      // the solid primary: the fingerprint IS the sign-in action here (no gradient, no glow — D-612)
      decoration: BoxDecoration(shape: BoxShape.circle, color: c.primaryFill),
      child: Icon(biometricIcon(kind), color: c.onHero, size: size * 0.52),
    );
    if (!halo) return disc;
    final ring = size * 0.22;
    return Container(
      padding: EdgeInsets.all(ring),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: c.primaryTint,
        border: Border.all(color: c.primary.withValues(alpha: c.isDark ? 0.28 : 0.14), width: AppBorder.hairline),
      ),
      child: disc,
    );
  }
}

/// The remembered account's photo (or initials) inside a 2 px hero-gradient ring.
class AuthAccountAvatar extends StatelessWidget {
  const AuthAccountAvatar({super.key, required this.initials, this.imageUrl, this.size = 52});

  final String initials;
  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final url = imageUrl;
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: url != null && url.isNotEmpty
            ? AppNetworkImage(url: url, width: size, height: size, fit: BoxFit.cover)
            // no photo: the first letter on the warm fill (`.a1-av`)
            : DecoratedBox(
                decoration: BoxDecoration(gradient: c.kit.hotButton),
                child: Center(
                  child: Text(
                    initials.isEmpty ? '' : initials.characters.first,
                    style: authText(size * 0.4, w: FontWeight.w700, c: c.kit.hotFg, h: 1),
                  ),
                ),
              ),
      ),
    );
  }
}

/// The whole sign-in for a remembered account (Stu1Auth login `state=bio`), centred: the avatar, "welcome back, name",
/// the round fingerprint / Face ID button in its halo, "use your password" (which opens the form) and "not you?".
class BiometricQuickSignIn extends StatelessWidget {
  const BiometricQuickSignIn({
    super.key,
    required this.name,
    required this.initials,
    required this.kind,
    required this.onSignIn,
    this.identifier,
    this.imageUrl,
    this.busy = false,
    this.onForget,
    this.onPassword,
  });

  final String name;
  final String initials;
  final String? identifier;
  final String? imageUrl;
  final BiometricKind kind;
  final bool busy;
  final VoidCallback onSignIn;
  final VoidCallback? onForget;
  final VoidCallback? onPassword;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final first = name.trim().split(' ').first;
    final gap = SizedBox(height: authGap(context));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AuthAccountAvatar(initials: initials, imageUrl: imageUrl, size: AppDashSize.avatar),
        gap,
        Semantics(
          header: true,
          child: Text('bio_welcome_name'.tr.replaceAll('{name}', first), textAlign: TextAlign.center, style: authTitle(context)),
        ),
        const SizedBox(height: AppSpace.xxs),
        Text(biometricHint(kind), textAlign: TextAlign.center, style: authSubtitle(context)),
        if (identifier != null && identifier!.isNotEmpty)
          Text(
            identifier!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textDirection: TextDirection.ltr,
            style: AppType.meta(context).copyWith(color: c.textMedium),
          ),
        const SizedBox(height: AppSpace.lg),
        BiometricSignInButton(kind: kind, busy: busy, onTap: onSignIn),
        const SizedBox(height: AppSpace.lg),
        if (onPassword != null) AuthGhostButton(key: const ValueKey('bio.password'), label: 'su_bio_password'.tr, onPressed: onPassword),
        if (onForget != null) ...[
          const SizedBox(height: AppSpace.xxs),
          AuthLinks(links: [AuthLink(label: 'su_bio_other'.tr, onTap: onForget)]),
        ],
      ],
    );
  }
}

/// The round quick sign-in: the mark on the area's gradient, 104 across, in a halo of its tint (a spinner while busy).
class BiometricSignInButton extends StatefulWidget {
  const BiometricSignInButton({super.key, required this.kind, required this.onTap, this.busy = false});

  final BiometricKind kind;
  final bool busy;
  final VoidCallback onTap;

  @override
  State<BiometricSignInButton> createState() => _BiometricSignInButtonState();
}

class _BiometricSignInButtonState extends State<BiometricSignInButton> {
  static const double _size = 104;

  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final area = AppAreaScope.of(context);
    final label = biometricActionLabel(widget.kind);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: AnimatedScale(
          scale: _pressed ? 0.97 : 1,
          duration: AppMotion.of(context).fast,
          curve: AppMotion.curve,
          child: Container(
            padding: const EdgeInsets.all(AppSpace.xs + AppSpace.hair),
            decoration: BoxDecoration(shape: BoxShape.circle, color: area.tint),
            child: Material(
              type: MaterialType.transparency,
              child: Ink(
                width: _size,
                height: _size,
                decoration: BoxDecoration(shape: BoxShape.circle, gradient: area.button),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: widget.busy
                      ? null
                      : () {
                          HapticFeedback.lightImpact();
                          widget.onTap();
                        },
                  onHighlightChanged: (v) => setState(() => _pressed = v),
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: AppMotion.of(context).fast,
                      child: widget.busy
                          ? SizedBox(
                              key: const ValueKey('busy'),
                              width: AppIconSize.xl,
                              height: AppIconSize.xl,
                              child: CircularProgressIndicator(strokeWidth: 2.6, color: area.btnFg),
                            )
                          : Icon(biometricIcon(widget.kind), key: const ValueKey('go'), size: AppTouch.min, color: area.btnFg),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Touch the fingerprint to sign in", in the words of the phone's own sensor.
String biometricHint(BiometricKind k) => switch (k) {
      BiometricKind.face => 'su_bio_hint_face'.tr,
      BiometricKind.fingerprint || BiometricKind.touchId => 'su_bio_hint_finger'.tr,
      _ => 'su_bio_hint_any'.tr,
    };

/// "Sign in with your fingerprint next time?" — the glyph in its halo, the promise, two reassurances, Turn on /
/// Not now.
class BiometricOfferSheetBody extends StatelessWidget {
  const BiometricOfferSheetBody({
    super.key,
    required this.kind,
    required this.onEnable,
    required this.onLater,
    this.busy = false,
  });

  final BiometricKind kind;
  final bool busy;
  final VoidCallback onEnable;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget point(IconData icon, String text) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: AppIconSize.xl - AppSpace.xxs,
              height: AppIconSize.xl - AppSpace.xxs,
              decoration: BoxDecoration(shape: BoxShape.circle, color: c.successTint),
              child: Icon(icon, size: AppIconSize.sm, color: appInk(context, c.success)),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpace.xxs),
                child: Text(text, style: AppType.body(context).copyWith(height: 1.45)),
              ),
            ),
          ],
        );
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.xs, AppSpace.lg, AppSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(child: BiometricGlyph(kind: kind, size: AppTouch.primary + AppSpace.md)),
            const SizedBox(height: AppSpace.lg),
            Semantics(
              header: true,
              child: Text(
                biometricOfferTitle(kind),
                textAlign: TextAlign.center,
                style: AppType.headline(context),
              ),
            ),
            const SizedBox(height: AppSpace.xs),
            Text(
              'bio_offer_body'.tr,
              textAlign: TextAlign.center,
              style: AppType.body(context).copyWith(height: 1.55),
            ),
            const SizedBox(height: AppSpace.lg),
            point(Icons.lock_rounded, 'bio_offer_point_private'.tr),
            const SizedBox(height: AppSpace.sm),
            point(Icons.phone_android_rounded, 'bio_offer_point_device'.tr),
            const SizedBox(height: AppSpace.xl),
            AuthButton(
              label: 'bio_offer_enable'.tr,
              icon: biometricIcon(kind),
              iconBefore: true,
              loading: busy,
              onPressed: onEnable,
            ),
            const SizedBox(height: AppSpace.xs),
            TextButton(
              onPressed: busy ? null : onLater,
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(AppTouch.min),
                foregroundColor: c.textMedium,
              ),
              child: Text('bio_offer_later'.tr, style: AppType.bodyStrong(context).copyWith(color: c.textMedium)),
            ),
          ],
        ),
      ),
    );
  }
}
