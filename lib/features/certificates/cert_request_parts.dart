// features/certificates/cert_request_parts.dart
//
// The pieces of the teacher's certificate requests page from plain values (redesign Tea2Certs, "Students"):
//   CertificateRequestCard   one request: the completion ring, the student and the course, how long it waited, the
//                            student's note, Approve / Reject; Reject opens the reason field in the card itself
//   CertVerifyCard           "Verify a certificate": a number in, the answer under it
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_progress.dart' show AppProgressRing;
import 'package:flutter_education_app/design/master_detail/entity_chip.dart';
import 'package:flutter_education_app/features/certificates/issue/cert_issue_api.dart';
import 'package:flutter_education_app/features/certificates/issue/cert_issue_logic.dart' show CertVerifyStatus, VerifyResult;

/// "Asked 2 hours ago": the wait, in hours up to a day and in days after it.
String certAskedAgo(DateTime? at, {DateTime? now}) {
  if (at == null) return 'a2k_cert_waiting'.tr;
  final d = (now ?? DateTime.now()).difference(at);
  if (d.inHours < 1) return 't7_asked_now'.tr;
  final t = d.inHours < 24 ? hoursText(d.inHours) : daysText(d.inDays);
  return 't7_asked_ago'.tr.replaceAll('{t}', t);
}

/// One certificate request.
class CertificateRequestCard extends StatefulWidget {
  const CertificateRequestCard({
    super.key,
    required this.studentName,
    required this.courseName,
    required this.progress,
    required this.onApprove,
    required this.onReject,
    this.createdAt,
    this.note,
    this.busy = false,
    this.studentRef,
    this.courseRef,
  });

  final String studentName, courseName;

  /// 0..100.
  final double progress;
  final DateTime? createdAt;
  final String? note;
  final bool busy;
  final VoidCallback onApprove;

  /// Called with the typed reason (empty = none).
  final ValueChanged<String> onReject;

  /// What the student and the course names open (the shared detail panel); null = plain text.
  final EntityRef? studentRef, courseRef;

  @override
  State<CertificateRequestCard> createState() => _CertificateRequestCardState();
}

class _CertificateRequestCardState extends State<CertificateRequestCard> {
  final _reason = TextEditingController();
  bool _rejecting = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Widget _link(EntityRef? ref, Widget child) => ref == null ? child : EntityLink(ref, borderRadius: AppRadius.chipAll, child: child);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final done = widget.progress >= 100;
    final ring = AppProgressRing(
      value: widget.progress / 100,
      size: AppDashSize.avatarSm,
      stroke: 6,
      tone: done ? c.kit.ok : c.kit.warn,
      label: appPercent(widget.progress.round()),
      labelStyle: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w800),
      semanticLabel: widget.studentName,
    );
    final who = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      _link(widget.studentRef, Text(widget.studentName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context))),
      _link(
        widget.courseRef,
        Text(widget.courseName, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.kit.primaryTone.ink, fontWeight: FontWeight.w700)),
      ),
      Text(certAskedAgo(widget.createdAt), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
    ]);
    final note = (widget.note ?? '').trim();
    final noteBox = note.isEmpty
        ? null
        : Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
            decoration: BoxDecoration(
              color: c.cardBg,
              borderRadius: BorderRadius.circular(AppRadius.tile),
              border: Border.all(color: c.kit.line, width: AppBorder.strong),
            ),
            child: Text(note, style: AppType.body(context).copyWith(color: c.textDark)),
          );

    Widget actions(bool wide) {
      if (_rejecting) {
        final confirm = AppButton.danger(
          key: const ValueKey('cert_request.reject_confirm'),
          dangerOutline: true,
          label: 't7_reject_confirm'.tr,
          expand: !wide,
          onPressed: widget.busy ? null : () => widget.onReject(_reason.text.trim()),
        );
        final back = AppButton.secondary(
          key: const ValueKey('cert_request.reject_back'),
          label: 't7_reject_back'.tr,
          expand: !wide,
          onPressed: () => setState(() => _rejecting = false),
        );
        return wide
            ? Row(mainAxisSize: MainAxisSize.min, children: [confirm, AppSpace.gapXs, back])
            : Row(children: [Expanded(child: confirm), AppSpace.gapXs, Expanded(child: back)]);
      }
      final approve = AppButton.primary(
        key: const ValueKey('cert_request.approve'),
        busy: widget.busy,
        glyph: 'send',
        label: 'approve_and_send'.tr,
        expand: !wide,
        onPressed: widget.busy ? null : widget.onApprove,
      );
      final reject = AppButton.secondary(
        key: const ValueKey('cert_request.reject'),
        label: 'reject'.tr,
        onPressed: widget.busy ? null : () => setState(() => _rejecting = true),
      );
      return wide
          ? Row(mainAxisSize: MainAxisSize.min, children: [approve, AppSpace.gapXs, reject])
          : Row(children: [Expanded(child: approve), AppSpace.gapXs, reject]);
    }

    final reasonField = _rejecting
        ? AppField(
            key: const ValueKey('cert_request.reason'),
            controller: _reason,
            label: 'rejection_reason_optional'.tr,
            autofocus: true,
          )
        : null;

    return AppCard(
      child: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= AppWidth.control * 1.6;
        final head = Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          ring,
          AppSpace.gapMd,
          Expanded(child: who),
          if (wide && !_rejecting && noteBox == null) ...[AppSpace.gapMd, actions(true)],
        ]);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          head,
          if (noteBox != null) ...[AppSpace.gapSm, noteBox],
          if (reasonField != null) ...[AppSpace.gapSm, reasonField],
          if (!(wide && !_rejecting && noteBox == null)) ...[
            AppSpace.gapSm,
            wide ? Align(alignment: AlignmentDirectional.centerEnd, child: actions(true)) : actions(false),
          ],
        ]);
      }),
    );
  }
}

