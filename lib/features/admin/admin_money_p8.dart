// Phase 8 money screens (app): fee policy, per-organization fee overrides, refunds, the ledger report.
//
//   GET  /admin/fees                         `policy` {fee_bearer, student_share, vat_on, is_default, …}
//   PUT  /admin/fees/policy                  {fee_bearer?, student_share?, vat_on?} | {reset: true}      (super admin)
//   GET|PUT /admin/fees/orgs/{id}            settings (null = inherit) + effective; {reset: true}        (super admin)
//   POST /payments/{id}/refund               {amount?, reason?, idempotency_key?, manual?, force?}; 202 = pending
//   POST /payments/refunds/{id}/resolve      {action: reconcile|succeeded|failed, reason?}
//   GET  /admin/finance/ledger-report        group_by=teacher|org|month, date_from, date_to, currency, format=json|csv
//
// Every write is super-admin only on the server: an admin sees the same screens read-only. The pure parts
// ([FeePolicy], [FeePolicyDraft], [OrgFeeSettings], [OrgFeeDraft], [RefundDraft], [RefundOutcome], [LedgerReport],
// [feeCodeText]) are unit-tested; the forms are presentational and run under the layout harness.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber, appPercent;
import 'package:flutter_education_app/design/app_icons.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show EngineResult, engineCall;
import 'sup/sup_home_body.dart' show supMoney;
import 'sup/sup_kit.dart';
import 'sup/sup_parts_e.dart' show SupConseq, SupConseqBox;
import 'sup/sup_parts_fin.dart';
import 'sup/sup_parts_a.dart' show SupFigureGrid;
import 'sup/sup_parts_d.dart'
    show SupBanner, SupBannerTone, SupConsequence, SupGrid, SupOptionCard, SupPanel, showSupConfirm, supRoleTone, supUnsavedText;
import 'admin_fees_page.dart' show AdminFeesPage;
import 'admin_list.dart' show AdminAvatar;
import 'admin_finance_page.dart' show AdminFinancePage;
import 'admin_payouts_page.dart' show AdminPayoutsPage;
import 'admin_common.dart' show asBool, asDouble, asInt, asMap, asMapList, asStr, asStrOrNull, isSuperNow, shortDateTime, t;

// ── shared pure helpers (also used by the feedback / RAG library screens) ───────────────────────────────────────

/// "12,5" · "١٢٫٥" · " 7 " → 12.5 / 12.5 / 7; null when it is not a number.
double? parseNum(String s) {
  var x = s.trim();
  if (x.isEmpty) return null;
  const ar = '٠١٢٣٤٥٦٧٨٩';
  final b = StringBuffer();
  for (final r in x.runes) {
    final ch = String.fromCharCode(r);
    final i = ar.indexOf(ch);
    b.write(i >= 0 ? '$i' : (ch == '٫' ? '.' : ch));
  }
  x = b.toString();
  // a comma is a thousands separator only ("1,000" = 1000), never a decimal point: refunding 1 instead of 1000 must be impossible
  if (RegExp(r'^\d{1,3}(,\d{3})+(\.\d+)?$').hasMatch(x)) x = x.replaceAll(',', '');
  if (x.contains(',') || x.contains('،')) return null;
  return double.tryParse(x);
}

/// "2,5" · "٢،٥" · "12.5" · "1,000" → 2.5 / 2.5 / 12.5 / 1000. [parseNum] reads Arabic digits and refuses a lone
/// comma (it could be a thousands separator); here a comma followed by one or two digits at the very end is a
/// decimal comma, because nobody types "2,5" to mean 25.
double? parseAmountLoose(String s) {
  final v = parseNum(s);
  if (v != null) return v;
  final m = RegExp(r'^([0-9٠-٩]+)[,،]([0-9٠-٩]{1,2})$').firstMatch(s.trim());
  if (m == null) return null;
  return parseNum('${m[1]}.${m[2]}');
}

String numText(num? v) {
  if (v == null) return '';
  final d = v.toDouble();
  return d == d.truncateToDouble() ? d.toStringAsFixed(0) : '$d';
}

/// Saves downloaded bytes (browser download · Downloads · share sheet, whichever the platform offers).
/// A file name from server data made safe to save: no path separators or control characters, a sane length.
String safeFileName(String raw, {String fallback = 'download'}) {
  var s = raw.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '_').replaceAll(RegExp(r'\.{2,}'), '.').trim();
  s = s.replaceAll(RegExp(r'^[.\s_]+'), '');
  if (s.length > 120) s = s.substring(s.length - 120);
  return s.isEmpty ? fallback : s;
}

Future<void> p8SaveBytes(Uint8List bytes, String rawName, {String mime = 'application/octet-stream'}) async {
  final filename = safeFileName(rawName);
  final dot = filename.lastIndexOf('.');
  final name = dot > 0 ? filename.substring(0, dot) : filename;
  final ext = dot > 0 ? filename.substring(dot + 1) : '';
  await FileSaver.instance.saveFile(
      name: name, bytes: bytes, fileExtension: ext, mimeType: MimeType.custom, customMimeType: mime);
}

/// Server codes of the fee / refund / ledger routes as bilingual text; [fallback] (the server's own message) otherwise.
String feeCodeText(String? code, String fallback) => switch (code) {
      'super_admin_required' || 'fee_settings_super_admin_only' =>
        t('تعديل الرسوم للمشرف العام فقط', 'Only the super admin can change fees'),
      'refund_not_completed' => t('الدفعة غير مكتملة فلا يمكن استردادها', 'This payment is not completed, so it cannot be refunded'),
      'refund_invalid_amount' => t('مبلغ الاسترداد غير صالح', 'The refund amount is not valid'),
      'refund_exceeds_remaining' => t('المبلغ أكبر من المتبقي القابل للاسترداد', 'The amount is more than what is left to refund'),
      'refund_not_supported' => t('بوابة الدفع لا تدعم الاسترداد الآلي — استخدم الاسترداد اليدوي', 'The gateway cannot refund by API — use a manual refund'),
      'refund_key_conflict' => t('مفتاح العملية استُخدم لمبلغ آخر', 'This request key was used for another amount'),
      'refund_in_progress' => t('هناك استرداد قيد التنفيذ لهذه الدفعة', 'A refund is already in progress for this payment'),
      'refund_gateway_failed' => t('رفضت البوابة الاسترداد أو تعذر الوصول إليها', 'The gateway refused the refund or could not be reached'),
      'refund_failed' => t('فشلت هذه العملية سابقاً — ابدأ عملية جديدة', 'This request failed earlier — start a new one'),
      'refund_manual_forbidden' => t('الاسترداد اليدوي للمشرف العام فقط', 'Manual refunds are for the super admin only'),
      'refund_manual_needs_force' => t('هذه البوابة تسترد آلياً — فعّل «إجبار» واكتب السبب لتسجيل استرداد يدوي', 'This gateway refunds by API — tick "Force" and give a reason to record a manual refund'),
      'refund_external_recorded' => t('سُجّل استرداد تم من لوحة بوابة الدفع مباشرة — راجع المتبقي ثم أعد المحاولة', 'A refund made in the gateway dashboard was just recorded — check what is left, then try again'),
      'reason_required' => t('اكتب السبب', 'A reason is required'),
      'currency_mismatch' => t('عملة الدورة تختلف عن عملة البوابة', 'The course currency differs from the gateway currency'),
      'orgs_disabled' => t('المؤسسات متوقفة على المنصة', 'Organizations are switched off on the platform'),
      _ => fallback,
    };

// ── fee policy ────────────────────────────────────────────────────────────────────────────────────────────────

const feeBearers = ['both', 'student', 'teacher', 'split'];
const vatBases = ['fee', 'price', 'none'];

String feeBearerText(String v) => switch (v) {
      'both' => t('كل طرف يتحمل رسومه (افتراضي)', 'Each side pays its own (default)'),
      'student' => t('الطالب يتحمل الرسوم كلها', 'The student pays the whole fee'),
      'teacher' => t('المعلّم يتحمل الرسوم كلها', 'The teacher pays the whole fee'),
      'split' => t('تقسيم الرسوم بنسبة', 'Split the fee by a share'),
      _ => v,
    };

String vatBaseText(String v) => switch (v) {
      'fee' => t('على رسوم المنصة (افتراضي)', 'On the platform fee (default)'),
      'price' => t('على سعر الدورة', 'On the course price'),
      'none' => t('بدون ضريبة', 'No VAT'),
      _ => v,
    };

class FeePolicy {
  const FeePolicy({this.feeBearer = 'both', this.studentShare = 0.5, this.vatOn = 'fee', this.isDefault = true});
  final String feeBearer;
  final double studentShare; // 0..1
  final String vatOn;
  final bool isDefault;

  factory FeePolicy.fromJson(Map<String, dynamic> j) => FeePolicy(
      feeBearer: feeBearers.contains(j['fee_bearer']) ? '${j['fee_bearer']}' : 'both',
      studentShare: (asDouble(j['student_share'], 0.5)).clamp(0.0, 1.0),
      vatOn: vatBases.contains(j['vat_on']) ? '${j['vat_on']}' : 'fee',
      isDefault: j['is_default'] is bool ? j['is_default'] as bool : true);
}

/// The editor's state. [share] is typed as a percentage (0–100) and sent as 0–1.
class FeePolicyDraft {
  FeePolicyDraft({this.bearer = 'both', this.share = '50', this.vatOn = 'fee'});
  String bearer;
  String share;
  String vatOn;

  factory FeePolicyDraft.of(FeePolicy p) => FeePolicyDraft(bearer: p.feeBearer, share: numText(p.studentShare * 100), vatOn: p.vatOn);

  /// null when valid, else a code ('bad_share' …).
  String? validate() {
    if (!feeBearers.contains(bearer) || !vatBases.contains(vatOn)) return 'bad_choice';
    if (bearer == 'split') {
      final s = parseNum(share);
      if (s == null || s < 0 || s > 100) return 'bad_share';
    }
    return null;
  }

  Map<String, dynamic> body() => {
        'fee_bearer': bearer,
        if (bearer == 'split') 'student_share': (parseNum(share)! / 100),
        'vat_on': vatOn,
      };
}

