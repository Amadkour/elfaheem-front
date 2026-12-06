/// ─────────────────────────────────────────────────────────────────────────────
/// change_password_screen.dart
/// Premium change-password screen — works for both student and teacher.
///
/// Features:
///   • Live password strength bar (weak / fair / strong / very strong)
///   • Requirements checklist (min 6 chars, uppercase, digit, new ≠ old, match)
///   • Save button disabled until all requirements are met
///   • Web: centered card with security shield header
///   • Mobile: full-screen scroll with gradient badge
/// ─────────────────────────────────────────────────────────────────────────────
library;

import 'package:flutter_education_app/features/auth/auth_shell.dart' show AuthLayout;
import 'package:flutter_education_app/design/app_area.dart' show AppAccent;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/auth/mfa_entry.dart' show MfaSettingsEntry;
import 'package:flutter_education_app/features/profile/security_devices_card.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/profile/profile_provider.dart';
import 'package:flutter_education_app/utils/helpers.dart';
import 'package:provider/provider.dart';
import 'package:flutter_education_app/utils/widget/password_text_field.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/auth/login_screen.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/help/help_info_button.dart' show HelpInfoButton;
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppEase;

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen(
      {super.key, this.fromProfile = true, this.email, this.code});

  final bool fromProfile;
  final String? email;
  final String? code;

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _oldCtrl  = TextEditingController();
  final _newCtrl  = TextEditingController();
  final _confCtrl = TextEditingController();

  bool _obscureOld  = true;
  bool _obscureNew  = true;
  bool _obscureConf = true;
  bool _busy = false; // loading state for the reset-password flow

  @override
  void initState() {
    super.initState();
    _oldCtrl.addListener(_rebuild);
    _newCtrl.addListener(_rebuild);
    _confCtrl.addListener(_rebuild);
  }

  void _rebuild() => setState(() {});

  @override
  void dispose() {
    _oldCtrl.dispose();
    _newCtrl.dispose();
    _confCtrl.dispose();
    super.dispose();
  }

  // ── Requirements ──────────────────────────────────────────────────────────

  String get _old  => _oldCtrl.text.trim();
  String get _new  => _newCtrl.text.trim();
  String get _conf => _confCtrl.text.trim();

  bool get _reqMinLength  => _new.length >= 8;
  bool get _reqUppercase  => _new.contains(RegExp(r'[A-Z]'));
  bool get _reqDigit      => _new.contains(RegExp(r'[0-9]'));
  bool get _reqDifferent  => _new.isNotEmpty && _new != _old;
  bool get _reqMatch      => _new.isNotEmpty && _new == _conf;

  bool get _canSubmit =>
      (_old.isNotEmpty || !widget.fromProfile) &&
          _reqMinLength &&
          _reqDifferent &&
          _reqMatch;

  // ── Strength 0..4 ─────────────────────────────────────────────────────────

  int get _strength {
    if (_new.isEmpty) return 0;
    int s = 0;
    if (_reqMinLength) s++;
    if (_reqUppercase) s++;
    if (_reqDigit) s++;
    if (_new.length >= 10) s++;
    return s;
  }

  Color _strengthColor(ThemeConfigProvider c) {
    switch (_strength) {
      case 1: return c.danger;
      case 2: return c.warning;
      case 3: return c.success;
      case 4: return c.primary;
      default: return c.divider;
    }
  }

  String _strengthLabel() {
    switch (_strength) {
      case 1: return 'strength_weak'.tr;
      case 2: return 'strength_fair'.tr;
      case 3: return 'strength_strong'.tr;
      case 4: return 'strength_very_strong'.tr;
      default: return '';
    }
  }

  // ── Submit ────────────────────────────────────────────────────────────────

  Future<void> _submit() async {
    if (!_canSubmit) return;

    final result = await context.read<ProfileProvider>().changePassword(
      oldPassword: _old,
      newPassword: _new,
    );

    if (!mounted) return;

    if (result != null) {
      _showSnack('password_changed_success'.tr, context.colors.success);
      Navigator.of(context).pop();
    } else {
      _showSnack('wrong_current_password'.tr, context.colors.danger);
    }
  }

  Future<void> _resetPassword() async {
    if (!_canSubmit) return;

    final authProvider = context.read<MyAuthProvider>();
    setState(() => _busy = true);
    // Send the same trimmed value that the validation rules checked.
    final success = await authProvider.changePassword(
      email: widget.email!,
      password: _new,
      code: widget.code!,
    );

    if (!mounted) return;
    setState(() => _busy = false);

    if (success) {
      _showSnack('password_changed_success'.tr, context.colors.success);
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
            (route) => false,
      );
    } else {
      Helpers.showMessage(
        authProvider.errorMessage ?? 'error_occurred'.tr,
        isError: true,
      );
    }
  }

  void _showSnack(String msg, Color color) =>
      showAppNotice(msg);

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final c      = context.colors;
    final p      = context.watch<ProfileProvider>();

    // the reset flow (signed out, S-A row 21 Stu1Auth?step=new&screen=forgot): the auth hero and the form card
    if (!widget.fromProfile) {
      return BasePage(
        child: AuthLayout(
          kicker: 'sa_forgot_kicker'.tr,
          heroTitle: 'sa_forgot_hero'.tr,
          squiggle: 'sa_forgot_squiggle'.tr,
          glyph: Icons.lock_outline_rounded,
          glyphTone: c.kit.accent(AppAccent.mint),
          title: 'sa_newpw_title'.tr,
          subtitle: 'sa_newpw_sub'.tr,
          body: (context, wide) => _PasswordCard(
            p: p,
            c: c,
            oldCtrl: _oldCtrl,
            newCtrl: _newCtrl,
            confCtrl: _confCtrl,
            obscureOld: _obscureOld,
            obscureNew: _obscureNew,
            obscureConf: _obscureConf,
            onToggleOld: () { if (mounted) setState(() => _obscureOld = !_obscureOld); },
            onToggleNew: () { if (mounted) setState(() => _obscureNew = !_obscureNew); },
            onToggleConf: () { if (mounted) setState(() => _obscureConf = !_obscureConf); },
            strength: _strength,
            strengthColor: _strengthColor(c),
            strengthLabel: _strengthLabel(),
            reqMinLength: _reqMinLength,
            reqUppercase: _reqUppercase,
            reqDigit: _reqDigit,
            reqDifferent: _reqDifferent,
            reqMatch: _reqMatch,
            canSubmit: _canSubmit && !_busy,
            busy: _busy,
            onSubmit: _submit,
            onSubmitForget: _resetPassword,
            fromProfile: widget.fromProfile,
          ),
        ),
      );
    }
    // from the Account page (Stu2Profile screen=security): the hero "Security and devices", the password card
    // riding up over its edge and the rules beside it on a wide page (under it on a phone)
    final pwCard = _ProfilePasswordCard(
      oldCtrl: _oldCtrl,
      newCtrl: _newCtrl,
      confCtrl: _confCtrl,
      obscureOld: _obscureOld,
      obscureNew: _obscureNew,
      obscureConf: _obscureConf,
      onToggleOld: () => setState(() => _obscureOld = !_obscureOld),
      onToggleNew: () => setState(() => _obscureNew = !_obscureNew),
      onToggleConf: () => setState(() => _obscureConf = !_obscureConf),
      strength: _strength,
      strengthLabel: _strengthLabel(),
      busy: p.isLoading,
      onSubmit: _canSubmit ? _submit : null,
    );
    final rules = _PasswordRules(
      allMet: _reqMinLength && _reqUppercase && _reqDigit && _reqDifferent && _reqMatch,
      rules: [
        (_reqMinLength, 'req_min_length'.tr),
        (_reqUppercase, 'req_uppercase'.tr),
        (_reqDigit, 'req_digit'.tr),
        (_reqDifferent, 'req_different'.tr),
        (_reqMatch, 'req_match'.tr),
      ],
    );
    return SdArea(area: AppArea.me, child: BasePage(
      appBar: AppHeader(
        title: 'sd_h_security'.tr,
        actions: const [HelpInfoButton(pageId: 'account.change_password')],
      ),
      child: SdHeroList(
        width: AppWidth.content,
        hero: AppHero(title: 'sd_h_security'.tr, subtitle: 'sd_h_security_d'.tr),
        children: [
          LayoutBuilder(builder: (context, box) {
            // the two-step and fingerprint rows and the devices (Stu2Profile screen=security): under the password card on a
            // phone, beside it on a wide page
            final security = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const _SecurityRowsCard(),
              const SizedBox(height: AppSpace.md),
              const SecDevicesCard(),
            ]);
            final password = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              pwCard,
              const SizedBox(height: AppSpace.md),
              rules,
            ]);
            if (box.maxWidth < 760) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                password,
                const SizedBox(height: AppSpace.md),
                security,
              ]);
            }
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: password),
              const SizedBox(width: AppSpace.lg),
              Expanded(child: security),
            ]);
          }),
        ],
      ),
    ));
  }
}

