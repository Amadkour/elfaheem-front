// features/certificates/student/my_certificates_screen.dart
//
// "My certificates" — every certificate of every course of the student.
//   • issued   → preview, download (AR / EN), full-screen view
//   • pending  → waiting for the teacher (can withdraw the request)
//   • available / rejected → "Request certificate" (teacher must approve)
//   • finished courses get their certificate automatically (+ notification)
//
// The design is Stu2Profile (grades, the certificates tab): the area's hero, one white card, and in it one outlined row
// per certificate: a solid mark in the colour of its state, the title, the state's pill with one fact, and its one
// action at the end. Two columns from a wide page. An issued certificate opens full screen from its row.

import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/features/certificates/student/my_certificate_model.dart';
import 'package:flutter_education_app/features/certificates/student/my_certificates_provider.dart';
import 'package:flutter_education_app/utils/widget/app_loading_indicator.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/design/master_detail/entity_chip.dart';
import 'package:flutter_education_app/features/certificates/issue/cert_verify_logic.dart' show kCertVerifyFeature;
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:flutter_education_app/features/certificates/issue/cert_verify_page.dart' show openCertVerify;

class MyCertificatesScreen extends StatelessWidget {
  const MyCertificatesScreen({super.key, this.embedded = false});

  /// A tab of a page that has its own app bar (Grades and certificates).
  final bool embedded;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => MyCertificatesProvider()..load(),
        child: MyCertificatesView(embedded: embedded),
      );
}

bool _isArabic(BuildContext c) => Localizations.localeOf(c).languageCode == 'ar';

void _toast(BuildContext context, String msg, {bool error = false}) {
  showAppNotice(msg, error: error);   // was always `error: true`: "saved" showed as an error
}

/// The page body over a [MyCertificatesProvider] in scope (the screen creates one; tests hand it filled values).
class MyCertificatesView extends StatelessWidget {
  const MyCertificatesView({super.key, this.embedded = false});

  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<MyCertificatesProvider>();

    final wrapped = !embedded;
    Widget body;
    if (p.loading && p.items.isEmpty) {
      body = const AppListSkeleton();
    } else if (p.loadFailed && p.items.isEmpty) {
      body = Center(heightFactor: wrapped ? 1 : null, child: AppErrorState(message: 'certificates_load_failed'.tr, onRetry: p.load));
    } else if (p.items.isEmpty) {
      body = Center(
        heightFactor: wrapped ? 1 : null,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: AppEmpty(icon: Icons.workspace_premium_outlined, title: 'my_certificates_empty'.tr, tone: AppBlockTone.gold),
        ),
      );
    } else {
      body = CertificateRows(items: p.items);
    }

    // a tab of "Grades and certificates": that page has the hero and the white card already
    if (embedded) {
      if (p.items.isEmpty) return body;
      return AppRefresh(
        onRefresh: p.load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.lg),
          children: [
            Semantics(
              label: '${'certificates_earned'.tr}: ${p.issuedCount} / ${p.items.length}',
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: Text('${'certificates_earned'.tr}: ${appDigits('${p.issuedCount} / ${p.items.length}')}', style: AppType.label(context)),
              ),
            ),
            body,
          ],
        ),
      );
    }
    return Scaffold(
      appBar: ScreenAppBar(onRefresh: p.load,  // the app's back chip + title (L4)
        title: 'my_certificates'.tr,
        actions: [
          ParentComponent(
            featureKey: kCertVerifyFeature,
            child: IconButton(
              tooltip: 'cv_entry_title'.tr,
              icon: const Icon(Icons.verified_user_outlined, size: AppIconSize.lg),
              onPressed: () => openCertVerify(context),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: AppAreaScope(
          area: AppArea.me,
          child: AppRefresh(
            onRefresh: p.load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: AppSpace.xl),
              children: [
                AppHeroOverlap(
                  hero: AppHero(
                    title: 'my_certificates'.tr,
                    stats: [
                      if (p.items.isNotEmpty)
                        AppHeroStat(chip: true, icon: Icons.workspace_premium_rounded, value: appDigits('${p.issuedCount} / ${p.items.length}'), label: 'certificates_earned'.tr),
                    ],
                  ),
                  // each control stays a node of its own for a screen reader
                  body: Semantics(
                    container: true,
                    explicitChildNodes: true,
                    child: AppWidthBox(width: AppWidth.wide, child: AppCard(child: body)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The certificates as outlined rows, two columns from a wide page.
class CertificateRows extends StatelessWidget {
  const CertificateRows({super.key, required this.items});

  final List<MyCertificate> items;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final two = box.maxWidth >= AppWidth.form.max * 1.4;
        final rows = [for (final cert in items) _CertificateCard(cert: cert, width: (two ? (box.maxWidth - AppSpace.sm) / 2 : box.maxWidth) - AppSpace.md * 2)];
        if (!two) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, r) in rows.indexed) ...[if (i > 0) AppSpace.gapSm, r],
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < rows.length; i += 2) ...[
            if (i > 0) AppSpace.gapSm,
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: rows[i]),
                AppSpace.gapSm,
                Expanded(child: i + 1 < rows.length ? rows[i + 1] : const SizedBox.shrink()),
              ]),
            ),
          ],
        ]);
      });
}