String draftErrorText(String code) => switch (code) {
      'bad_share' => t('حصة الطالب بين 0 و100', 'The student share must be between 0 and 100'),
      'bad_percent' => t('النسبة بين 0 و100', 'A percentage must be between 0 and 100'),
      'bad_fixed' => t('المبلغ الثابت بين 0 و10000', 'The fixed amount must be between 0 and 10000'),
      'bad_amount' => t('أدخل مبلغاً صحيحاً أكبر من صفر', 'Enter a valid amount above zero'),
      'amount_exceeds' => t('المبلغ أكبر من المتبقي', 'The amount is more than what is left'),
      'reason_required' => t('اكتب السبب', 'A reason is required'),
      'manual_super_only' => t('الاسترداد اليدوي للمشرف العام فقط', 'Manual refunds are for the super admin only'),
      'bad_days' => t('مدة الاحتفاظ بين 1 و3650 يوماً', 'Retention must be between 1 and 3650 days'),
      'title_required' => t('اكتب عنواناً', 'A title is required'),
      'file_required' => t('اختر ملفاً', 'Pick a file'),
      'course_required' => t('اختر المقرر', 'Pick the course'),
      _ => t('تحقق من الحقول', 'Check the fields'),
    };

// ── per-organization overrides ────────────────────────────────────────────────────────────────────────────────

class OrgFeeSettings {
  const OrgFeeSettings(this.orgId, this.own, this.effective);
  final int orgId;

  /// the organization's own values; null = inherit
  final Map<String, dynamic> own;
  final Map<String, dynamic> effective;

  factory OrgFeeSettings.fromJson(Map<String, dynamic> j) =>
      OrgFeeSettings(asInt(j['org_id']), asMap(j['settings']), asMap(j['effective']));

  /// true when at least one field overrides the platform value
  bool get customised => own.values.any((v) => v != null);
}

/// Text fields: '' = inherit. Percent fields are typed 0–100; [share] 0–100 (sent as 0–1).
class OrgFeeDraft {
  OrgFeeDraft({this.platformPercent = '', this.platformFixed = '', this.bearer = '', this.share = '', this.vatPercent = '',
      this.vatOn = '', this.teacherVatPercent = ''});
  String platformPercent, platformFixed, bearer, share, vatPercent, vatOn, teacherVatPercent;

  factory OrgFeeDraft.of(OrgFeeSettings s) {
    String n(String k, [double mul = 1]) => s.own[k] == null ? '' : numText(asDouble(s.own[k]) * mul);
    return OrgFeeDraft(
        platformPercent: n('platform_percent'),
        platformFixed: n('platform_fixed'),
        bearer: asStr(s.own['fee_bearer']),
        share: n('student_share', 100),
        vatPercent: n('vat_percent'),
        vatOn: asStr(s.own['vat_on']),
        teacherVatPercent: n('teacher_vat_percent'));
  }

  String? validate() {
    for (final f in [platformPercent, vatPercent, teacherVatPercent]) {
      if (f.trim().isEmpty) continue;
      final v = parseNum(f);
      if (v == null || v < 0 || v > 100) return 'bad_percent';
    }
    if (platformFixed.trim().isNotEmpty) {
      final v = parseNum(platformFixed);
      if (v == null || v < 0 || v > 10000) return 'bad_fixed';
    }
    if (share.trim().isNotEmpty) {
      final v = parseNum(share);
      if (v == null || v < 0 || v > 100) return 'bad_share';
    }
    return null;
  }

  /// Every field is sent (null = inherit), so clearing a value really goes back to the platform's.
  Map<String, dynamic> body() {
    double? n(String s, [double div = 1]) => s.trim().isEmpty ? null : parseNum(s)! / div;
    return {
      'platform_percent': n(platformPercent),
      'platform_fixed': n(platformFixed),
      'fee_bearer': bearer.isEmpty ? null : bearer,
      'student_share': n(share, 100),
      'vat_percent': n(vatPercent),
      'vat_on': vatOn.isEmpty ? null : vatOn,
      'teacher_vat_percent': n(teacherVatPercent),
    };
  }
}

// ── refunds ───────────────────────────────────────────────────────────────────────────────────────────────────

class RefundDraft {
  RefundDraft({this.amount = '', this.reason = '', this.manual = false, this.force = false, this.remaining, String? key})
      : key = key ?? newRefundKey();
  String amount, reason;
  bool manual, force;

  /// what is still refundable (major units); null = unknown
  double? remaining;

  /// reused on every retry of the same sheet so a double tap never refunds twice
  final String key;

  static String newRefundKey() => 'app-${DateTime.now().microsecondsSinceEpoch}-${math.Random().nextInt(1 << 30)}';

  String? validate({required bool superAdmin}) {
    if (amount.trim().isNotEmpty) {
      final a = parseNum(amount);
      if (a == null || a <= 0) return 'bad_amount';
      if (remaining != null && a > remaining! + 0.0001) return 'amount_exceeds';
    }
    if ((manual || force) && !superAdmin) return 'manual_super_only';
    if (force && !manual) return 'bad_choice';
    if (force && reason.trim().isEmpty) return 'reason_required';
    return null;
  }

  Map<String, dynamic> body() => {
        if (amount.trim().isNotEmpty) 'amount': parseNum(amount),
        if (reason.trim().isNotEmpty) 'reason': reason.trim(),
        'idempotency_key': key,
        if (manual) 'manual': true,
        if (force) 'force': true,
      };
}

class RefundOutcome {
  const RefundOutcome(this.id, this.status, this.amount, this.currency, this.outcomeUnknown, this.manual, this.refundedAmount);
  final int id;
  final String status; // succeeded | pending | failed
  final double amount;
  final String currency;
  final bool outcomeUnknown;
  final bool manual;
  final double? refundedAmount;

  bool get pending => status == 'pending';

  /// the response of `/refund` (PaymentResponse + refund{…}) or of `/resolve` ({refund})
  factory RefundOutcome.fromJson(Map<String, dynamic> j) {
    final r = asMap(j['refund']);
    return RefundOutcome(asInt(r['id']), asStr(r['status'], 'succeeded'), asDouble(r['amount']), asStr(r['currency']),
        asBool(r['outcome_unknown']), asBool(r['manual']), j['refunded_amount'] == null ? null : asDouble(j['refunded_amount']));
  }
}

/// 409 `refund_external_recorded` `{recorded, remaining}` (major units): before calling the gateway the server found a
/// refund made in the gateway's own dashboard, recorded it, and refunded nothing. Nothing was reserved, so a retry with
/// the same idempotency key is safe — but the admin must first see what is left (they may be about to refund it twice).
class RefundExternalRecorded {
  const RefundExternalRecorded(this.recorded, this.remaining);
  final double recorded;

  /// what is still refundable after the recorded refund; null = the server did not say
  final double? remaining;

  bool get nothingLeft => remaining != null && remaining! <= 0.0001;

  static RefundExternalRecorded? from(EngineResult r) {
    if (r.ok || r.code != 'refund_external_recorded') return null;
    final d = r.detail;
    return RefundExternalRecorded(asDouble(d['recorded']), d['remaining'] == null ? null : asDouble(d['remaining']));
  }

  String text(String? currency) {
    final head = t('وُجد استرداد بقيمة ${finMoney(recorded, currency)} تم من لوحة بوابة الدفع مباشرة، وسُجّل الآن. لم يُسترد شيء من طلبك.',
        'A refund of ${finMoney(recorded, currency)} made in the gateway dashboard was found and recorded. Nothing of your request was refunded.');
    if (remaining == null) return '$head ${t('راجع المبلغ المتبقي ثم أعد المحاولة.', 'Check what is left, then try again.')}';
    if (nothingLeft) return '$head ${t('لم يبقَ شيء للاسترداد.', 'Nothing is left to refund.')}';
    return '$head ${t('المتبقي القابل للاسترداد الآن', 'Left to refund now')}: ${finMoney(remaining!, currency)}. '
        '${t('راجع المبلغ ثم أعد المحاولة إن لزم.', 'Check the amount, then try again if still needed.')}';
  }
}

/// What a payment row says about refunds (`GET /admin/finance/payments` items): `refunded_amount` (succeeded refunds,
/// partial included) and `refundable_amount` (0 unless the payment is completed). An older server sends neither: then
/// the whole amount counts as refundable, as before.
({double refunded, double? refundable}) paymentRefundFigures(Map<String, dynamic> p) {
  final refunded = p['refunded_amount'] == null ? 0.0 : asDouble(p['refunded_amount']);
  final double? refundable = p['refundable_amount'] != null
      ? asDouble(p['refundable_amount'])
      : (p['amount'] == null ? null : math.max(0.0, asDouble(p['amount']) - refunded));
  return (refunded: refunded, refundable: refundable);
}

String refundStatusText(String s) => switch (s) {
      'succeeded' || 'completed' => t('تم الاسترداد', 'Refunded'),
      'pending' => t('قيد التأكيد', 'Pending'),
      'failed' => t('فشل', 'Failed'),
      _ => s,
    };

// ── ledger report ─────────────────────────────────────────────────────────────────────────────────────────────

const ledgerMetrics = ['collected', 'refunded', 'teacher_net', 'clawback', 'paid_out', 'teacher_balance', 'platform', 'tax', 'gateway'];

String ledgerMetricText(String m) => switch (m) {
      'collected' => t('المحصّل', 'Collected'),
      'refunded' => t('المسترد', 'Refunded'),
      'teacher_net' => t('صافي المعلّم', 'Teacher net'),
      'clawback' => t('الاسترجاع', 'Clawback'),
      'paid_out' => t('المدفوع للمعلّم', 'Paid out'),
      'teacher_balance' => t('رصيد المعلّم', 'Teacher balance'),
      'platform' => t('المنصة', 'Platform'),
      'tax' => t('الضريبة', 'Tax'),
      'gateway' => t('البوابة', 'Gateway'),
      _ => m,
    };

String ledgerGroupText(String g) => switch (g) {
      'teacher' => t('المعلّم', 'Teacher'),
      'org' => t('المؤسسة', 'Organization'),
      'month' => t('الشهر', 'Month'),
      _ => g,
    };

class LedgerRow {
  const LedgerRow(this.key, this.label, this.currency, this.values);
  final String key;
  final String label;
  final String currency;
  final Map<String, double> values;
}

class LedgerReport {
  const LedgerReport(this.groupBy, this.rows, this.totals, this.groups, this.unbalanced,
      {this.previous = const {}, this.pending = const [], this.pendingCount});
  final String groupBy;
  final List<LedgerRow> rows;
  final Map<String, Map<String, double>> totals; // currency → metric → amount
  final int groups;
  final int unbalanced;

  /// The month before the filtered range, as [totals] (empty while the server does not send it).
  final Map<String, Map<String, double>> previous;

  /// Refunds that wait for a person, oldest first (at most five), and how many there are in all (null = not sent).
  final List<PendingRefund> pending;
  final int? pendingCount;