/// The two-step and fingerprint rows in one card (nothing while neither applies on this device).
class _SecurityRowsCard extends StatelessWidget {
  const _SecurityRowsCard();

  @override
  Widget build(BuildContext context) => const MfaSettingsEntry(rowsOnly: true, card: true);
}

/// The Account page's password card (Stu2Profile screen=security): "Change your password", the current and the new
/// one under their names, the four-step strength bar with its word, the confirmation, and "Change it" at the start.
class _ProfilePasswordCard extends StatelessWidget {
  const _ProfilePasswordCard({
    required this.oldCtrl,
    required this.newCtrl,
    required this.confCtrl,
    required this.obscureOld,
    required this.obscureNew,
    required this.obscureConf,
    required this.onToggleOld,
    required this.onToggleNew,
    required this.onToggleConf,
    required this.strength,
    required this.strengthLabel,
    required this.busy,
    required this.onSubmit,
  });

  final TextEditingController oldCtrl, newCtrl, confCtrl;
  final bool obscureOld, obscureNew, obscureConf;
  final VoidCallback onToggleOld, onToggleNew, onToggleConf;
  final int strength;
  final String strengthLabel;
  final bool busy;

  /// Null until every rule is met.
  final VoidCallback? onSubmit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = strength >= 3 ? c.kit.ok : (strength == 2 ? c.kit.warn : c.kit.error);
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(header: true, child: Text('s7f_sec_pw_h'.tr, style: AppType.section(context))),
        const SizedBox(height: AppSpace.md),
        AppFieldLabel('s7f_sec_current'.tr),
        MyPasswordTextField(controller: oldCtrl, label: 's7f_sec_current'.tr, obscurePassword: obscureOld, onPressed: onToggleOld),
        const SizedBox(height: AppSpace.md),
        AppFieldLabel('s7f_sec_new'.tr),
        MyPasswordTextField(controller: newCtrl, label: 's7f_sec_new'.tr, obscurePassword: obscureNew, onPressed: onToggleNew),
        const SizedBox(height: AppSpace.sm),
        // four steps, each one lit in the strength's tone
        Semantics(
          label: strengthLabel,
          child: Row(children: [
            for (var i = 0; i < 4; i++) ...[
              if (i > 0) const SizedBox(width: AppSpace.xxs),
              Expanded(
                child: AnimatedContainer(
                  duration: AppMotion.of(context).base,
                  curve: AppEase.out,
                  height: AppSpace.xxs + AppSpace.xxs / 2,
                  decoration: BoxDecoration(
                    color: i < strength ? tone.color : c.divider,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
              ),
            ],
          ]),
        ),
        if (strengthLabel.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(strengthLabel, style: AppType.meta(context).copyWith(color: tone.ink, fontWeight: FontWeight.w700)),
        ],
        const SizedBox(height: AppSpace.md),
        AppFieldLabel('s7f_sec_confirm'.tr),
        MyPasswordTextField(controller: confCtrl, label: 's7f_sec_confirm'.tr, obscurePassword: obscureConf, onPressed: onToggleConf),
        const SizedBox(height: AppSpace.lg),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.primary(label: 's7f_sec_change'.tr, busy: busy, onPressed: onSubmit),
        ),
      ]),
    );
  }
}