class _CertificateCard extends StatelessWidget {
  final MyCertificate cert;

  /// The room inside the row (its two-column twin needs intrinsic heights, so it can't measure itself).
  final double width;

  const _CertificateCard({required this.cert, required this.width});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ar = _isArabic(context);
    final p = context.watch<MyCertificatesProvider>();
    final busy = p.busyCertIds.contains(cert.certificateId);

    final (tone, icon) = switch (cert.state) {
      MyCertState.issued => (c.kit.warn, Icons.workspace_premium_rounded),
      MyCertState.readySoon => (c.kit.ok, Icons.hourglass_top_rounded),
      MyCertState.pending => (c.kit.primaryTone, Icons.schedule_rounded),
      MyCertState.rejected => (c.kit.live, Icons.close_rounded),
      MyCertState.available => (appKitTone(context, AppTone.neutral), Icons.lock_outline_rounded),
    };
    final fact = switch (cert.state) {
      MyCertState.issued => cert.issuedAt == null ? null : AppTime.date(cert.issuedAt!, pattern: 'MMMM y'),
      MyCertState.pending when cert.requestedAt != null => AppTime.date(cert.requestedAt!),
      _ => '${appPercent(cert.progress)} ${'complete_label'.tr}',
    };
    final rejected = cert.state == MyCertState.rejected && (cert.rejectionReason ?? '').isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: c.kit.line),
      ),
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ExcludeSemantics(child: AppIconBox(icon: icon, tone: tone, solid: true, size: AppTouch.primary)),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(cert.title, style: AppType.tileTitle(context), maxLines: 2, overflow: TextOverflow.ellipsis),
              AppSpace.gapXs,
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                _StateChip(state: cert.state),
                if (fact != null) Text(fact, style: AppType.meta(context)),
              ]),
            ]),
          ),
          if (cert.isIssued)
            IconButton(
              tooltip: AppConfig.lang == 'ar' ? 'عرض الشهادة' : 'View certificate',
              icon: Icon(Icons.visibility_outlined, size: AppIconSize.lg, color: c.textMedium),
              onPressed: () => _openFull(context, cert, ar),
            ),
        ]),
        if (cert.state == MyCertState.available) ...[
          AppSpace.gapSm,
          _ProgressLine(value: (cert.progress / 100).clamp(0.0, 1.0)),
        ],
        if (rejected) ...[
          AppSpace.gapXs,
          Text('${'certificate_rejected_reason'.tr}: ${cert.rejectionReason}', style: AppType.meta(context).copyWith(color: c.kit.live.ink)),
        ],
        AppSpace.gapXs,
        Builder(builder: (context) {
          final about = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
            EntityChip(EntityRef(EntityKind.course, cert.courseId, label: cert.courseNameAr, labelEn: cert.courseNameEn)),
            if (cert.teacherName != null) Text(cert.teacherName!, style: AppType.meta(context)),
          ]);
          final actions = _Actions(cert: cert, busy: busy);
          // a small phone, large text, or a sentence instead of a button: under the course, not beside it
          if (width < AppTouch.min * 6 || MediaQuery.textScalerOf(context).scale(10) > 11.5 || cert.state == MyCertState.readySoon) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              about,
              AppSpace.gapXs,
              Align(alignment: AlignmentDirectional.centerEnd, child: actions),
            ]);
          }
          return Row(children: [
            Expanded(child: about),
            AppSpace.gapXs,
            ConstrainedBox(constraints: BoxConstraints(maxWidth: width * .6), child: actions),
          ]);
        }),
      ]),
    );
  }

  void _openFull(BuildContext context, MyCertificate cert, bool ar) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: context.colors.heroShade,
        insetPadding: const EdgeInsets.all(AppSpace.sm),
        child: Stack(children: [
          InteractiveViewer(
            child: Image.network(
              cert.urlFor(ar)!,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => SizedBox(
                height: 240,
                child: Center(child: Icon(Icons.broken_image_outlined, color: context.colors.onHeroMuted, size: 40)),
              ),
            ),
          ),
          PositionedDirectional(
            top: AppSpace.xxs,
            end: AppSpace.xxs,
            child: IconButton(
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              icon: Icon(Icons.close_rounded, color: context.colors.onHero),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ]),
      ),
    );
  }
}