  /// "+12%" of [metric] against the month before; null without one.
  String? delta(String currency, String metric) {
    final was = previous[currency]?[metric] ?? 0, now = totals[currency]?[metric] ?? 0;
    if (was <= 0) return null;
    final p = ((now - was) / was * 100).round();
    return p == 0 ? null : '${p > 0 ? '+' : '-'}${appPercent(p.abs())}';
  }

  bool get balanced => unbalanced == 0;

  static Map<String, double> _vals(Map<String, dynamic> m) => {for (final k in ledgerMetrics) k: asDouble(m[k])};

  factory LedgerReport.fromJson(Map<String, dynamic> j) {
    final integrity = asMap(j['integrity']);
    return LedgerReport(
        asStr(j['group_by'], 'teacher'),
        [
          for (final r in asMapList(j['rows']))
            LedgerRow(asStr(r['key']), asStr(r['label']).isNotEmpty ? asStr(r['label']) : (asStr(r['key']).isEmpty ? '—' : '#${r['key']}'),
                asStr(r['currency']), _vals(r))
        ],
        {for (final e in asMap(j['totals']).entries) e.key: _vals(asMap(e.value))},
        asInt(integrity['groups']),
        asInt(integrity['unbalanced_groups']),
        previous: {for (final e in asMap(j['previous_totals']).entries) e.key: _vals(asMap(e.value))},
        pending: [for (final r in asMapList(j['pending_refunds'])) PendingRefund.fromJson(r)],
        pendingCount: j['pending_refunds_count'] == null ? null : asInt(j['pending_refunds_count']));
  }
}

/// One refund the gateway did not finish (GET /admin/finance/ledger-report `pending_refunds`).
class PendingRefund {
  const PendingRefund(this.id, this.paymentId, this.amount, this.currency, this.student, this.status);
  final int id, paymentId;
  final double amount;
  final String currency, student, status;

  factory PendingRefund.fromJson(Map<String, dynamic> j) =>
      PendingRefund(asInt(j['id']), asInt(j['payment_id']), asDouble(j['amount']), asStr(j['currency']), asStr(j['student_name']), asStr(j['status']));
}

class LedgerQuery {
  const LedgerQuery({this.groupBy = 'teacher', this.from, this.to, this.currency = ''});
  final String groupBy;
  final DateTime? from, to;
  final String currency;

  static String _d(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// null when valid; the range must not be reversed and a currency is a 3-letter code.
  String? validate() {
    if (from != null && to != null && to!.isBefore(from!)) return 'bad_range';
    if (currency.isNotEmpty && !RegExp(r'^[A-Za-z]{3}$').hasMatch(currency)) return 'bad_currency';
    return null;
  }

  Map<String, dynamic> params({String format = 'json'}) => {
        'group_by': groupBy,
        if (from != null) 'date_from': _d(from!),
        if (to != null) 'date_to': _d(to!),
        if (currency.isNotEmpty) 'currency': currency.toUpperCase(),
        'format': format,
      };
}

// ── API ───────────────────────────────────────────────────────────────────────────────────────────────────────

class MoneyP8Api {
  MoneyP8Api([ApiClient? api]) : _api = api ?? ApiClient();
  final ApiClient _api;
  static const fees = '/api/v1/admin/fees';

  Future<EngineResult> feesOverview() => engineCall(() => _api.get(fees));
  Future<EngineResult> savePolicy(Map<String, dynamic> body) => engineCall(() => _api.put('$fees/policy', body: body));
  Future<EngineResult> resetPolicy() => engineCall(() => _api.put('$fees/policy', body: {'reset': true}));
  Future<EngineResult> orgs({String search = '', int page = 1}) =>
      engineCall(() => _api.get('/api/v1/admin/orgs', queryParams: {'status': 'approved', 'size': 30, 'page': page, if (search.isNotEmpty) 'search': search}));
  Future<EngineResult> orgFees(int orgId) => engineCall(() => _api.get('$fees/orgs/$orgId'));
  Future<EngineResult> saveOrgFees(int orgId, Map<String, dynamic> body) => engineCall(() => _api.put('$fees/orgs/$orgId', body: body));
  Future<EngineResult> resetOrgFees(int orgId) => engineCall(() => _api.put('$fees/orgs/$orgId', body: {'reset': true}));
  Future<EngineResult> refund(int paymentId, RefundDraft d) => engineCall(() => _api.post('/api/v1/payments/$paymentId/refund', body: d.body()));
  Future<EngineResult> resolveRefund(int refundId, String action, {String? reason}) =>
      engineCall(() => _api.post('/api/v1/payments/refunds/$refundId/resolve', body: {'action': action, if (reason != null && reason.isNotEmpty) 'reason': reason}));
  Future<EngineResult> ledger(LedgerQuery q) =>
      engineCall(() => _api.get('/api/v1/admin/finance/ledger-report', queryParams: q.params()));
  Future<Uint8List> ledgerCsv(LedgerQuery q) =>
      _api.getBytes('/api/v1/admin/finance/ledger-report', queryParams: q.params(format: 'csv'));
}

// ── page ──────────────────────────────────────────────────────────────────────────────────────────────────────

class AdminMoneyPage extends StatefulWidget {
  const AdminMoneyPage({super.key, this.initialTab = 0, this.superAdmin});
  final int initialTab;

  /// null = decided from the session (a super admin who is not "viewing as" an admin)
  final bool? superAdmin;

  @override
  State<AdminMoneyPage> createState() => _AdminMoneyPageState();
}

class _AdminMoneyPageState extends State<AdminMoneyPage> {
  late int _tab = widget.initialTab;
  final _policyKey = GlobalKey<FeePolicyTabState>();
  final _orgsKey = GlobalKey<_OrgFeesTabState>();
  final _ledgerKey = GlobalKey<_LedgerTabState>();
  LedgerReport? _report;

  /// The design's money screen is the ledger alone; the fee tabs show only when the Fees page opens them.
  bool get _ledgerOnly => widget.initialTab == 2;

  /// The four hero figures, from the first currency of the report: collected, teachers' net, the platform's
  /// share, teacher balances not yet paid; the change is against the month before.
  List<AppHeroStat> _stats() {
    final r = _report;
    if (r == null || r.totals.isEmpty) return const [];
    final e = r.totals.entries.first;
    final v = e.value;
    String fig(String m) => finMoney((v[m] ?? 0).round(), e.key);
    return [
      AppHeroStat(value: fig('collected'), label: 'a2f_collected'.tr, delta: r.delta(e.key, 'collected')),
      AppHeroStat(value: fig('teacher_net'), label: 'a2f_net_teachers'.tr),
      AppHeroStat(value: fig('teacher_balance'), label: 'a2f_unpaid_balances'.tr),
      AppHeroStat(value: fig('platform'), label: 'a2f_platform_share'.tr, delta: r.delta(e.key, 'platform')),
    ];
  }