/// "Verify a certificate": the certificate's number in, valid / revoked with who and when under it.
class CertVerifyCard extends StatefulWidget {
  const CertVerifyCard({super.key, this.lookup});

  /// The number's lookup (a test); null = the server's.
  final Future<VerifyResult> Function(String number)? lookup;

  @override
  State<CertVerifyCard> createState() => _CertVerifyCardState();
}

class _CertVerifyCardState extends State<CertVerifyCard> {
  final _number = TextEditingController();
  VerifyResult? _result;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  Future<void> _check(String raw) async {
    final n = raw.trim();
    if (n.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await (widget.lookup ?? CertIssueApi.lookup)(n);
      if (mounted) setState(() => _result = r);
    } catch (_) {
      if (mounted) {
        setState(() {
          _result = null;
          _error = 'cv_bad_number'.tr;
        });
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = _result;
    final ok = r != null && r.valid && r.state == CertVerifyStatus.valid;
    final tone = ok ? c.kit.ok : c.kit.error;
    return AppCard(
      title: 'cv_entry_title'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppField(
          key: const ValueKey('cert_verify.number'),
          controller: _number,
          label: 'cv_number_label'.tr,
          hint: 'ALF-2026-0412-88',
          ltr: true,
          errorText: _error,
          textInputAction: TextInputAction.search,
          onSubmitted: _check,
          suffix: _busy
              ? const Padding(padding: EdgeInsets.all(AppSpace.sm), child: SizedBox.square(dimension: AppIconSize.md, child: CircularProgressIndicator(strokeWidth: 2)))
              : IconButton(
                  tooltip: 'cv_verify'.tr,
                  icon: const Icon(Icons.search_rounded),
                  onPressed: () => _check(_number.text),
                ),
        ),
        if (r != null) ...[
          AppSpace.gapSm,
          Container(
            key: const ValueKey('cert_verify.result'),
            padding: const EdgeInsets.all(AppSpace.md),
            decoration: BoxDecoration(
              color: tone.tint,
              borderRadius: BorderRadius.circular(AppRadius.tile),
              border: Border.all(color: tone.color.withValues(alpha: .35), width: AppBorder.hairline),
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(ok ? Icons.check_rounded : Icons.block_rounded, size: AppIconSize.md, color: tone.ink),
              AppSpace.gapXs,
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: ok ? 'cv_valid'.tr : 'cv_revoked'.tr, style: const TextStyle(fontWeight: FontWeight.w800)),
                    TextSpan(text: ' · ${r.recipientName}${(r.title ?? '').isEmpty ? '' : ' · ${r.title}'}'),
                    if (r.issuedAt != null) TextSpan(text: ' · ${AppTime.date(r.issuedAt!)}'),
                  ]),
                  style: AppType.label(context).copyWith(color: tone.ink),
                ),
              ),
            ]),
          ),
        ],
      ]),
    );
  }
}