/// The rules a new password meets: a sky block that turns emerald once every rule is met.
class _PasswordRules extends StatelessWidget {
  const _PasswordRules({required this.allMet, required this.rules});

  final bool allMet;
  final List<(bool, String)> rules;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppBlock(
      tone: allMet ? AppBlockTone.emerald : AppBlockTone.sky,
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Builder(builder: (context) {
        final b = AppBlock.colorsOf(context);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('s7f_sec_rules_h'.tr, style: AppType.section(context).copyWith(color: b.ink)),
          const SizedBox(height: AppSpace.sm),
          for (final (met, label) in rules) PasswordReq(met: met, label: label, c: c),
        ]);
      }),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// _PasswordCard — the main form (used in both layouts)
// ═════════════════════════════════════════════════════════════════════════════

class _PasswordCard extends StatelessWidget {
  final ProfileProvider p;
  final ThemeConfigProvider c;
  final TextEditingController oldCtrl;
  final TextEditingController newCtrl;
  final TextEditingController confCtrl;
  final bool obscureOld;
  final bool obscureNew;
  final bool obscureConf;
  final VoidCallback onToggleOld;
  final VoidCallback onToggleNew;
  final VoidCallback onToggleConf;
  final int strength;
  final Color strengthColor;
  final String strengthLabel;
  final bool reqMinLength;
  final bool reqUppercase;
  final bool reqDigit;
  final bool reqDifferent;
  final bool reqMatch;
  final bool canSubmit;
  final bool busy;
  final Future<void> Function() onSubmit;
  final Future<void> Function() onSubmitForget;
  final bool fromProfile;