  Future<void> _refresh() async {
    await switch (_tab) {
      0 => _policyKey.currentState?.reload(),
      1 => _orgsKey.currentState?._load(),
      _ => _ledgerKey.currentState?._run(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final sup = widget.superAdmin ?? isSuperNow(context);
    final tabs = [t('سياسة الرسوم', 'Fee policy'), t('المؤسسات', 'Organizations'), t('دفتر الأستاذ', 'Ledger')];
    final gutter = AppSpace.gutter(MediaQuery.sizeOf(context).width);
    return BasePage(
      // the kill switch (a super admin can switch the fee screens off)
      key: const ValueKey('admin.fee_policy'),
      child: SupPage(
        title: _ledgerOnly ? 'a2_money_kicker'.tr : t('الرسوم والتقارير المالية', 'Fees & financial reports'),
        kicker: 'a2_money_kicker'.tr,
        headline: _ledgerOnly ? 'a2f_head'.tr : 'a2_money_head'.tr,
        line: _ledgerOnly ? 'a2f_line'.tr : 'a2_money_line'.tr,
        onRefresh: _refresh,
        stats: _ledgerOnly ? _stats() : const [],
        actions: [
          if (_ledgerOnly)
            SupHeroButton(label: 'a2a_led_csv'.tr, icon: Icons.file_download_outlined, onTap: () => _ledgerKey.currentState?._csv())
          else
            SupHeroButton(
              label: t('معالجة استرداد معلّق', 'Resolve a pending refund'),
              icon: Icons.sync_alt_rounded,
              onTap: () => showRefundResolveSheet(context),
            ),
        ],
        tabs: _ledgerOnly ? null : [for (final x in tabs) supTab(x)],
        tab: _tab,
        onTab: (i) => setState(() => _tab = i),
        body: Column(children: [
          if (!sup)
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(gutter, AppSpace.sm, gutter, 0),
              child: AppBanner(icon: Icons.lock_outline_rounded, text: t('عرض فقط — تعديل الرسوم للمشرف العام', 'Read-only — only the super admin can change fees')),
            ),
          Expanded(
            child: _ledgerOnly
                ? _LedgerTab(key: _ledgerKey, thisMonth: true, onReport: (r) {
                    if (mounted) setState(() => _report = r);
                  })
                : SupTabStack(index: _tab, children: [
              FeePolicyTab(key: _policyKey, superAdmin: sup),
              if (sup) _OrgFeesTab(key: _orgsKey, superAdmin: sup) else AppEmpty(icon: Icons.lock_outline_rounded, title: t('رسوم المؤسسات للمشرف العام فقط', 'Organization fees are for the super admin only')),
              _LedgerTab(key: _ledgerKey),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// The fee-policy editor with its own load / save / reset (reused by [AdminMoneyPage] and the Fees page).
/// [onDirty] reports whether the form holds unsaved changes; [footer] is drawn under the form.
class FeePolicyTab extends StatefulWidget {
  const FeePolicyTab({super.key, required this.superAdmin, this.onDirty, this.footer = const [], this.aside});
  final bool superAdmin;
  final ValueChanged<bool>? onDirty;
  final List<Widget> footer;

  /// A card beside the form on a wide body (under it on a phone), rebuilt with the form's unsaved draft (null before
  /// any edit): the Fees page's worked example.
  final Widget Function(FeePolicyDraft? draft)? aside;
  @override
  State<FeePolicyTab> createState() => FeePolicyTabState();
}

class FeePolicyTabState extends State<FeePolicyTab> {
  final _api = MoneyP8Api();
  FeePolicy? _policy;
  FeePolicyDraft? _draft;
  bool _loading = true, _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> reload() => _load();

  Future<void> _load() async {
    final r = await _api.feesOverview();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = r.ok ? null : feeCodeText(r.code, r.message);
      if (r.ok) {
        _policy = FeePolicy.fromJson(asMap(r.map['policy']));
        _draft = null;
      }
    });
  }

  Future<void> _save(FeePolicyDraft d) async {
    // the policy applies to every LATER payment: the confirm states exactly what changes (SupPricing 027)
    final old = _policy;
    final lines = <String>[
      if (old == null || old.feeBearer != d.bearer || (d.bearer == 'split' && numText(old.studentShare * 100) != numText(parseNum(d.share))))
        d.bearer == 'split'
            ? 'a2i_pol_split_line'.tr.replaceAll('{s}', appNumber(parseNum(d.share) ?? 0)).replaceAll('{t}', appNumber(100 - (parseNum(d.share) ?? 0)))
            : '${t('متحمل الرسوم', 'Fee bearer')}: ${feeBearerText(d.bearer)}${old == null ? '' : t(' بدلًا من ', ' instead of ') + feeBearerText(old.feeBearer)}',
      if (old == null || old.vatOn != d.vatOn)
        '${t('أساس الضريبة', 'VAT base')}: ${vatBaseText(d.vatOn)}${old == null ? '' : t(' بدلًا من ', ' instead of ') + vatBaseText(old.vatOn)}',
    ];
    final ok = await showSupConfirm(
      context,
      title: 'a2i_pol_confirm_title'.tr,
      message: 'a2i_pol_confirm_msg'.tr,
      icon: Icons.percent_rounded,
      confirmLabel: 'a2i_pol_confirm_ok'.tr,
      consequences: [
        if (lines.isEmpty) SupConsequence(t('لا تغيير في القيم.', 'No value changes.')),
        for (final l in lines) SupConsequence(l),
        SupConsequence('a2i_pol_prices_change'.tr, warn: true),
      ],
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final r = await _api.savePolicy(d.body());
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.ok) {
      appToast(t('تم حفظ سياسة الرسوم', 'Fee policy saved'));
      widget.onDirty?.call(false);
      _load();
    } else {
      appToast(feeCodeText(r.code, r.message), error: true);
    }
  }

  Future<void> _reset() async {
    if (!await appConfirm(context, message: t('العودة إلى السياسة الافتراضية؟ تنطبق على كل عملية دفع قادمة.', 'Go back to the default policy? It applies to every later payment.'), danger: true)) return;
    setState(() => _busy = true);
    final r = await _api.resetPolicy();
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.ok) {
      widget.onDirty?.call(false);
      _load();
    } else {
      appToast(feeCodeText(r.code, r.message), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = SupPage.bodyPadding(context);
    if (_loading) return ListView(padding: pad, children: const [AppListSkeleton(items: 3, withAvatar: false)]);
    if (_policy == null) {
      return ListView(padding: pad, children: [
        AppEmpty(icon: Icons.error_outline_rounded, title: _error ?? t('تعذر التحميل', 'Could not load'), actionLabel: t('إعادة المحاولة', 'Retry'), onAction: _load),
      ]);
    }
    final form = FeePolicyForm(
        key: ValueKey('${_policy!.feeBearer}${_policy!.studentShare}${_policy!.vatOn}'),
        policy: _policy!,
        readOnly: !widget.superAdmin,
        busy: _busy,
        onSave: _save,
        onReset: _policy!.isDefault ? null : _reset,
        onDirty: widget.onDirty,
        onDraft: widget.aside == null ? null : (d) => setState(() => _draft = d));
    final aside = widget.aside?.call(_draft);
    return ListView(padding: pad, children: [
      if (aside == null) form else FinSide(main: form, side: aside),
      ...widget.footer,
    ]);
  }
}

/// The platform fee policy editor (presentational — the page owns the calls): who bears the fee as four choice cards
/// (the split one with the student's share on a slider), where VAT applies as three, then Save (SupPricing 026).
class FeePolicyForm extends StatefulWidget {
  const FeePolicyForm({super.key, required this.policy, required this.onSave, this.onReset, this.readOnly = false, this.busy = false, this.onDirty, this.onDraft});
  final FeePolicy policy;
  final bool readOnly, busy;
  final void Function(FeePolicyDraft draft) onSave;
  final VoidCallback? onReset;

  /// Whether the form differs from [policy] (told on every edit).
  final ValueChanged<bool>? onDirty;

  /// The draft after every edit (a live preview follows it).
  final ValueChanged<FeePolicyDraft>? onDraft;

  @override
  State<FeePolicyForm> createState() => _FeePolicyFormState();
}

class _FeePolicyFormState extends State<FeePolicyForm> {
  late final FeePolicyDraft _d = FeePolicyDraft.of(widget.policy);
  late final TextEditingController _share = TextEditingController(text: _d.share);
  String? _err;

  @override
  void initState() {
    super.initState();
    _share.addListener(_tellDirty);
  }

  int get _changes {
    final p = widget.policy;
    var n = 0;
    if (_d.bearer != p.feeBearer || (_d.bearer == 'split' && numText(parseNum(_share.text) ?? -1) != numText(p.studentShare * 100))) n++;
    if (_d.vatOn != p.vatOn) n++;
    return n;
  }

  void _tellDirty() {
    widget.onDirty?.call(_changes > 0);
    _d.share = _share.text;
    widget.onDraft?.call(FeePolicyDraft(bearer: _d.bearer, share: _share.text, vatOn: _d.vatOn));
  }

  void _undo() {
    final p = widget.policy;
    setState(() {
      _d
        ..bearer = p.feeBearer
        ..vatOn = p.vatOn;
      _share.text = numText(p.studentShare * 100);
      _err = null;
    });
    _tellDirty();
  }

  @override
  void dispose() {
    _share.dispose();
    super.dispose();
  }

  void _submit() {
    _d.share = _share.text;
    final e = _d.validate();
    setState(() => _err = e);
    if (e == null) widget.onSave(_d);
  }

  static String _bearerTitle(String b) => switch (b) {
        'both' => 'a2i_bear_both'.tr,
        'student' => 'a2i_bear_student'.tr,
        'teacher' => 'a2i_bear_teacher'.tr,
        _ => 'a2i_bear_split'.tr,
      };

  static String _bearerLine(String b) => switch (b) {
        'both' => 'a2i_bear_both_line'.tr,
        'student' => 'a2i_bear_student_line'.tr,
        'teacher' => 'a2i_bear_teacher_line'.tr,
        _ => 'a2i_bear_split_line'.tr,
      };

  static String _vatTitle(String v) => switch (v) {
        'fee' => 'a2i_vat_fee'.tr,
        'price' => 'a2i_vat_price'.tr,
        _ => 'a2i_vat_none'.tr,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = supRoleTone(context);
    final ro = widget.readOnly;
    final share = (parseNum(_share.text) ?? 50).clamp(0, 100).toDouble();
    final changes = _changes;
    final save = AppButton.primary(
      key: const ValueKey('fee.policy.save'),
      label: 'a2i_pol_save'.tr,
      icon: Icons.check_rounded,
      size: AppButtonSize.sm,
      busy: widget.busy,
      onPressed: widget.busy ? null : _submit,
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      SupPanel(
        title: 'a2i_pol_who'.tr,
        trailing: widget.policy.isDefault ? AppBadgePill(t('افتراضي', 'Default'), color: c.textMedium) : null,
        children: [
          SupGrid(columns: 2, min: AppWidth.strip, children: [
            for (final b in feeBearers)
              SupOptionCard(
                title: _bearerTitle(b),
                subtitle: _bearerLine(b),
                selected: _d.bearer == b,
                onTap: ro ? null : () { setState(() => _d.bearer = b); _tellDirty(); },
              ),
          ]),
          if (_d.bearer == 'split')
            Container(
              padding: const EdgeInsets.all(AppSpace.md),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.tile),
                border: Border.all(color: c.kit.line, width: AppBorder.hairline),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  Expanded(child: Text('a2i_pol_share'.tr, style: AppType.bodyStrong(context))),
                  Text(finPct(share), style: AppType.bodyStrong(context).copyWith(color: tone.ink)),
                ]),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: tone.color,
                    thumbColor: tone.color,
                    inactiveTrackColor: c.kit.track,
                    trackHeight: AppSpace.xs,
                    trackShape: const _EdgeTrack(),
                    activeTickMarkColor: tone.color.withValues(alpha: 0),
                    inactiveTickMarkColor: tone.color.withValues(alpha: 0),
                    thumbShape: _RingThumb(c.cardBg),
                  ),
                  child: Slider(
                    value: share,
                    max: 100,
                    divisions: 20,
                    label: '${numText(share)}%',
                    semanticFormatterCallback: (v) => '${'a2i_pol_share'.tr} ${numText(v)}%',
                    onChanged: ro ? null : (v) => setState(() => _share.text = numText(v)),
                  ),
                ),
                Row(children: [
                  Expanded(child: Text('a2i_pol_student_pct'.tr.replaceAll('{n}', appNumber(share)), style: AppType.meta(context))),
                  Flexible(child: Text('a2i_pol_teacher_pct'.tr.replaceAll('{n}', appNumber(100 - share)), style: AppType.meta(context))),
                ]),
              ]),
            ),
        ],
      ),
      AppSpace.gapMd,
      SupPanel(
        title: 'a2i_pol_vat_on'.tr,
        children: [
          SupGrid(columns: 3, min: AppWidth.strip, children: [
            for (final v in vatBases)
              SupOptionCard(
                title: _vatTitle(v),
                selected: _d.vatOn == v,
                onTap: ro ? null : () { setState(() => _d.vatOn = v); _tellDirty(); },
              ),
          ]),
        ],
      ),
      if (_err != null) Padding(padding: const EdgeInsets.only(top: AppSpace.sm), child: AppBanner(icon: Icons.error_outline_rounded, color: c.danger, text: draftErrorText(_err!))),
      if (!ro) ...[
        AppSpace.gapMd,
        if (changes > 0)
          SupBanner(
            tone: SupBannerTone.warn,
            text: 'a2i_pol_unsaved'.tr.replaceAll('{n}', supUnsavedText(changes)),
            action: Row(mainAxisSize: MainAxisSize.min, children: [
              AppButton.ghost(label: 'a2d_undo'.tr, size: AppButtonSize.sm, onPressed: widget.busy ? null : _undo),
              AppSpace.gapXs,
              save,
            ]),
          )
        else
          Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            if (widget.onReset != null)
              AppButton.ghost(label: t('استعادة الافتراضي', 'Reset to default'), icon: Icons.restart_alt_rounded, size: AppButtonSize.sm, onPressed: widget.busy ? null : widget.onReset),
            save,
          ]),
      ],
    ]);
  }
}

