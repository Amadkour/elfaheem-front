// lib/features/live/companion/companion_pair_parts.dart — the pairing sheet's body, plain values only (plan §3.2–§3.4).
//
// One screen that follows the link: a QR and a 6-digit code while it waits, three numbers once a signed-out phone has
// scanned it (the person taps the one their phone shows), then connecting, connected, lost and ended. It reads no
// provider and no Room, so the layout harness pumps every state.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/live/companion/companion_words.dart';

enum PairState { waiting, scanned, approved, active, lost, ended }

class PairSheetBody extends StatelessWidget {
  const PairSheetBody({
    super.key,
    required this.state,
    this.qrUrl,
    this.code,
    this.address = 'alfheemacademy.com/k',
    this.codeExpiresAt,
    this.phoneLabel,
    this.choices = const [],
    this.handoff = false,
    this.busy = false,
    this.error,
    this.endReason,
    this.lostDetail,
    this.onPick,
    this.onRing,
    this.onNewLink,
    this.onCancel,
    this.onStop,
  });

  final PairState state;
  final String? qrUrl;

  /// The 6 digits (shown as `123 456`).
  final String? code;
  final String address;

  /// When the running code dies; the sheet asks for a fresh one by itself, and the line under the code counts down
  /// to it. Null: the line says it renews without a time.
  final DateTime? codeExpiresAt;

  /// "Safari · iPhone", once a phone scanned.
  final String? phoneLabel;

  /// The numbers to tap while [PairState.scanned].
  final List<String> choices;
  final bool handoff;
  final bool busy;
  final String? error;

  /// The server's reason once [PairState.ended], already worded.
  final String? endReason;

  /// While [PairState.lost]: what happens to the microphone and camera meanwhile.
  final String? lostDetail;
  final ValueChanged<String>? onPick;

  /// "Call my phone" (push); null hides it (no phone with the app).
  final VoidCallback? onRing;
  final VoidCallback? onNewLink;
  final VoidCallback? onCancel;
  final VoidCallback? onStop;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppSheetContent(
      title: pairTitle(handoff),
      children: [
        ..._body(context),
        if (error != null) ...[
          const SizedBox(height: AppSpace.sm),
          Text(error!, key: const ValueKey('companion.pair.error'), style: AppType.meta(context).copyWith(color: c.danger)),
        ],
      ],
    );
  }

  List<Widget> _body(BuildContext context) {
    switch (state) {
      case PairState.waiting:
        return [
          if (qrUrl != null) _QrCard(url: qrUrl!),
          if (code != null && code!.isNotEmpty) ...[const SizedBox(height: AppSpace.sm), _CodeRow(code: code!, address: address)],
          if (qrUrl != null || (code != null && code!.isNotEmpty)) ...[const SizedBox(height: AppSpace.xxs), _RenewHint(expiresAt: codeExpiresAt)],
          const SizedBox(height: AppSpace.sm),
          _StatusRow(line: companionStatusLine(PairState.waiting), busy: true),
          if (onRing != null) ...[
            const SizedBox(height: AppSpace.sm),
            AppButton(
              key: const ValueKey('companion.pair.ring'),
              label: pairRingMyPhone(),
              icon: Icons.phonelink_ring_rounded,
              variant: AppButtonVariant.secondary,
              expand: true,
              busy: busy,
              onPressed: onRing,
            ),
          ],
          if (onCancel != null) ...[
            const SizedBox(height: AppSpace.xs),
            AppButton(key: const ValueKey('companion.pair.cancel'), label: t('إلغاء', 'Cancel'), variant: AppButtonVariant.secondary, expand: true, onPressed: onCancel),
          ],
        ];
      case PairState.scanned:
        return [
          _StatusRow(line: pairScannedTitle(phoneLabel), icon: Icons.smartphone_rounded),
          const SizedBox(height: AppSpace.sm),
          Text(pairPickNumber(), style: AppType.bodyStrong(context)),
          const SizedBox(height: AppSpace.sm),
          Row(children: [
            for (var i = 0; i < choices.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpace.xs),
              Expanded(child: _NumberTile(value: choices[i], onTap: busy || onPick == null ? null : () => onPick!(choices[i]))),
            ],
          ]),
          if (onCancel != null) ...[
            const SizedBox(height: AppSpace.sm),
            TextButton(key: const ValueKey('companion.pair.not_me'), onPressed: onCancel, child: Text(pairNotYou(), textAlign: TextAlign.center)),
          ],
        ];
      case PairState.approved:
        return [_StatusRow(line: pairApprovedLine(), busy: true)];
      case PairState.active:
        return [
          _StatusRow(line: companionStatusLine(PairState.active), icon: Icons.check_circle_rounded, good: true),
          if (onStop != null) ...[
            const SizedBox(height: AppSpace.sm),
            AppButton(
              key: const ValueKey('companion.pair.stop'),
              label: t('إيقاف استخدام الهاتف', 'Stop using my phone'),
              icon: Icons.phonelink_erase_rounded,
              variant: AppButtonVariant.secondary,
              dangerOutline: true,
              expand: true,
              onPressed: onStop,
            ),
          ],
        ];
      case PairState.lost:
        return [
          _StatusRow(line: pairLostLine(), icon: Icons.signal_wifi_connected_no_internet_4_rounded, warn: true),
          if (lostDetail != null) ...[
            const SizedBox(height: AppSpace.xs),
            Text(lostDetail!, key: const ValueKey('companion.pair.lost_detail'), style: AppType.meta(context)),
          ],
          if (onNewLink != null) ...[
            const SizedBox(height: AppSpace.sm),
            AppButton(key: const ValueKey('companion.pair.another'), label: pairLinkAnother(), variant: AppButtonVariant.secondary, expand: true, busy: busy, onPressed: onNewLink),
          ],
          if (onStop != null) ...[
            const SizedBox(height: AppSpace.xs),
            AppButton(
              key: const ValueKey('companion.pair.stop'),
              label: t('إيقاف استخدام الهاتف', 'Stop using my phone'),
              icon: Icons.phonelink_erase_rounded,
              variant: AppButtonVariant.secondary,
              dangerOutline: true,
              expand: true,
              onPressed: onStop,
            ),
          ],
        ];
      case PairState.ended:
        return [
          _StatusRow(line: endReason ?? companionStatusLine(PairState.ended), icon: Icons.link_off_rounded),
          if (onNewLink != null) ...[
            const SizedBox(height: AppSpace.sm),
            AppButton(key: const ValueKey('companion.pair.new'), label: pairNewLink(), icon: Icons.qr_code_rounded, expand: true, busy: busy, onPressed: onNewLink),
          ],
        ];
    }
  }
}