  const _PasswordCard({
    required this.p,
    required this.c,
    required this.oldCtrl,
    required this.newCtrl,
    required this.confCtrl,
    required this.obscureOld,
    required this.obscureNew,
    required this.obscureConf,
    required this.onToggleOld,
    required this.onToggleNew,
    required this.onToggleConf,
    required this.strength,
    required this.strengthColor,
    required this.strengthLabel,
    required this.reqMinLength,
    required this.reqUppercase,
    required this.reqDigit,
    required this.reqDifferent,
    required this.reqMatch,
    required this.canSubmit,
    this.busy = false,
    required this.onSubmit,
    this.fromProfile = true,
    required this.onSubmitForget,
  }) ;

  @override
  Widget build(BuildContext context) {
    final allMet = reqMinLength && reqUppercase && reqDigit && (reqDifferent || !fromProfile) && reqMatch;
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Section: Current password ─────────────────────────────────────
          if (fromProfile) ...[
            AppFieldLabel('current_password_section'.tr),
            MyPasswordTextField(
              controller: oldCtrl,
              label: 'current_password'.tr,
              obscurePassword: obscureOld,
              onPressed: onToggleOld,
            ),
            const SizedBox(height: AppSpace.lg),
          ],

          // ── Section: New password ─────────────────────────────────────────
          AppFieldLabel('new_password_section'.tr),
          MyPasswordTextField(
            controller: newCtrl,
            label: 'new_password'.tr,
            obscurePassword: obscureNew,
            onPressed: onToggleNew,
          ),

          // ── Strength bar ──────────────────────────────────────────────────
          if (newCtrl.text.isNotEmpty) ...[
            const SizedBox(height: AppSpace.sm),
            StrengthBar(
              strength: strength,
              strengthColor: strengthColor,
              strengthLabel: strengthLabel,
              c: c,
            ),
          ],

          const SizedBox(height: AppSpace.sm),
          MyPasswordTextField(
            controller: confCtrl,
            label: 'confirm_new_password'.tr,
            obscurePassword: obscureConf,
            onPressed: onToggleConf,
          ),

          const SizedBox(height: AppSpace.lg),

          // ── Requirements checklist: a sky block that turns emerald once every rule is met (the feedback) ──
          AppBlock(
            tone: allMet ? AppBlockTone.emerald : AppBlockTone.sky,
            padding: const EdgeInsets.all(AppSpace.md),
            child: Builder(builder: (context) {
              final b = AppBlock.colorsOf(context);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('requirements_label'.tr, style: AppType.label(context).copyWith(color: b.ink)),
                  const SizedBox(height: AppSpace.xs),
                  PasswordReq(met: reqMinLength, label: 'req_min_length'.tr,  c: c),
                  PasswordReq(met: reqUppercase, label: 'req_uppercase'.tr,   c: c),
                  PasswordReq(met: reqDigit,     label: 'req_digit'.tr,       c: c),
                  if (fromProfile)
                    PasswordReq(met: reqDifferent, label: 'req_different'.tr, c: c),
                  PasswordReq(met: reqMatch,     label: 'req_match'.tr,       c: c),
                ],
              );
            }),
          ),

          const SizedBox(height: AppSpace.lg),

          // ── Submit (the kit's disabled look until the rules are met) ─────────
          AppButton.primary(
            expand: true,
            size: AppButtonSize.lg,
            label: 'change_password'.tr,
            busy: p.isLoading || busy,
            onPressed: canSubmit ? (fromProfile ? onSubmit : onSubmitForget) : null,
          ),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// StrengthBar