// ── organizations ─────────────────────────────────────────────────────────────────────────────────────────────

class _OrgFeesTab extends StatefulWidget {
  const _OrgFeesTab({super.key, required this.superAdmin});
  final bool superAdmin;
  @override
  State<_OrgFeesTab> createState() => _OrgFeesTabState();
}

class _OrgFeesTabState extends State<_OrgFeesTab> {
  final _api = MoneyP8Api();
  final _search = TextEditingController();
  List<Map<String, dynamic>> _orgs = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await _api.orgs(search: _search.text.trim());
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = r.ok ? null : feeCodeText(r.code, r.message);
      _orgs = r.ok ? asMapList(r.map['items']) : [];
    });
  }

  static String _name(Map<String, dynamic> o) {
    for (final k in ['name', 'name_ar', 'name_en']) {
      if (asStr(o[k]).isNotEmpty) return asStr(o[k]);
    }
    return '#${o['id']}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, 0),
        child: Row(children: [
          Expanded(child: AppField(controller: _search, label: t('بحث عن مؤسسة', 'Find an organization'), onChanged: (_) {})),
          const SizedBox(width: AppSpace.xs),
          Padding(padding: const EdgeInsets.only(bottom: AppSpace.sm), child: IconButton.filled(tooltip: t('بحث', 'Search'), onPressed: _load, icon: const Icon(Icons.search_rounded))),
        ]),
      ),
      Expanded(
        child: _loading
            ? const AppListSkeleton()
            : _orgs.isEmpty
                ? AppEmpty(icon: Icons.apartment_rounded, title: _error ?? t('لا توجد مؤسسات', 'No organizations'))
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.md, AppSpace.md),
                    itemCount: _orgs.length,
                    separatorBuilder: (_, _) => const SizedBox(height: AppSpace.xs),
                    itemBuilder: (_, i) {
                      final o = _orgs[i];
                      return AppCard(
                        padding: EdgeInsets.zero,
                        child: ListTile(
                          leading: Icon(Icons.apartment_rounded, color: c.primary),
                          title: Text(_name(o), maxLines: 2, overflow: TextOverflow.ellipsis),
                          subtitle: Text('#${o['id']}'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => showAppSheet(context, (_) => OrgFeeSheet(orgId: asInt(o['id']), orgName: _name(o), superAdmin: widget.superAdmin)),
                        ),
                      );
                    },
                  ),
      ),
    ]);
  }
}

/// Loads and edits one organization's fee overrides.
class OrgFeeSheet extends StatefulWidget {
  const OrgFeeSheet({super.key, required this.orgId, required this.orgName, required this.superAdmin, this.api});
  final int orgId;
  final String orgName;
  final bool superAdmin;
  final MoneyP8Api? api;

  @override
  State<OrgFeeSheet> createState() => _OrgFeeSheetState();
}

class _OrgFeeSheetState extends State<OrgFeeSheet> {
  late final MoneyP8Api _api = widget.api ?? MoneyP8Api();
  OrgFeeSettings? _s;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await _api.orgFees(widget.orgId);
    if (!mounted) return;
    setState(() {
      _error = r.ok ? null : feeCodeText(r.code, r.message);
      _s = r.ok ? OrgFeeSettings.fromJson(r.map) : null;
    });
  }

  Future<void> _save(OrgFeeDraft d) async {
    setState(() => _busy = true);
    final r = await _api.saveOrgFees(widget.orgId, d.body());
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.ok) {
      appToast(t('تم الحفظ', 'Saved'));
      Navigator.pop(context);
    } else {
      appToast(feeCodeText(r.code, r.message), error: true);
    }
  }

  Future<void> _reset() async {
    if (!await appConfirm(context, message: t('حذف كل تخصيصات هذه المؤسسة؟', 'Remove every override of this organization?'), danger: true)) return;
    setState(() => _busy = true);
    final r = await _api.resetOrgFees(widget.orgId);
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.ok) {
      Navigator.pop(context);
    } else {
      appToast(feeCodeText(r.code, r.message), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      AppSheetHeader(widget.orgName),
      Flexible(
        child: _s == null
            ? Padding(
                padding: const EdgeInsets.all(AppSpace.lg),
                child: _error == null ? const SizedBox(height: 120, child: AppListSkeleton(items: 2)) : AppBanner(icon: Icons.error_outline_rounded, color: context.colors.danger, text: _error!))
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.md),
                child: OrgFeeForm(settings: _s!, readOnly: !widget.superAdmin, busy: _busy, onSave: _save, onReset: _s!.customised ? _reset : null),
              ),
      ),
    ]);
  }
}

class OrgFeeForm extends StatefulWidget {
  const OrgFeeForm({super.key, required this.settings, required this.onSave, this.onReset, this.readOnly = false, this.busy = false});
  final OrgFeeSettings settings;
  final bool readOnly, busy;
  final void Function(OrgFeeDraft draft) onSave;
  final VoidCallback? onReset;

  @override
  State<OrgFeeForm> createState() => _OrgFeeFormState();
}

class _OrgFeeFormState extends State<OrgFeeForm> {
  late final OrgFeeDraft _d = OrgFeeDraft.of(widget.settings);
  late final _pp = TextEditingController(text: _d.platformPercent);
  late final _pf = TextEditingController(text: _d.platformFixed);
  late final _sh = TextEditingController(text: _d.share);
  late final _vp = TextEditingController(text: _d.vatPercent);
  late final _tv = TextEditingController(text: _d.teacherVatPercent);
  String? _err;

  @override
  void dispose() {
    for (final c in [_pp, _pf, _sh, _vp, _tv]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    _d
      ..platformPercent = _pp.text
      ..platformFixed = _pf.text
      ..share = _sh.text
      ..vatPercent = _vp.text
      ..teacherVatPercent = _tv.text;
    final e = _d.validate();
    setState(() => _err = e);
    if (e == null) widget.onSave(_d);
  }

  String _eff(String k, {double mul = 1, String suffix = ''}) {
    final v = widget.settings.effective[k];
    return v == null ? '' : '${t('الفعلي', 'Effective')}: ${numText(asDouble(v) * mul)}$suffix';
  }

  Widget _field(TextEditingController c, String label, String effective) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AppNumberField(controller: c, label: label, hint: t('فارغ = يرث', 'Empty = inherit'), min: 0, decimals: 2),
        if (effective.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: AppSpace.sm, top: 0), child: Text(effective, style: AppType.overline(context).copyWith(color: context.colors.textLight))),
      ]);

  Widget _choice(String label, String value, List<String> options, String Function(String) text, void Function(String) set) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.sm),
        child: AppDropdown<String>(
          value: value,
          decoration: InputDecoration(labelText: label),
          items: [
            DropdownMenuItem(value: '', child: Text(t('يرث من المنصة', 'Inherit from the platform'))),
            for (final o in options) DropdownMenuItem(value: o, child: Text(text(o), maxLines: 1, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: widget.readOnly ? null : (v) => setState(() => set(v ?? '')),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _field(_pp, t('نسبة رسوم المنصة %', 'Platform fee %'), _eff('platform_percent', suffix: '%')),
      _field(_pf, t('مبلغ ثابت لكل دورة', 'Fixed amount per course'), _eff('platform_fixed')),
      _choice(t('متحمل الرسوم', 'Fee bearer'), _d.bearer, feeBearers, feeBearerText, (v) => _d.bearer = v),
      if (_d.bearer == 'split') _field(_sh, t('حصة الطالب %', 'Student share %'), _eff('student_share', mul: 100, suffix: '%')),
      _field(_vp, t('ضريبة الطلاب %', 'Student VAT %'), _eff('vat_percent', suffix: '%')),
      _choice(t('أساس الضريبة', 'VAT base'), _d.vatOn, vatBases, vatBaseText, (v) => _d.vatOn = v),
      _field(_tv, t('ضريبة المعلّم %', 'Teacher VAT %'), _eff('teacher_vat_percent', suffix: '%')),
      if (_err != null) Padding(padding: const EdgeInsets.only(bottom: AppSpace.sm), child: AppBanner(icon: Icons.error_outline_rounded, color: c.danger, text: draftErrorText(_err!))),
      if (!widget.readOnly) ...[
        AppPrimaryButton(label: t('حفظ', 'Save'), icon: Icons.check_rounded, busy: widget.busy, onPressed: widget.busy ? null : _submit),
        if (widget.onReset != null)
          TextButton.icon(onPressed: widget.busy ? null : widget.onReset, icon: const Icon(Icons.restart_alt_rounded), label: Text(t('إزالة كل التخصيصات', 'Remove all overrides'))),
      ],
    ]);
  }
}

// ── refunds ───────────────────────────────────────────────────────────────────────────────────────────────────

/// Opens the refund sheet of a payment. Returns true when something changed (the caller reloads its list) — also
/// when the sheet was swiped away after the server recorded a gateway-dashboard refund (409 `refund_external_recorded`).
/// [refundable] is the server's `refundable_amount` when it sends one; otherwise `amount − refunded`.
Future<bool> showRefundSheet(BuildContext context,
    {required int paymentId,
    double? amount,
    double refunded = 0,
    double? refundable,
    String? currency,
    String? payer,
    String? method,
    bool? superAdmin,
    MoneyP8Api? api}) async {
  final sup = superAdmin ?? isSuperNow(context);
  var changed = false;
  final r = await showFinSheet<bool>(
      context,
      (_) => RefundSheet(
          paymentId: paymentId,
          payer: payer,
          method: method,
          remaining: refundable ?? (amount == null ? null : math.max(0, amount - refunded)),
          refunded: refunded,
          currency: currency,
          superAdmin: sup,
          api: api,
          onChanged: () => changed = true));
  return r == true || changed;
}

class RefundSheet extends StatefulWidget {
  const RefundSheet(
      {super.key, required this.paymentId, this.remaining, this.refunded = 0, this.currency, this.payer, this.method, required this.superAdmin, this.api, this.onChanged});
  final int paymentId;

  /// Who paid and how, for the summary card.
  final String? payer, method;
  final double? remaining;

  /// already refunded (succeeded refunds, partial included)
  final double refunded;
  final String? currency;
  final bool superAdmin;
  final MoneyP8Api? api;

  /// called when the server recorded something even though this request refunded nothing
  final VoidCallback? onChanged;

  @override
  State<RefundSheet> createState() => _RefundSheetState();
}