/// The plain status words of a state.
String companionStatusLine(PairState s) => switch (s) {
      PairState.waiting => t('بانتظار الهاتف…', 'Waiting for your phone…'),
      PairState.scanned => pairScannedTitle(null),
      PairState.approved => pairApprovedLine(),
      PairState.active => t('هاتفك متصل', 'Your phone is connected'),
      PairState.lost => pairLostLine(),
      PairState.ended => t('انتهى ربط الهاتف', 'The phone link ended'),
    };

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.line, this.busy = false, this.icon, this.good = false, this.warn = false});
  final String line;
  final bool busy;
  final IconData? icon;
  final bool good;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = good ? c.success : (warn ? c.warning : c.primary);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(color: good || warn ? tone.withValues(alpha: 0.14) : c.primaryTint, borderRadius: AppRadius.cardAll),
      child: Row(children: [
        if (busy)
          SizedBox.square(dimension: AppIconSize.lg, child: CircularProgressIndicator(strokeWidth: AppBorder.focus, color: c.primary))
        else
          Icon(icon ?? Icons.info_outline_rounded, size: AppIconSize.lg, color: tone),
        const SizedBox(width: AppSpace.sm),
        Expanded(child: Text(line, style: AppType.bodyStrong(context))),
      ]),
    );
  }
}

class _QrCard extends StatelessWidget {
  const _QrCard({required this.url});
  final String url;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(color: c.cardBg, borderRadius: AppRadius.cardAll, border: Border.all(color: c.divider)),
      child: Column(children: [
        Container(
          decoration: BoxDecoration(color: c.onHero, borderRadius: AppRadius.cardAll),
          padding: const EdgeInsets.all(AppSpace.xs),
          child: QrImageView(key: const ValueKey('companion.pair.qr'), data: url, size: AppDashSize.ring * 2, gapless: true),
        ),
        const SizedBox(height: AppSpace.xs),
        Text(pairScanLine(), textAlign: TextAlign.center, style: AppType.meta(context)),
      ]),
    );
  }
}

class _CodeRow extends StatelessWidget {
  const _CodeRow({required this.code, required this.address});
  final String code;
  final String address;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final digits = code.length == 6 ? '${code.substring(0, 3)} ${code.substring(3)}' : code;
    return Semantics(
      label: '${pairCodeLabel()} $code',
      child: Container(
        key: const ValueKey('companion.pair.code'),
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpace.sm),
        decoration: BoxDecoration(color: c.primaryTint, borderRadius: AppRadius.cardAll),
        child: Column(children: [
          Text(pairOrType(address), textAlign: TextAlign.center, style: AppType.meta(context)),
          const SizedBox(height: AppSpace.xxs),
          // Digits read left to right in both languages.
          Directionality(textDirection: TextDirection.ltr, child: Text(digits, style: AppType.figureLarge(context).copyWith(color: c.primary))),
        ]),
      ),
    );
  }
}

/// The quiet "renews by itself in 1:42" line under the code. Its own once-a-second tick (text only, no motion), so the
/// sheet around it never rebuilds for the clock.
class _RenewHint extends StatefulWidget {
  const _RenewHint({required this.expiresAt});
  final DateTime? expiresAt;

  @override
  State<_RenewHint> createState() => _RenewHintState();
}

class _RenewHintState extends State<_RenewHint> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _arm();
  }

  @override
  void didUpdateWidget(_RenewHint old) {
    super.didUpdateWidget(old);
    if (old.expiresAt != widget.expiresAt) _arm();
  }

  void _arm() {
    _tick?.cancel();
    _tick = widget.expiresAt == null ? null : Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final at = widget.expiresAt;
    final left = at?.difference(DateTime.now());
    return Row(key: const ValueKey('companion.pair.renew'), mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(Icons.autorenew_rounded, size: AppIconSize.sm, color: c.textMedium),
      const SizedBox(width: AppSpace.xxs),
      Flexible(child: Text(pairRenewLine(left), textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: c.textMedium))),
    ]);
  }
}

class _NumberTile extends StatelessWidget {
  const _NumberTile({required this.value, required this.onTap});
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: value,
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('companion.pair.choice.$value'),
        onTap: onTap,
        borderRadius: AppRadius.cardAll,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppTouch.primary),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: c.primaryTint, borderRadius: AppRadius.cardAll, border: Border.all(color: c.primary)),
          child: Directionality(textDirection: TextDirection.ltr, child: Text(value, style: AppType.figureLarge(context).copyWith(color: c.primary))),
        ),
      ),
    );
  }
}