/// The progress of a certificate that is not issued yet: a thin bar that fills once.
class _ProgressLine extends StatelessWidget {
  const _ProgressLine({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.pill);
    return ExcludeSemantics(
      child: SizedBox(
        height: AppSpace.xs - AppSpace.xxs / 2,
        child: DecoratedBox(
          decoration: BoxDecoration(color: c.primaryTint, borderRadius: radius),
          child: AppFill(
            value: value,
            builder: (context, v) => Align(
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(
                widthFactor: v,
                heightFactor: 1,
                child: DecoratedBox(decoration: BoxDecoration(color: c.primaryFill, borderRadius: radius)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StateChip extends StatelessWidget {
  final MyCertState state;

  const _StateChip({required this.state});

  @override
  Widget build(BuildContext context) {
    final (label, tone) = switch (state) {
      MyCertState.issued => ('cert_state_issued'.tr, AppTone.success),
      MyCertState.pending => ('cert_state_pending'.tr, AppTone.warning),
      MyCertState.readySoon => ('cert_state_ready_soon'.tr, AppTone.brand),
      MyCertState.rejected => ('cert_state_rejected'.tr, AppTone.danger),
      MyCertState.available => ('cert_state_available'.tr, AppTone.neutral),
    };
    return AppStatusBadge(label: label, tone: tone);
  }
}

class _Actions extends StatelessWidget {
  final MyCertificate cert;
  final bool busy;

  const _Actions({required this.cert, required this.busy});

  @override
  Widget build(BuildContext context) {
    final p = context.read<MyCertificatesProvider>();

    if (busy) {
      return const Center(child: SizedBox(width: AppIconSize.lg, height: AppIconSize.lg, child: AppLoadingIndicator()));
    }

    switch (cert.state) {
      case MyCertState.issued:
        return _DownloadButton(cert: cert);

      case MyCertState.pending:
        return AppButton.secondary(
          label: 'cancel_certificate_request'.tr,
          size: AppButtonSize.sm,
          onPressed: () async {
            final ok = await p.cancelRequest(cert.certificateId);
            if (context.mounted) {
              _toast(context, ok ? 'certificate_request_cancelled'.tr : 'certificate_action_failed'.tr, error: !ok);
            }
          },
        );

      case MyCertState.readySoon:
        return Align(alignment: AlignmentDirectional.centerStart, child: Text('certificate_being_prepared'.tr, style: AppType.meta(context)));

      case MyCertState.rejected:
      case MyCertState.available:
        // the course is not finished (the pill says so) and the certificate comes by itself on completion: asking
        // early is an option, not the card's main move, so it is tonal rather than the solid primary (D-752)
        return AppButton.tonal(
          label: 'request_certificate'.tr,
          glyph: 'send',
          size: AppButtonSize.sm,
          onPressed: () => _askAndRequest(context, p),
        );
    }
  }

  Future<void> _askAndRequest(BuildContext context, MyCertificatesProvider p) async {
    final note = await showAppSheet<String>(context, (_) => const CertificateRequestSheet());
    if (note == null) return;

    final status = await p.requestCertificate(cert.certificateId, note: note);
    if (!context.mounted) return;
    if (status == 'issued') {
      _toast(context, 'certificate_issued_now'.tr);
    } else if (status == 'pending') {
      _toast(context, 'certificate_request_sent'.tr);
    } else {
      _toast(context, 'certificate_action_failed'.tr, error: true);
    }
  }
}

class _DownloadButton extends StatelessWidget {
  final MyCertificate cert;

  const _DownloadButton({required this.cert});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<MyCertificatesProvider>();
    final c = context.colors;
    final downloading = p.downloadingIds.contains(cert.certificateId);

    Future<void> go(bool arabic) async {
      final ok = await p.download(cert, arabic: arabic);
      if (context.mounted) {
        _toast(context, ok ? 'certificate_saved'.tr : 'certificate_action_failed'.tr, error: !ok);
      }
    }

    // the button keeps its width while the file is fetched (its spinner sits over the label)
    final download = AppButton.primary(
      label: 'download_certificate'.tr,
      glyph: 'download',
      busy: downloading,
      size: AppButtonSize.sm,
      onPressed: downloading ? null : () => go(cert.hasArabic ? _isArabic(context) : false),
    );

    // Only one language exists (older certificates) → single button.
    if (!cert.hasArabic) return download;

    return Row(mainAxisSize: MainAxisSize.min, children: [
      Flexible(child: download),
      AppSpace.gapXs,
      PopupMenuButton<bool>(
        tooltip: 'certificate_other_language'.tr,
        enabled: !downloading,
        icon: Icon(Icons.translate_rounded, color: appInk(context, c.primary), size: AppIconSize.lg),
        onSelected: go,
        itemBuilder: (_) => [
          PopupMenuItem(value: true, child: Text('العربية')),
          const PopupMenuItem(value: false, child: Text('English')),
        ],
      ),
    ]);
  }
}

/// "Request the certificate": the note to the teacher (optional). Pops the note, or null when it is closed.
class CertificateRequestSheet extends StatefulWidget {
  const CertificateRequestSheet({super.key});

  @override
  State<CertificateRequestSheet> createState() => _CertificateRequestSheetState();
}

class _CertificateRequestSheetState extends State<CertificateRequestSheet> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppSheetContent(title: 'request_certificate'.tr, children: [
        Text('request_certificate_hint'.tr, style: AppType.body(context)),
        AppSpace.gapMd,
        AppField(controller: _note, label: 'certificate_request_note_hint'.tr, maxLines: 3, maxLength: 500),
        AppSpace.gapMd,
        AppButton.primary(label: 'send_btn'.tr, glyph: 'send', expand: true, onPressed: () => Navigator.pop(context, _note.text)),
      ]);
}