class _RefundSheetState extends State<RefundSheet> {
  late final MoneyP8Api _api = widget.api ?? MoneyP8Api();
  late double? _remaining = widget.remaining;        // lowered when the server records a gateway-dashboard refund
  late double _refunded = widget.refunded;
  late RefundDraft _d = RefundDraft(remaining: _remaining);
  String? _sentSig;                                  // what the current idempotency key was used for
  bool _renewKey = false;
  final _amount = TextEditingController(), _reason = TextEditingController();
  bool _busy = false;
  String? _why; // the ready reason
  String? _err;
  RefundExternalRecorded? _external;
  RefundOutcome? _out;

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    _d
      ..amount = _amount.text
      ..reason = [?_why, if (_reason.text.trim().isNotEmpty) _reason.text.trim()].join(t('، ', ', '));
    final sig = '${_d.amount.trim()}|${_d.manual}|${_d.force}';
    if (_renewKey || (_sentSig != null && _sentSig != sig)) {   // another refund than the one the key was used for
      _d = RefundDraft(amount: _d.amount, reason: _d.reason, manual: _d.manual, force: _d.force, remaining: _remaining);
      _renewKey = false;
    }
    _d.remaining = _remaining;
    final e = _d.validate(superAdmin: widget.superAdmin);
    if (e != null) {
      setState(() => _err = draftErrorText(e));
      return;
    }
    final cur = widget.currency;
    final what = _d.amount.trim().isEmpty ? t('المبلغ المتبقي كله', 'everything that is left') : finMoney(parseNum(_d.amount)!, cur);
    if (!await appConfirm(context, message: t('استرداد $what؟', 'Refund $what?'), danger: true)) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    _sentSig = sig;
    final r = await _api.refund(widget.paymentId, _d);
    if (!mounted) return;
    if (!r.ok && (r.code == 'refund_failed' || r.code == 'refund_gateway_failed')) _renewKey = true;   // a new attempt needs a new key
    // 409 refund_external_recorded: nothing was reserved, so the same key stays valid for a deliberate retry
    final ext = RefundExternalRecorded.from(r);
    if (ext != null) widget.onChanged?.call();
    setState(() {
      _busy = false;
      if (r.ok) {
        _out = RefundOutcome.fromJson(r.map);
        _external = null;
      } else if (ext != null) {
        _external = ext;
        _err = null;
        _refunded += ext.recorded;
        if (ext.remaining != null) {
          _remaining = ext.remaining;
        } else if (_remaining != null) {
          _remaining = math.max(0, _remaining! - ext.recorded);
        }
      } else {
        _err = feeCodeText(r.code, r.message);
      }
    });
  }

  Future<void> _reconcile() async {
    setState(() => _busy = true);
    final r = await _api.resolveRefund(_out!.id, 'reconcile');
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r.ok) {
        _out = RefundOutcome.fromJson(r.map);
      } else {
        _err = feeCodeText(r.code, r.message);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final o = _out;
    final cur = widget.currency;
    final typed = parseNum(_amount.text);
    final sum = typed ?? _remaining;
    final noneLeft = _remaining != null && _remaining! <= 0.0001;
    final err = _err == null
        ? null
        : Padding(padding: const EdgeInsets.only(top: AppSpace.sm), child: AppBanner(icon: Icons.error_outline_rounded, color: c.danger, text: _err!));
    final title = t('استرداد مبلغ', 'Refund an amount');
    final line = t('النتيجة: تم الاسترداد، أو قيد التأكيد، أو فشل مع السبب', 'The result: refunded, waiting for confirmation, or failed with the reason');
    Widget column(List<Widget> children) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: children);
    if (o != null) {
      return FinSheet(
        title: title,
        subtitle: line,
        body: column([
          AppBanner(
              icon: o.pending ? Icons.hourglass_top_rounded : (o.status == 'failed' ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded),
              color: o.pending ? c.warning : (o.status == 'failed' ? c.danger : c.success),
              text: '${refundStatusText(o.status)}: ${finMoney(o.amount, o.currency)}'
                  '${o.pending && o.outcomeUnknown ? '\n${t('لم تؤكد البوابة النتيجة بعد، وستُسوّى تلقائيًا. يمكنك التسوية الآن.', 'The gateway has not confirmed yet; it is reconciled automatically. You can reconcile now.')}' : ''}'),
          ?err,
        ]),
        actions: [
          if (o.pending)
            AppButton.primary(label: t('تسوية مع البوابة', 'Reconcile with the gateway'), icon: Icons.sync_rounded, busy: _busy, onPressed: _busy ? null : _reconcile),
          AppButton.secondary(label: t('تم', 'Done'), onPressed: () => Navigator.pop(context, true)),
        ],
      );
    }
    final full = typed == null || (_remaining != null && typed >= _remaining! - .0001);
    final reasons = [
      t('طلب الطالب خلال المهلة', 'The student asked within the allowed time'),
      t('دفعة مكررة', 'Paid twice'),
      t('الدورة أُلغيت أو تأجلت', 'The course was cancelled or postponed'),
      t('اشترك في الدورة بالخطأ', 'Enrolled in the wrong course'),
    ];
    return FinSheet(
      title: title,
      subtitle: line,
      body: column([
        if (_external != null)
          Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.sm),
              child: AppBanner(icon: Icons.info_outline_rounded, color: c.warning, text: _external!.text(cur))),
        // the payment and what is left to refund
        FinTint(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(
                [
                  '${t('عملية', 'Payment')} #${widget.paymentId}',
                  if ((widget.payer ?? '').isNotEmpty) widget.payer!,
                  if ((widget.method ?? '').isNotEmpty) widget.method!,
                  if (_refunded > 0.0001) '${t('مسترد سابقًا', 'Already refunded')}: ${finMoney(_refunded, cur)}',
                ].join(t('، ', ', ')),
                style: AppType.meta(context)),
            if (_remaining != null) ...[
              const SizedBox(height: AppSpace.xxs),
              Text('${t('المتبقي القابل للاسترداد الآن', 'Left to refund')}: ${finMoney(_remaining!, cur)}',
                  style: AppType.section(context).copyWith(color: c.textDark)),
            ],
          ]),
        ),
        AppSpace.gapMd,
        FinPair(
          AppNumberField(
              controller: _amount,
              label: t('المبلغ', 'Amount'),
              hint: _remaining == null ? t('كل المتبقي', 'Everything left') : finMoney(_remaining!, cur),
              min: 0,
              decimals: 2,
              helper: _remaining == null ? t('اتركه فارغًا لاسترداد كل المتبقي', 'Leave it empty to refund everything left') : t('لا يتعدى المتبقي', 'Not more than what is left'),
              onChanged: (_) => setState(() {})),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            AppFieldLabel(t('السبب', 'Reason')),
            AppDropdown<String>(
              value: _why,
              hint: Text(t('اختر السبب', 'Choose the reason'), maxLines: 1, overflow: TextOverflow.ellipsis),
              items: [for (final r in reasons) DropdownMenuItem(value: r, child: Text(r, maxLines: 1, overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() => _why = v),
            ),
          ]),
        ),
        AppSpace.gapMd,
        AppField(controller: _reason, label: t('ملاحظة داخلية', 'Internal note'), maxLines: 3),
        if (widget.superAdmin)
          Container(
            margin: const EdgeInsets.only(top: AppSpace.md),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: c.kit.line, width: AppBorder.hairline),
            ),
            child: Column(children: [
              FinSwitchRow(
                  title: t('استرداد يدوي', 'Manual refund'),
                  subtitle: t('إذا لم تدعم البوابة الاسترداد التلقائي، سجّل أنك أعدت المبلغ بنفسك', "When the gateway can't refund by itself, record that you returned the money yourself"),
                  value: _d.manual,
                  onChanged: (v) => setState(() {
                        _d.manual = v;
                        if (!v) _d.force = false;
                      })),
              FinSwitchRow(
                  last: true,
                  title: t('إجبار الاسترداد', 'Force the refund'),
                  subtitle: t('تسجيل يدوي لبوابة تسترد آليًا، ويتطلب ذكر السبب', 'A manual record for a gateway that refunds by itself; needs a reason'),
                  value: _d.force,
                  onChanged: (v) => setState(() {
                        _d.force = v;
                        if (v) _d.manual = true; // forcing is always a manual refund
                      })),
            ]),
          ),
        AppSpace.gapMd,
        // what the server does with it (refund_service.py)
        SupConseqBox(items: [
          _d.manual
              ? SupConseq(t('لا يخرج مبلغ من البوابة: تعيده أنت إلى الطالب', 'Nothing leaves the gateway: you return the money to the student'))
              : SupConseq(t('يعود المبلغ إلى وسيلة الدفع نفسها خلال أيام عمل', 'The money goes back to the same payment method within working days'), tone: AppTone.success),
          if (full)
            SupConseq(t('يتوقف وصول الطالب إلى الدورة فورًا', "The student's access to the course stops right away"))
          else
            SupConseq(t('يبقى الطالب في الدورة، لأن الاسترداد جزئي', 'The student stays in the course: the refund is partial'), tone: AppTone.success),
          SupConseq(t('يُخصم نصيب المعلّم من رصيده', "The teacher's share is taken from their balance")),
        ]),
        ?err,
      ]),
      actions: [
        AppButton.danger(
            key: const ValueKey('refund.submit'),
            label: sum == null ? t('استرداد', 'Refund') : '${t('استرداد', 'Refund')} ${finMoney(sum, cur)}',
            icon: DirIcons.undo,
            busy: _busy,
            onPressed: _busy || noneLeft ? null : _submit),
        AppButton.secondary(
            label: _external != null ? t('إغلاق', 'Close') : 'cancel'.tr,
            onPressed: () => Navigator.pop(context, _external != null ? true : null)),
      ],
    );
  }
}

/// Resolves a pending refund by its id (reconcile with the gateway, or record how it ended).
Future<void> showRefundResolveSheet(BuildContext context, {MoneyP8Api? api}) =>
    showFinSheet<void>(context, (_) => RefundResolveSheet(api: api));

class RefundResolveSheet extends StatefulWidget {
  const RefundResolveSheet({super.key, this.api, this.initialRefundId});
  final MoneyP8Api? api;
  final int? initialRefundId;

  @override
  State<RefundResolveSheet> createState() => _RefundResolveSheetState();
}

class _RefundResolveSheetState extends State<RefundResolveSheet> {
  late final MoneyP8Api _api = widget.api ?? MoneyP8Api();
  late final _id = TextEditingController(text: widget.initialRefundId?.toString() ?? '');
  final _reason = TextEditingController();
  String _action = 'reconcile';
  bool _busy = false;
  String? _err;
  RefundOutcome? _out;