// ═════════════════════════════════════════════════════════════════════════════

class StrengthBar extends StatelessWidget {
  final int strength;
  final Color strengthColor;
  final String strengthLabel;
  final ThemeConfigProvider c;

  const StrengthBar({
    super.key,
    required this.strength,
    required this.strengthColor,
    required this.strengthLabel,
    required this.c,
  });

  /// The bar's thickness.
  static const double _bar = AppSpace.xxs + AppSpace.xxs / 2;

  @override
  Widget build(BuildContext context) {
    final motion = AppMotion.of(context);
    return Row(children: [
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          // the bar glides from where it is to the new strength (interruptible: driven from the current value)
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: strength / 4),
            duration: motion.base,
            curve: AppEase.out,
            builder: (_, v, _) => LinearProgressIndicator(
              value: v,
              minHeight: _bar,
              backgroundColor: c.divider,
              color: strengthColor,
            ),
          ),
        ),
      ),
      const SizedBox(width: AppSpace.sm),
      AnimatedSwitcher(
        duration: motion.fast,
        child: Text(
          strengthLabel,
          key: ValueKey(strengthLabel),
          style: AppType.label(context).copyWith(color: c.blockAccentInk(strengthColor, c.cardBg)),
        ),
      ),
    ]);
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// PasswordReq — single requirement row
// ═════════════════════════════════════════════════════════════════════════════

class PasswordReq extends StatelessWidget {
  final bool met;
  final String label;
  final ThemeConfigProvider c;

  const PasswordReq(
      {super.key, required this.met, required this.label, required this.c});

  /// A check settles in from this scale (never from nothing).
  static const double _popFrom = 0.8;

  @override
  Widget build(BuildContext context) {
    final b = AppBlock.colorsOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xxs),
      child: Row(children: [
        AnimatedSwitcher(
          duration: AppMotion.of(context).fast,
          transitionBuilder: (child, a) =>
              FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: _popFrom, end: 1.0).animate(a), child: child)),
          child: Icon(
            met
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            key: ValueKey(met),
            size: AppIconSize.sm,
            color: met ? b.accentInk(c.success) : b.muted,
          ),
        ),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          child: Text(
            label,
            style: AppType.meta(context).copyWith(
              color: met ? b.ink : b.muted,
              fontWeight: met ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ]),
    );
  }
}