  @override
  void dispose() {
    _id.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final id = int.tryParse(_id.text.trim());
    if (id == null || id <= 0) return setState(() => _err = t('أدخل رقم الاسترداد', 'Enter the refund number'));
    if (_action != 'reconcile' && _reason.text.trim().isEmpty) return setState(() => _err = draftErrorText('reason_required'));
    setState(() {
      _busy = true;
      _err = null;
    });
    final r = await _api.resolveRefund(id, _action, reason: _reason.text.trim());
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r.ok) {
        _out = RefundOutcome.fromJson(r.map);
      } else {
        _err = feeCodeText(r.code, r.message);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final actions = {
      'reconcile': t('تسوية مع البوابة', 'Reconcile with the gateway'),
      'succeeded': t('تسجيل أنه تم', 'Mark as succeeded'),
      'failed': t('تسجيل أنه فشل', 'Mark as failed'),
    };
    return FinSheet(
      title: t('معالجة استرداد معلّق', 'Resolve a pending refund'),
      subtitle: t('لاسترداد لم تؤكد البوابة نتيجته بعد', 'For a refund the gateway has not confirmed yet'),
      body: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppField(controller: _id, label: t('رقم الاسترداد', 'Refund number'), keyboard: TextInputType.number),
        AppSpace.gapMd,
        AppFieldLabel(t('الإجراء', 'Action')),
        AppDropdown<String>(
          value: _action,
          items: [for (final e in actions.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
          onChanged: (v) => setState(() => _action = v ?? 'reconcile'),
        ),
        AppSpace.gapMd,
        AppField(controller: _reason, label: t('السبب', 'Reason') + (_action == 'reconcile' ? '' : ' *'), maxLines: 2),
        if (_out != null) ...[
          AppSpace.gapSm,
          AppBanner(icon: Icons.check_circle_outline_rounded, color: c.success, text: '#${_out!.id}: ${refundStatusText(_out!.status)}، ${finMoney(_out!.amount, _out!.currency)}'),
        ],
        if (_err != null) ...[AppSpace.gapSm, AppBanner(icon: Icons.error_outline_rounded, color: c.danger, text: _err!)],
      ]),
      actions: [
        AppButton.primary(label: t('تنفيذ', 'Apply'), icon: Icons.done_all_rounded, busy: _busy, onPressed: _busy ? null : _submit),
        AppButton.secondary(label: 'close'.tr, onPressed: () => Navigator.maybePop(context)),
      ],
    );
  }
}

// ── ledger ────────────────────────────────────────────────────────────────────────────────────────────────────

class _LedgerTab extends StatefulWidget {
  const _LedgerTab({super.key, this.onReport, this.thisMonth = false});

  /// Opens on the running month (the money page) instead of every date.
  final bool thisMonth;

  /// Told each time a report loads (the page draws its hero figures from it).
  final ValueChanged<LedgerReport>? onReport;
  @override
  State<_LedgerTab> createState() => _LedgerTabState();
}

class _LedgerTabState extends State<_LedgerTab> {
  final _api = MoneyP8Api();
  final _cur = TextEditingController();
  LedgerQuery _q = const LedgerQuery();
  LedgerReport? _report;
  bool _loading = false, _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.thisMonth) {
      final now = AppTime.toZone(AppTime.now());
      _q = LedgerQuery(from: DateTime(now.year, now.month), to: DateTime(now.year, now.month, now.day));
    }
    _run();
  }

  @override
  void dispose() {
    _cur.dispose();
    super.dispose();
  }

  LedgerQuery _query({String? groupBy, DateTime? from, DateTime? to, bool clearFrom = false, bool clearTo = false}) => LedgerQuery(
      groupBy: groupBy ?? _q.groupBy,
      from: clearFrom ? null : (from ?? _q.from),
      to: clearTo ? null : (to ?? _q.to),
      currency: _cur.text.trim());

  Future<void> _run() async {
    _q = _query();
    final bad = _q.validate();
    if (bad != null) {
      setState(() => _error = bad == 'bad_range' ? t('تاريخ النهاية قبل البداية', 'The end date is before the start') : t('العملة من ثلاثة أحرف مثل SAR', 'A currency is three letters, e.g. SAR'));
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final r = await _api.ledger(_q);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (r.ok) {
        _report = LedgerReport.fromJson(r.map);
        widget.onReport?.call(_report!);
      } else {
        _error = r.unavailable ? t('التقرير غير متاح على هذا الخادم بعد', 'The report is not available on this server yet') : feeCodeText(r.code, r.message);
      }
    });
  }

  Future<void> _csv() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final bytes = await _api.ledgerCsv(_q);
      await p8SaveBytes(bytes, 'ledger-${_q.groupBy}.csv', mime: 'text/csv');
    } on ApiException catch (e) {
      appToast(e.message, error: true);
    } catch (e) {
      appToast('$e', error: true);
    }
    if (mounted) setState(() => _saving = false);
  }

  String get _rangeText {
    final f = _q.from, to = _q.to;
    if (f == null && to == null) return 'a2a_led_all_dates'.tr;
    String d(DateTime x) => finDay('${LedgerQuery._d(x)}T12:00:00');
    return '${f == null ? '…' : d(f)} – ${to == null ? '…' : d(to)}';
  }

  /// "From" then "To", one picker after the other (the reference's date chip).
  Future<void> _pickRange() async {
    final now = DateTime.now();
    final from = await showDatePicker(
        context: context, initialDate: _q.from ?? now, firstDate: DateTime(2020), lastDate: DateTime(now.year + 1), helpText: t('من', 'From'));
    if (from == null || !mounted) return;
    final to = await showDatePicker(
        context: context, initialDate: _q.to ?? now, firstDate: from, lastDate: DateTime(now.year + 1), helpText: t('إلى', 'To'));
    if (!mounted) return;
    setState(() => _q = _query(from: from, to: to, clearTo: to == null));
    _run();
  }

  /// The currency filter: a chip, and a small dialog with the three-letter code (empty = every currency).
  Future<void> _pickCurrency() async {
    final ctl = TextEditingController(text: _cur.text);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('العملة', 'Currency')),
        content: AppField(controller: ctl, label: t('العملة (اختياري)', 'Currency (optional)'), ltr: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('إلغاء', 'Cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('تطبيق', 'Apply'))),
        ],
      ),
    );
    final v = ctl.text;
    ctl.dispose();
    if (ok != true || !mounted) return;
    setState(() => _cur.text = v.trim());
    _run();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = _report;
    final groups = ['teacher', 'month', 'org'];
    final controls = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
      AppTabs(
        hug: true,
        items: [for (final g in groups) AppTabItem('a2a_led_by_$g'.tr)],
        index: math.max(0, groups.indexOf(_q.groupBy)),
        onChanged: (i) {
          setState(() => _q = _query(groupBy: groups[i]));
          _run();
        },
      ),
      ActionChip(
        avatar: const Icon(Icons.event_rounded, size: AppIconSize.sm),
        label: Text(_rangeText),
        onPressed: _pickRange,
      ),
      if (_q.from != null || _q.to != null)
        TextButton(
            onPressed: () {
              setState(() => _q = _query(clearFrom: true, clearTo: true));
              _run();
            },
            child: Text(t('مسح التواريخ', 'Clear dates'))),
      ActionChip(
        avatar: const Icon(Icons.payments_outlined, size: AppIconSize.sm),
        label: Text(_cur.text.trim().isEmpty ? 'a2f_all_currencies'.tr : finCurrency(_cur.text)),
        onPressed: _pickCurrency,
      ),
    ]);
    final ledger = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('a2f_teacher_ledger'.tr, style: AppType.section(context))),
          TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminPayoutsPage())),
            child: Text('a2f_all_teachers'.tr),
          ),
        ]),
        AppSpace.gapSm,
        controls,
        if (_error != null) Padding(padding: const EdgeInsets.only(top: AppSpace.sm), child: AppBanner(icon: Icons.error_outline_rounded, color: c.danger, text: _error!)),
        AppSpace.gapSm,
        if (_loading) const SizedBox(height: AppSpace.xxxl * 3, child: AppListSkeleton(items: 3, withAvatar: false)),
        if (!_loading && r != null) LedgerReportView(report: r),
      ]),
    );
    return ListView(padding: SupPage.bodyPadding(context), children: [
      if (!_loading && r != null)
        for (final e in r.totals.entries) ...[LedgerGaugeCard(currency: e.key, totals: e.value), AppSpace.gapMd],
      _LedgerPair(ledger: ledger, side: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (r?.pendingCount != null && r!.pendingCount! > 0) ...[
          PendingRefundsCard(refunds: r.pending, count: r.pendingCount!, onResolved: _run),
          AppSpace.gapMd,
        ],
        LedgerLinksCard(note: (r?.pendingCount ?? 0) == 0),
      ])),
    ]);
  }
}

/// The ledger card and the links card side by side on a wide screen (1.6 : 1), stacked on a phone.
class _LedgerPair extends StatelessWidget {
  const _LedgerPair({required this.ledger, required this.side});
  final Widget ledger, side;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width < AppWidth.strip * 2) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [ledger, AppSpace.gapMd, side]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(flex: 16, child: ledger),
      AppSpace.gapMd,
      Expanded(flex: 7, child: side),
    ]);
  }
}

/// "Where the income went" (the reference's money card): the collected total of one currency, a stacked bar of
/// where it went (teachers' net, the platform, tax, gateways, refunds) and one small figure per part.
class LedgerGaugeCard extends StatelessWidget {
  const LedgerGaugeCard({super.key, required this.currency, required this.totals});
  final String currency;
  final Map<String, double> totals;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final parts = <(String, double, Color)>[
      ('teacher_net', totals['teacher_net'] ?? 0, k.ok.color),
      ('platform', totals['platform'] ?? 0, k.warmTone.color),
      ('tax', totals['tax'] ?? 0, k.accent(AppAccent.sky).color),
      ('gateway', totals['gateway'] ?? 0, k.accent(AppAccent.grape).color),
      ('refunded', totals['refunded'] ?? 0, k.live.color),
    ];
    final whole = parts.fold<double>(0, (s, p) => s + p.$2.abs());
    String fig(double v) => supMoney(v.round());
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('a2a_led_where'.tr, style: AppType.section(context))),
          AppStatusBadge(label: finMoney((totals['collected'] ?? 0).round(), currency), tone: AppTone.warning),
        ]),
        AppSpace.gapMd,
        Semantics(
          label: [for (final p in parts) '${ledgerMetricText(p.$1)} ${fig(p.$2)}'].join(', '),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: SizedBox(
              height: AppSpace.md + AppSpace.xxs / 2,
              child: whole <= 0
                  ? ColoredBox(color: c.divider)
                  : Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      for (final p in parts)
                        if (p.$2.abs() > 0) Expanded(flex: math.max(1, (p.$2.abs() / whole * 1000).round()), child: ColoredBox(color: p.$3)),
                    ]),
            ),
          ),
        ),
        AppSpace.gapMd,
        SupFigureGrid(per: 6, min: AppWidth.strip * 2, children: [
          for (final p in [...parts, ('teacher_balance', totals['teacher_balance'] ?? 0, c.textLight)])
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.tile),
                border: Border.all(color: c.divider, width: AppBorder.hairline),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  Container(width: AppSpace.xs, height: AppSpace.xs, decoration: BoxDecoration(color: p.$3, shape: BoxShape.circle)),
                  const SizedBox(width: AppSpace.xxs + AppSpace.xxs / 2),
                  Flexible(child: Text(ledgerMetricText(p.$1), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
                ]),
                const SizedBox(height: AppSpace.xxs),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(fig(p.$2), textDirection: TextDirection.ltr, style: AppType.figure(context).copyWith(color: c.textDark)),
                ),
              ]),
            ),
        ]),
      ]),
    );
  }
}

/// The refunds that wait for a person: who and which payment, the amount, a tap opens the resolve sheet on it.
class PendingRefundsCard extends StatelessWidget {
  const PendingRefundsCard({super.key, required this.refunds, required this.count, this.onResolved});
  final List<PendingRefund> refunds;
  final int count;
  final VoidCallback? onResolved;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(t('استردادات تنتظر المعالجة', 'Refunds waiting to be handled'), style: AppType.section(context))),
          AppStatusBadge(label: appNumber(count), tone: AppTone.danger, dense: true),
        ]),
        for (final r in refunds)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.sm),
            child: Material(
              color: c.kit.well,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.tile),
                side: BorderSide(color: c.kit.line, width: AppBorder.hairline),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: ValueKey('pending_refund.${r.id}'),
                onTap: () async {
                  await showFinSheet<void>(context, (_) => RefundResolveSheet(initialRefundId: r.id));
                  onResolved?.call();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm - AppSpace.hair),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(r.student.isEmpty ? '—' : r.student,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                        Text('${t('الدفعة', 'Payment')} #${appNumber(r.paymentId).replaceAll(RegExp('[٬,]'), '')}',
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                      ]),
                    ),
                    AppSpace.gapXs,
                    Flexible(child: FinAmount(r.amount, r.currency)),
                  ]),
                ),
              ),
            ),
          ),
        AppSpace.gapSm,
        Text('a2a_led_refund_note'.tr, style: AppType.meta(context)),
      ]),
    );
  }
}

/// Quick links beside the ledger: resolve a pending refund, the fees, teacher payouts, transfers and payments.
class LedgerLinksCard extends StatelessWidget {
  const LedgerLinksCard({super.key, this.note = true});

  /// The line about manual refunds (the pending refunds card above already says it).
  final bool note;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    void push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    Widget tile(IconData icon, String label, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: Material(
            color: c.cardBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.tile),
              side: BorderSide(color: c.divider, width: AppBorder.hairline),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppTouch.min),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                  child: Row(children: [
                    Icon(icon, size: AppIconSize.md, color: c.kit.warmTone.ink),
                    AppSpace.gapSm,
                    Expanded(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: c.textDark))),
                    Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textLight),
                  ]),
                ),
              ),
            ),
          ),
        );
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('a2a_led_links'.tr, style: AppType.section(context)),
        tile(Icons.sync_alt_rounded, t('معالجة استرداد معلّق', 'Resolve a pending refund'), () => showRefundResolveSheet(context)),
        tile(Icons.percent_rounded, 'a2a_led_fees'.tr, () => push(const AdminFeesPage(initialTab: 1))),
        tile(Icons.send_rounded, 'a2a_led_payouts'.tr, () => push(const AdminPayoutsPage())),
        tile(Icons.receipt_long_rounded, 'a2a_led_payments'.tr, () => push(const AdminFinancePage())),
        if (note) ...[AppSpace.gapSm, Text('a2a_led_refund_note'.tr, style: AppType.meta(context))],
      ]),
    );
  }
}

/// The report: an integrity line, then the rows — a table on a wide screen (the group, collected, refunded,
/// teacher's net, paid out, the balance as a tag, the platform's share; clawback / tax / gateway columns when any row
/// has them), one card per row on a phone.
class LedgerReportView extends StatelessWidget {
  const LedgerReportView({super.key, required this.report});
  final LedgerReport report;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (report.rows.isEmpty) return AppEmpty(icon: Icons.table_chart_outlined, title: t('لا حركات في هذه الفترة', 'No entries in this period'));
    String fmt(double v) => supMoney(v.round());
    final extra = [for (final m in const ['clawback', 'tax', 'gateway']) if (report.rows.any((r) => (r.values[m] ?? 0) != 0)) m];
    final cols = ['collected', 'refunded', 'teacher_net', 'paid_out', 'teacher_balance', 'platform', ...extra];
    final integrity = Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: Row(children: [
        Icon(report.balanced ? Icons.verified_outlined : Icons.warning_amber_rounded,
            size: AppIconSize.sm, color: report.balanced ? c.success : c.danger),
        const SizedBox(width: AppSpace.xxs),
        Expanded(
          child: Text(
              report.balanced
                  ? t('الدفتر متوازن (${appNumber(report.groups)} عملية)', 'The ledger balances (${appNumber(report.groups)} transactions)')
                  : t('${appNumber(report.unbalanced)} عملية غير متوازنة — راجع المحاسبة', '${report.unbalanced} unbalanced transactions — review the books'),
              style: AppType.meta(context).copyWith(color: report.balanced ? null : c.danger)),
        ),
      ]),
    );
    Widget balance(double v) => AppStatusBadge(
          label: fmt(v),
          tone: v > 0.004 ? AppTone.warning : (v < -0.004 ? AppTone.danger : AppTone.success),
          dense: true,
        );
    Widget who(LedgerRow r) => Row(children: [
          if (report.groupBy != 'month') ...[
            AdminAvatar(name: finBareName(r.label), size: AppDashSize.glyph - AppSpace.xxs),
            AppSpace.gapXs,
          ],
          Flexible(
            child: Text(r.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
          ),
        ]);
    if (MediaQuery.sizeOf(context).width < Breakpoints.mobile) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        integrity,
        for (final r in report.rows)
          Container(
            margin: const EdgeInsets.only(bottom: AppSpace.xs),
            padding: const EdgeInsets.all(AppSpace.sm),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.tile),
              border: Border.all(color: c.divider, width: AppBorder.hairline),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [Expanded(child: who(r)), AppSpace.gapXs, Text(finCurrency(r.currency), style: AppType.meta(context))]),
              AppSpace.gapXs,
              for (final m in cols) ...[
                const FinDashLine(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
                  child: Row(children: [
                    Expanded(child: Text(ledgerMetricText(m), style: AppType.meta(context))),
                    if (m == 'teacher_balance')
                      balance(r.values[m] ?? 0)
                    else
                      Text(fmt(r.values[m] ?? 0), style: AppType.bodyStrong(context), textDirection: TextDirection.ltr),
                  ]),
                ),
              ],
            ]),
          ),
      ]);
    }
    final head = AppType.meta(context).copyWith(fontWeight: FontWeight.w700);
    Widget cell(String m, LedgerRow r) => Expanded(
          flex: 10,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: m == 'teacher_balance'
                ? balance(r.values[m] ?? 0)
                : Text(fmt(r.values[m] ?? 0),
                    maxLines: 1,
                    style: m == 'collected'
                        ? AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)
                        : AppType.body(context).copyWith(color: c.textMedium)),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      integrity,
      Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xs, horizontal: AppSpace.xxs),
        child: Row(children: [
          Expanded(flex: 25, child: Text(ledgerGroupText(report.groupBy), style: head)),
          for (final m in cols)
            Expanded(
                flex: 10,
                child: Text(
                    switch (m) {
                      'paid_out' when report.groupBy == 'teacher' => t('المدفوع له', 'Paid out'),
                      'teacher_balance' when report.groupBy == 'teacher' => t('رصيده', 'Balance'),
                      _ => ledgerMetricText(m),
                    },
                    maxLines: 2,
                    style: head)),
        ]),
      ),
      for (final r in report.rows)
        DecoratedBox(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: c.divider, width: AppBorder.hairline))),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm, horizontal: AppSpace.xxs),
            child: Row(children: [
              Expanded(flex: 25, child: who(r)),
              for (final m in cols) cell(m, r),
            ]),
          ),
        ),
    ]);
  }
}

/// Used by tests and callers that show when something happened.
String p8When(String? iso) => shortDateTime(asStrOrNull(iso));

/// The share slider's track from edge to edge.
class _EdgeTrack extends RoundedRectSliderTrackShape {
  const _EdgeTrack();

  @override
  Rect getPreferredRect({required RenderBox parentBox, Offset offset = Offset.zero, required SliderThemeData sliderTheme, bool isEnabled = false, bool isDiscrete = false}) {
    final h = sliderTheme.trackHeight ?? AppSpace.xs;
    return Rect.fromLTWH(offset.dx, offset.dy + (parentBox.size.height - h) / 2, parentBox.size.width, h);
  }
}

/// The share slider's thumb: a ring in the role's colour around the card's surface.
class _RingThumb extends SliderComponentShape {
  const _RingThumb(this.inner);
  final Color inner;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size.fromRadius(AppSpace.sm - AppSpace.hair);

  @override
  void paint(PaintingContext context, Offset center,
      {required Animation<double> activationAnimation,
      required Animation<double> enableAnimation,
      required bool isDiscrete,
      required TextPainter labelPainter,
      required RenderBox parentBox,
      required SliderThemeData sliderTheme,
      required TextDirection textDirection,
      required double value,
      required double textScaleFactor,
      required Size sizeWithOverflow}) {
    const r = AppSpace.sm - AppSpace.hair;
    context.canvas
      ..drawCircle(center, r, Paint()..color = sliderTheme.thumbColor ?? inner)
      ..drawCircle(center, r - AppBorder.focus - AppSpace.hair / 2, Paint()..color = inner);
  }
}
