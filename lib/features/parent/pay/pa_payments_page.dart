// lib/features/parent/pay/pa_payments_page.dart — "Payments and invoices" (Pa2Pay `screen=payments|invoice`, WP13,
// docs/redesign/api/parent_payments.md). Kill switch `parent.payments` (403 `feature_disabled` on the server too).
//
//   ParentPaymentsPage  one child, or every child ("All": one request per child, merged by date): GET
//                       /parent/children/{id}/payments?skip=&limit=20&status= — All / Paid / In review / Refunded is
//                       the server's status filter, "Show more" the next page. A row with an invoice opens
//                       PaInvoicePage; one without (pending, failed) the receipt sheet. 403 `child_not_linked` says
//                       the child is no longer linked. The same list carries what was paid for a teacher's package
//                       (GET /parent/children/{id}/package-payments, D-2942: paid or refunded, labelled «باقة معلم»;
//                       read once per load, filtered by the tab here; a failure there never fails the list).
//   PaInvoicePage       GET …/payments/{pid}/invoice → PaInvoiceView (plain values): the lines, VAT only when sent,
//                       the seller's tax number only when set, a Refunded mark; "Download PDF" from …/invoice/pdf
//                       (the share sheet on a phone, a download on the web). 409 `invoice_not_ready` for a pending
//                       or failed payment.
//   PaReceiptSheet      a payment as the list sent it (no tax lines it was not sent).
library;

import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_identity.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show ErrorRetry;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/app_navigator.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import '../pa_kit.dart';
import 'package:flutter_education_app/features/home/student/record/student_record_pages.dart' show payCovers;

/// The kill switch of the parent's payments and invoices.
const kParentPaymentsKey = 'parent.payments';

DateTime? _utc(Object? v) {
  final d = DateTime.tryParse('${v ?? ''}');
  if (d == null) return null;
  return d.isUtc ? d : DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second);
}

/// One row of GET /parent/children/{id}/payments (older /my-payments rows parse too).
class PaPayment {
  const PaPayment({
    required this.id,
    required this.amount,
    required this.status,
    this.method = '',
    this.courseId,
    this.covers,
    this.courseName = '',
    this.at,
    this.currency = '',
    this.transactionId = '',
    this.hasInvoice = false,
    this.invoiceNumber = '',
    this.isPackage = false,
    this.refundedAt,
  });

  final int id;
  final double amount;

  /// The period it paid for, in words; null when not kept.
  final String? covers;
  final String status, method, currency, transactionId, courseName, invoiceNumber;
  final int? courseId;
  final DateTime? at;
  final bool hasInvoice;

  /// A payment for a teacher's package (no invoice here: the receipt sheet opens).
  final bool isPackage;
  final DateTime? refundedAt;

  /// paid · review · refunded · other (failed, cancelled …).
  String get group => switch (status.toLowerCase()) {
        'completed' || 'paid' || 'success' || 'succeeded' => 'paid',
        'pending' || 'review' || 'under_review' || 'processing' => 'review',
        'refunded' || 'refund' => 'refunded',
        _ => 'other',
      };

  static PaPayment? tryParse(Object? v) {
    if (v is! Map || v['id'] is! num) return null;
    final meta = v['meta_data'] is Map ? v['meta_data'] as Map : const {};
    return PaPayment(
      id: (v['id'] as num).toInt(),
      amount: (v['amount'] as num?)?.toDouble() ?? 0,
      status: '${v['status'] ?? ''}',
      method: '${v['method'] ?? v['payment_method'] ?? ''}',
      courseId: (v['course_id'] as num?)?.toInt(),
      courseName: '${v['course_name'] ?? ''}',
      at: _utc(v['paid_at'] ?? v['created_at']),
      covers: payCovers(Map<String, dynamic>.from(v)),
      currency: '${v['currency'] ?? meta['currency'] ?? ''}',
      transactionId: '${v['transaction_id'] ?? ''}',
      hasInvoice: v['has_invoice'] == true,
      invoiceNumber: '${v['invoice_number'] ?? ''}',
    );
  }

  /// One row of GET /parent/children/{id}/package-payments.
  static PaPayment? tryParsePackage(Object? v) {
    if (v is! Map || v['id'] is! num) return null;
    return PaPayment(
      id: (v['id'] as num).toInt(),
      amount: (v['amount'] as num?)?.toDouble() ?? 0,
      status: '${v['status'] ?? ''}',
      courseName: '${v['package_title'] ?? ''}',
      at: _utc(v['paid_at'] ?? v['created_at']),
      refundedAt: _utc(v['refunded_at']),
      currency: '${v['currency'] ?? ''}',
      isPackage: true,
    );
  }
}

String _amount(double a, String currency) => '${appNumber(a, decimals: a == a.roundToDouble() ? 0 : 2)}${currency.isEmpty ? '' : ' ${paCurrency(currency)}'}';

/// The currency as the teacher's and the student's package pages write it (packagePriceLabel: «ر.س»), so the three
/// sides read one amount; the code for one we have no word for.
String paCurrency(String code) => switch (code.toUpperCase()) {
      'EGP' => paT('ج.م', 'EGP'),
      'SAR' => paT('ر.س', 'SAR'),
      _ => code,
    };

/// A child's subscription that ends soon (optional `subscriptions` of the payments list).
class PaSubscription {
  const PaSubscription({required this.courseId, required this.name, required this.endsAt});

  final int courseId;
  final String name;
  final DateTime endsAt;

  int get daysLeft => endsAt.difference(DateTime.now().toUtc()).inHours ~/ 24;

  static PaSubscription? tryParse(Object? v) {
    if (v is! Map || v['course_id'] is! num) return null;
    final at = _utc(v['ends_at']);
    return at == null ? null : PaSubscription(courseId: (v['course_id'] as num).toInt(), name: '${v['course_name'] ?? ''}', endsAt: at);
  }
}

String _money(PaPayment p) => _amount(p.amount, p.currency);

AppTone _tone(String group) => switch (group) {
      'paid' => AppTone.success,
      'review' => AppTone.warning,
      'refunded' => AppTone.neutral,
      _ => AppTone.danger,
    };

Map<String, String> get _langHeader => {'Accept-Language': paIsAr() ? 'ar' : 'en'};

/// One row of the list: the payment and the child it is for.
class _Row {
  const _Row(this.kid, this.payment);

  final int kid;
  final PaPayment payment;
}

/// The hero's figures over the rows of the unfiltered list: what was paid (one currency only), invoices, in review,
/// refunded.
class _Figures {
  const _Figures({this.paid, this.invoices = 0, this.review = 0, this.refunded = 0});

  /// Null when nothing was paid or the payments are in more than one currency.
  final String? paid;
  final int invoices, review, refunded;

  static _Figures of(List<_Row> rows) {
    final paid = [for (final r in rows) if (r.payment.group == 'paid') r.payment];
    final currencies = {for (final p in paid) p.currency};
    return _Figures(
      paid: paid.isEmpty || currencies.length != 1 ? null : _amount(paid.fold<double>(0, (a, p) => a + p.amount), currencies.first),
      invoices: rows.where((r) => r.payment.hasInvoice).length,
      review: rows.where((r) => r.payment.group == 'review').length,
      refunded: rows.where((r) => r.payment.group == 'refunded').length,
    );
  }
}

class ParentPaymentsPage extends StatefulWidget {
  const ParentPaymentsPage({super.key, this.api, this.childId});

  final ApiClient? api;

  /// The child shown first (default: the dashboard's pick — "All" there shows every child — else the first child).
  final int? childId;

  @override
  State<ParentPaymentsPage> createState() => _ParentPaymentsPageState();
}

class _ParentPaymentsPageState extends State<ParentPaymentsPage> {
  late final ApiClient _api = widget.api ?? ApiClient();
  static const _pageSize = 20;
  static const _tabs = ['all', 'paid', 'review', 'refunded'];
  static const _status = {'paid': 'completed', 'review': 'pending', 'refunded': 'refunded'};

  List<PaKid>? _ownKids;

  /// The child shown; null with [_all] = every child.
  int? _child;
  bool _all = false;
  List<_Row>? _items;
  _Figures _figures = const _Figures();

  /// What the list may carry beside the payments (all optional): subscriptions ending soon per child, the ways to pay
  /// and the one-time account fee.
  final Map<int, List<PaSubscription>> _ending = {};
  List<({String key, String label})> _methods = const [];
  ({double amount, String currency, DateTime? at})? _fee;
  final Map<int, int> _offset = {}, _kidTotal = {};
  int _tab = 0, _seq = 0;
  bool _more = false, _notLinked = false, _off = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _child = widget.childId;
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  List<PaKid> get _kids {
    final shared = PaKids.maybeOf(context, listen: false);
    return shared != null && shared.kids.isNotEmpty ? shared.kids : (_ownKids ?? const []);
  }

  Future<void> _start() async {
    if (!mounted) return;
    final shared = PaKids.maybeOf(context, listen: false);
    if (shared == null || shared.kids.isEmpty) {
      try {
        final r = await _api.get('/api/v1/parent/children');
        final list = r is List ? r : (r is Map ? (r['items'] as List? ?? const []) : const []);
        _ownKids = [
          for (final x in list)
            if (x is Map && x['id'] is num) PaKid(id: (x['id'] as num).toInt(), name: '${x['name'] ?? ''}', grade: '${x['grade_name'] ?? ''}'),
        ];
      } catch (e) {
        if (mounted) setState(() => _error = ApiException.from(e).message);
        return;
      }
    }
    if (!mounted) return;
    final kids = _kids;
    if (_child == null) {
      // the dashboard's "All" shows every child; a page opened on its own starts on the first child
      if (shared != null && shared.kids.isNotEmpty && shared.selected == null && kids.length > 1) {
        _all = true;
      } else {
        _child = shared?.selected ?? (kids.isEmpty ? null : kids.first.id);
      }
    }
    if (_child == null && !_all) {
      setState(() => _items = const []);
      return;
    }
    await _load();
  }

  List<int> get _scope => _all ? [for (final k in _kids) k.id] : [?_child];

  Future<void> _load({bool more = false}) async {
    final ids = _scope;
    if (ids.isEmpty) return _start();
    final seq = ++_seq;
    if (!more) {
      setState(() {
        _items = null;
        _error = null;
        _notLinked = false;
      });
      _offset.clear();
      _kidTotal.clear();
    }
    final status = _status[_tabs[_tab]];
    final ask = [for (final id in ids) if (!more || (_offset[id] ?? 0) < (_kidTotal[id] ?? 0)) id];
    // a teacher's package payments: read with the first page only, in parallel, never failing the list
    final packagesF = more ? Future.value(const <List<_Row>>[]) : Future.wait([for (final id in ids) _packagePayments(id)]);
    final tab = _tabs[_tab];
    final results = await Future.wait([
      for (final id in ask)
        _api
            .get('/api/v1/parent/children/$id/payments',
                queryParams: {'skip': more ? (_offset[id] ?? 0) : 0, 'limit': _pageSize, 'status': ?status}, headers: _langHeader)
            .then<Object>((r) => r ?? const <String, dynamic>{}, onError: (Object e) => ApiException.from(e)),
    ]);
    final packages = await packagesF;
    if (!mounted || seq != _seq) return;
    final rows = <_Row>[];
    ApiException? failed;
    var anyOk = false, notLinked = false;
    for (final (i, r) in results.indexed) {
      final id = ask[i];
      if (r is ApiException) {
        if (r.code == 'child_not_linked') {
          notLinked = true;
        } else {
          failed ??= r;
        }
        continue;
      }
      anyOk = true;
      final m = r is Map ? r : const {};
      if (!more) _extras(id, m);
      final page = [for (final x in (m['items'] as List? ?? const [])) ?PaPayment.tryParse(x)];
      _offset[id] = (more ? (_offset[id] ?? 0) : 0) + page.length;
      _kidTotal[id] = (m['total'] as num?)?.toInt() ?? _offset[id]!;
      if (page.length < _pageSize) _kidTotal[id] = _offset[id]!;
      rows.addAll([for (final p in page) _Row(id, p)]);
    }
    for (final list in packages) {
      rows.addAll([for (final r in list) if (tab == 'all' || r.payment.group == tab) r]);
    }
    setState(() {
      if (failed?.code == 'feature_disabled') {
        _off = true;
        return;
      }
      if (!anyOk) {
        if (notLinked && failed == null) {
          _notLinked = true;
          _items = const [];
        } else if (more) {
          showAppNotice(failed!.message, error: true);
        } else {
          _error = failed!.message;
        }
        return;
      }
      if (more && failed != null) showAppNotice(failed.message, error: true);
      final all = [if (more) ...?_items, ...rows]
        ..sort((a, b) => (b.payment.at ?? DateTime(0)).compareTo(a.payment.at ?? DateTime(0)));
      _items = all;
      if (status == null) _figures = _Figures.of(all);
      _more = [for (final id in _scope) (_offset[id] ?? 0) < (_kidTotal[id] ?? 0)].any((x) => x);
    });
  }

  Future<List<_Row>> _packagePayments(int id) async {
    if (AppConfig.disableList.contains('packages')) return const [];
    try {
      final r = await _api.get('/api/v1/parent/children/$id/package-payments', queryParams: {'skip': 0, 'limit': 100}, headers: _langHeader);
      final items = r is Map ? r['items'] : null;
      return [if (items is List) for (final x in items) if (PaPayment.tryParsePackage(x) case final PaPayment p) _Row(id, p)];
    } catch (_) {
      return const []; // the child's other payments still show
    }
  }

  void _extras(int id, Map m) {
    if (m['subscriptions'] is List) _ending[id] = [for (final x in m['subscriptions'] as List) ?PaSubscription.tryParse(x)];
    if (m['methods'] is List) {
      _methods = [for (final x in m['methods'] as List) if (x is Map) (key: '${x['key'] ?? ''}', label: '${x['label'] ?? ''}')];
    }
    final fee = m['account_fee'];
    if (fee is Map && fee['amount'] is num) _fee = (amount: (fee['amount'] as num).toDouble(), currency: '${fee['currency'] ?? ''}', at: _utc(fee['paid_at']));
  }

  void _pick(int? id) {
    if (id == null ? _all : (!_all && id == _child)) return;
    PaKids.maybeOf(context, listen: false)?.select(id);
    setState(() {
      _all = id == null;
      _child = id;
      _figures = const _Figures();
    });
    _load();
  }

  void _open(_Row r) {
    final p = r.payment;
    if (p.hasInvoice) {
      showAppSheet<void>(
        context,
        (_) => paRole(PaInvoicePage(childId: r.kid, paymentId: p.id, api: widget.api, sheet: true)),
        mode: AppSheetMode.side,
      );
    } else {
      showAppSheet<void>(context, (_) => paRole(PaReceiptSheet(payment: p)));
    }
  }

  PaKid? _kid(int id) {
    for (final k in _kids) {
      if (k.id == id) return k;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final off = _off || AppConfig.disableList.contains(kParentPaymentsKey);
    final kids = _kids;
    final kid = _all ? null : (_child == null ? null : _kid(_child!));
    final items = _items;
    final f = _figures;
    final paid = f.paid;
    final String title;
    if (paid != null) {
      title = kid == null ? paFmt('pa_pay_paid_title', {'amount': paid}) : paFmt('pa_pay_paid_title_kid', {'amount': paid, 'name': kid.firstName});
    } else {
      title = kid == null ? 'pa_payments'.tr : paFmt('pa_pay_child_title', {'name': kid.firstName});
    }
    final ending = [for (final id in _scope) for (final s in _ending[id] ?? const <PaSubscription>[]) (kid: id, sub: s)]..sort((a, b) => a.sub.endsAt.compareTo(b.sub.endsAt));
    String fig(int n) => items == null && n == 0 ? '—' : appDigits('$n');
    final hero = PaHero(
      kicker: 'pa_payments'.tr,
      title: title,
      subtitle: (kid == null ? 'pa_pay_all_sub' : 'pa_pay_child_sub').tr,
      stats: [
        PaHeroStat(valueFirst: true, label: 'pa_pay_fig_paid'.tr, value: paid ?? (items == null ? '—' : appDigits('0'))),
        PaHeroStat(valueFirst: true, label: 'pa_pay_fig_invoices'.tr, value: fig(f.invoices)),
        PaHeroStat(valueFirst: true, label: 'pa_pay_status_review'.tr, value: fig(f.review)),
        if (_ending.isNotEmpty)
          PaHeroStat(valueFirst: true, label: paT('اشتراكات تنتهي قريبًا', 'Ending soon'), value: appDigits('${ending.length}'))
        else
          PaHeroStat(valueFirst: true, label: 'pa_pay_tab_refunded'.tr, value: fig(f.refunded)),
      ],
    );
    final Widget list;
    if (_notLinked) {
      list = AppEmpty(icon: Icons.link_off_rounded, title: 'pa_pay_not_linked'.tr, message: 'pa_pay_not_linked_sub'.tr);
    } else if (_error != null && items == null) {
      list = ErrorRetry(message: _error!, onRetry: _load);
    } else if (items == null) {
      list = const AppListSkeleton(items: 3, padding: EdgeInsets.zero);
    } else if (_child == null && !_all) {
      list = AppEmpty(icon: Icons.family_restroom_rounded, title: 'pa_pay_no_kids'.tr);
    } else if (items.isEmpty) {
      list = _tab == 0
          ? AppEmpty(icon: Icons.receipt_long_outlined, title: 'pa_pay_none'.tr, message: 'pa_pay_none_child'.tr)
          : AppEmpty(icon: Icons.filter_alt_off_outlined, title: 'pa_pay_none_filter'.tr);
    } else {
      list = LayoutBuilder(builder: (context, box) {
        final table = box.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= Breakpoints.mobile * .7;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (table) const _TableHead(),
          for (final r in items)
            _PaymentRow(
              key: ValueKey('pa.pay.${_all ? '${r.kid}.' : ''}${r.payment.isPackage ? 'pkg.' : ''}${r.payment.id}'),
              payment: r.payment,
              kid: _all ? _kid(r.kid) : null,
              table: table,
              onTap: () => _open(r),
            ),
          if (_more) ...[
            const SizedBox(height: AppSpace.sm),
            AppButton.ghost(key: const ValueKey('pa.pay.more'), label: 'pa_pay_more'.tr, onPressed: () => _load(more: true)),
          ],
        ]);
      });
    }
    final tabs = AppTabs(
      items: [for (final t in _tabs) AppTabItem('pa_pay_tab_$t'.tr)],
      index: _tab,
      onChanged: (i) {
        setState(() => _tab = i);
        _load();
      },
    );
    final invoices = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LayoutBuilder(builder: (context, box) {
          final head = Text('pa_pay_invoices'.tr, style: AppType.section(context));
          if (box.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= Breakpoints.mobile * .7) {
            return Row(children: [Expanded(child: head), const SizedBox(width: AppSpace.md), Flexible(flex: 2, child: tabs)]);
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            head,
            const SizedBox(height: AppSpace.sm),
            AppTabs(items: tabs.items, index: tabs.index, onChanged: tabs.onChanged, expand: true),
          ]);
        }),
        const SizedBox(height: AppSpace.sm),
        list,
      ]),
    );
    final side = <Widget>[
      if (ending.isNotEmpty) _Ending(rows: ending, kidOf: _kid),
      if (_methods.isNotEmpty) _Methods(methods: _methods),
      if (_fee != null)
        AppCard(
          variant: AppCardVariant.flat,
          title: paT('رسوم تفعيل الحساب', 'Account fee'),
          child: Text(
            [
              paT('دُفعت مرة واحدة: ${_amount(_fee!.amount, _fee!.currency)}', 'Paid once: ${_amount(_fee!.amount, _fee!.currency)}'),
              if (_fee!.at != null) AppTime.date(_fee!.at!),
            ].join(paT('، ', ', ')),
            style: AppType.meta(context),
          ),
        ),
      if (_all && items != null && items.isNotEmpty) _ByChild(kids: kids, rows: items, onPick: _pick),
      if (items != null && items.isNotEmpty) PaNote(icon: Icons.info_outline_rounded, text: 'pa_pay_invoice_note'.tr),
    ];
    return BasePage(
      key: const ValueKey(kParentPaymentsKey),
      appBar: ScreenAppBar(title: 'pa_payments'.tr, actions: paBarTools(context), onRefresh: _load),
      child: off
          ? Center(child: AppEmpty(icon: Icons.lock_outline_rounded, title: 'pa_pay_off'.tr))
          : PaHeroPage(
              onRefresh: _load,
              band: kids.length > 1
                  ? PaSwitcherBand(kids: kids, selectedId: _child, allSelected: _all, onSelect: _pick)
                  : null,
              hero: hero,
              body: PaColumns(startFlex: 2, endFlex: 1, start: [invoices], end: side),
            ),
    );
  }
}

/// "Subscriptions ending soon" (Pa2Pay `.py-sub`): the child, the course, when it ends, Renew (the first in orange).
class _Ending extends StatelessWidget {
  const _Ending({required this.rows, required this.kidOf});

  final List<({int kid, PaSubscription sub})> rows;
  final PaKid? Function(int id) kidOf;

  @override
  Widget build(BuildContext context) => AppCard(
        title: paT('اشتراكات تنتهي قريبًا', 'Subscriptions ending soon'),
        child: PaStack(gap: AppSpace.sm, children: [
          for (final (i, r) in rows.indexed)
            Row(children: [
              PaKidAvatar(id: r.kid, name: kidOf(r.kid)?.name ?? '', size: AppSpace.xl),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text([r.sub.name, kidOf(r.kid)?.firstName ?? ''].where((x) => x.isNotEmpty).join(paT('، ', ', ')),
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w700)),
                  Text(
                    '${r.sub.daysLeft <= 0 ? paT('ينتهي اليوم', 'Ends today') : countText(r.sub.daysLeft, ar1: 'ينتهي غدًا', ar2: 'ينتهي بعد يومين', arFew: 'ينتهي بعد {n} أيام', arMany: 'ينتهي بعد {n} يومًا', en1: 'Ends tomorrow', en: 'Ends in {n} days')}${paT('، ', ', ')}${AppTime.date(r.sub.endsAt, pattern: 'd MMMM')}',
                    style: AppType.meta(context),
                  ),
                ]),
              ),
              const SizedBox(width: AppSpace.xs),
              i == 0
                  ? AppButton.hot(label: paT('جدِّد', 'Renew'), size: AppButtonSize.sm, onPressed: () => AppNavigator.openCourse(r.sub.courseId))
                  : AppButton.secondary(label: paT('جدِّد', 'Renew'), size: AppButtonSize.sm, onPressed: () => AppNavigator.openCourse(r.sub.courseId)),
            ]),
        ]),
      );
}

/// The ways to pay the platform accepts (Pa2Pay `.py-m`). No cards are stored, so none is listed.
class _Methods extends StatelessWidget {
  const _Methods({required this.methods});

  final List<({String key, String label})> methods;

  static IconData _icon(String key) => key.contains('card') || key.contains('mada')
      ? Icons.credit_card_rounded
      : key.contains('bank') || key.contains('transfer')
          ? Icons.account_balance_outlined
          : key.contains('cash')
              ? Icons.payments_outlined
              : Icons.account_balance_wallet_outlined;

  @override
  Widget build(BuildContext context) => AppCard(
        title: paT('طرق الدفع', 'Ways to pay'),
        child: PaStack(gap: AppSpace.sm, children: [for (final m in methods) AppTile(icon: _icon(m.key), title: m.label)]),
      );
}

/// The table's column heads on a wide card (Pa2Pay `.py-th`).
class _TableHead extends StatelessWidget {
  const _TableHead();

  @override
  Widget build(BuildContext context) {
    final style = AppType.label(context).copyWith(color: context.colors.textMedium, fontWeight: FontWeight.w700);
    Widget cell(String key, int flex) => Expanded(flex: flex, child: Text(key.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: style));
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpace.sm, 0, AppSpace.sm, AppSpace.xs),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.colors.kit.line, width: AppBorder.strong))),
      child: Row(children: [
        cell('pa_pay_col_invoice', 3),
        const SizedBox(width: AppSpace.sm),
        cell('pa_pay_col_item', 5),
        const SizedBox(width: AppSpace.sm),
        cell('pa_receipt_amount', 2),
        const SizedBox(width: AppSpace.sm),
        cell('pa_pay_col_status', 2),
      ]),
    );
  }
}

/// A child's name on a row (Pa2 `.al-kc`): the small avatar and the first name on the child's tint and edge.
class _KidTag extends StatelessWidget {
  const _KidTag({required this.kid});

  final PaKid kid;

  @override
  Widget build(BuildContext context) {
    final tone = paKidTone(context, kid.id);
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.xxs, AppSpace.xxs, AppSpace.xs, AppSpace.xxs),
      decoration: BoxDecoration(
        color: tone.tint,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: tone.color, width: AppBorder.strong),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        PaKidAvatar(id: kid.id, name: kid.name, size: AppIconSize.md),
        const SizedBox(width: AppSpace.xxs),
        Flexible(
          child: Text(kid.firstName,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: tone.ink, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow({super.key, required this.payment, required this.onTap, this.kid, this.table = false});

  final PaPayment payment;

  /// The child's tag under the item ("All" only).
  final PaKid? kid;

  /// The wide card's table row (four columns); else the phone's two by two.
  final bool table;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = payment;
    final c = context.colors;
    final item = p.courseName.isNotEmpty ? p.courseName : appDigits('#${p.id}');
    final no = p.invoiceNumber.isNotEmpty ? p.invoiceNumber : appDigits('#${p.id}');
    final ident = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(no, textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, letterSpacing: AppBorder.hairline)),
      if (p.at != null) Text(AppTime.date(p.at!), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
    ]);
    final what = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(item, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
      if (p.covers case final String covers) Text(covers, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
      if (p.isPackage) ...[const SizedBox(height: AppSpace.xxs), AppStatusBadge(label: 'pkp_pay_kind'.tr, tone: AppTone.info, dense: true)],
      if (kid != null) ...[const SizedBox(height: AppSpace.xxs), _KidTag(kid: kid!)],
    ]);
    final amount = Text(_money(p), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700));
    final status = AppStatusBadge(label: 'pa_pay_status_${p.group}'.tr, tone: _tone(p.group));
    final Widget body;
    if (table) {
      body = Row(children: [
        Expanded(flex: 3, child: ident),
        const SizedBox(width: AppSpace.sm),
        Expanded(flex: 5, child: what),
        const SizedBox(width: AppSpace.sm),
        Expanded(flex: 2, child: Align(alignment: AlignmentDirectional.centerStart, child: amount)),
        const SizedBox(width: AppSpace.sm),
        Expanded(flex: 2, child: Align(alignment: AlignmentDirectional.centerStart, child: status)),
      ]);
    } else {
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: ident),
          const SizedBox(width: AppSpace.sm),
          Flexible(child: amount),
        ]),
        const SizedBox(height: AppSpace.sm),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: what),
          const SizedBox(width: AppSpace.sm),
          Flexible(child: status),
        ]),
      ]);
    }
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.tile),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          padding: EdgeInsets.symmetric(vertical: AppSpace.sm, horizontal: table ? AppSpace.sm : AppSpace.xxs),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.kit.line, width: AppBorder.hairline))),
          child: body,
        ),
      ),
    );
  }
}

/// "By child" beside the table when every child is shown: each child's paid total and invoices; a tap shows that
/// child only.
class _ByChild extends StatelessWidget {
  const _ByChild({required this.kids, required this.rows, required this.onPick});

  final List<PaKid> kids;
  final List<_Row> rows;
  final ValueChanged<int?> onPick;

  @override
  Widget build(BuildContext context) {
    final entries = [
      for (final k in kids)
        if (rows.any((r) => r.kid == k.id)) (k, _Figures.of([for (final r in rows) if (r.kid == k.id) r])),
    ];
    return AppCard(
      title: 'pa_pay_by_child'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, (k, f)) in entries.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpace.xs),
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: ValueKey('pa.pay.kid.${k.id}'),
              borderRadius: BorderRadius.circular(AppRadius.tile),
              onTap: () => onPick(k.id),
              child: Container(
                constraints: const BoxConstraints(minHeight: AppTouch.min),
                padding: const EdgeInsets.all(AppSpace.sm),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.tile),
                  border: Border.all(color: context.colors.kit.line, width: AppBorder.strong),
                ),
                child: Row(children: [
                  PaKidAvatar(id: k.id, name: k.name, size: AppChip.height),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(k.firstName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
                      Text(
                        countText(f.invoices,
                            ar1: 'فاتورة واحدة', ar2: 'فاتورتان', arFew: '{n} فواتير', arMany: '{n} فاتورة', en1: '1 invoice', en: '{n} invoices'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.meta(context),
                      ),
                    ]),
                  ),
                  const SizedBox(width: AppSpace.xs),
                  Flexible(
                    child: Text(f.paid ?? '—', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
                  ),
                ]),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

/// The receipt of one payment that has no invoice (yet), as the server sent it: no tax lines it did not send.
class PaReceiptSheet extends StatelessWidget {
  const PaReceiptSheet({super.key, required this.payment});

  final PaPayment payment;

  @override
  Widget build(BuildContext context) {
    final p = payment;
    return AppSheetContent(
      title: 'pa_receipt'.tr,
      icon: Icons.receipt_long_outlined,
      children: [
        _Box(children: [
          Align(alignment: AlignmentDirectional.centerStart, child: AppStatusBadge(label: 'pa_pay_status_${p.group}'.tr, tone: _tone(p.group))),
          const SizedBox(height: AppSpace.xs),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('pa_receipt_no'.tr, style: AppType.meta(context)),
            Text(appDigits('#${p.id}'), textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.headline(context)),
            if (p.at != null) Text(AppTime.dateTime(p.at!), style: AppType.meta(context)),
          ]),
        ]),
        const SizedBox(height: AppSpace.sm),
        _Box(children: [
          if (p.courseName.isNotEmpty) _Line(label: (p.isPackage ? 'pkp_pay_kind' : 'pa_invoice_course').tr, value: p.courseName),
          _Line(label: 'pa_receipt_amount'.tr, value: _money(p)),
          if (p.method.isNotEmpty) _Line(label: 'pa_receipt_method'.tr, value: p.method),
          if (p.transactionId.isNotEmpty) _Line(label: 'pa_receipt_ref'.tr, value: p.transactionId),
        ]),
        const SizedBox(height: AppSpace.sm),
        if (p.isPackage && p.refundedAt != null) ...[
          PaNote(icon: Icons.undo_rounded, text: paFmt('pa_invoice_refunded_at', {'date': AppTime.date(p.refundedAt!)})),
          const SizedBox(height: AppSpace.sm),
        ],
        PaNote(icon: Icons.info_outline_rounded, text: p.group == 'review' ? 'pa_invoice_not_ready_sub'.tr : 'pa_receipt_note'.tr),
        const SizedBox(height: AppSpace.md),
        AppButton.secondary(label: 'pa_close'.tr, expand: true, onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: c.kit.well,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({super.key, required this.label, required this.value, this.strong = false, this.sub, this.total = false, this.boxed = false});

  final String label, value;
  final bool strong;

  /// A line under the label (the course line's course).
  final String? sub;

  /// The invoice's total row (bold, padded like the lines of the invoice box).
  final bool total;

  /// A row of the invoice's lines box (its own padding).
  final bool boxed;

  @override
  Widget build(BuildContext context) {
    final big = strong || total;
    return Padding(
      padding: boxed
          ? const EdgeInsets.symmetric(vertical: AppSpace.sm, horizontal: AppSpace.sm)
          : const EdgeInsets.symmetric(vertical: AppSpace.xxs),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: big ? AppType.tileTitle(context) : AppType.meta(context)),
            if (sub != null) Text(sub!, style: AppType.meta(context)),
          ]),
        ),
        const SizedBox(width: AppSpace.xs),
        Flexible(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            heightFactor: 1,
            child: Text(
            value,
            textAlign: TextAlign.end,
            style: total ? AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w800) : AppType.row(context).copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ]),
    );
  }
}

// ── the invoice ──────────────────────────────────────────────────────────────

/// One line of an invoice (`items[]` or `vat[]`).
@immutable
class PaInvoiceLine {
  const PaInvoiceLine({required this.key, required this.label, required this.amount, this.percent});

  final String key, label;
  final double amount;
  final double? percent;
}

/// GET …/payments/{pid}/invoice.
@immutable
class PaInvoice {
  const PaInvoice({
    required this.number,
    required this.paymentId,
    required this.status,
    required this.currency,
    this.issuedAt,
    this.refundedAt,
    this.taxNumber,
    this.studentName = '',
    this.billedTo = '',
    this.courseName = '',
    this.method = '',
    this.items = const [],
    this.vat = const [],
    this.subtotal = 0,
    this.total = 0,
    this.totalLabel = '',
  });

  final String number, status, currency, studentName, billedTo, courseName, method, totalLabel;
  final int paymentId;
  final DateTime? issuedAt, refundedAt;

  /// The seller's tax number, null when the super admin set none (no row then).
  final String? taxNumber;
  final List<PaInvoiceLine> items;

  /// Empty when no VAT was charged (no VAT row then).
  final List<PaInvoiceLine> vat;
  final double subtotal, total;

  bool get refunded => status == 'refunded';

  static String _name(Object? v) => v is Map ? '${v['name'] ?? ''}' : '';

  static List<PaInvoiceLine> _lines(Object? v) => [
        for (final x in (v is List ? v : const []))
          if (x is Map)
            PaInvoiceLine(
              key: '${x['key'] ?? ''}',
              label: '${x['label'] ?? ''}',
              amount: (x['amount'] as num?)?.toDouble() ?? 0,
              percent: (x['percent'] as num?)?.toDouble(),
            ),
      ];

  factory PaInvoice.fromJson(Map<String, dynamic> j) {
    final seller = j['seller'] is Map ? j['seller'] as Map : const {};
    final tax = '${seller['tax_number'] ?? ''}'.trim();
    return PaInvoice(
      number: '${j['invoice_number'] ?? ''}',
      paymentId: (j['payment_id'] as num?)?.toInt() ?? 0,
      status: '${j['status'] ?? ''}',
      currency: '${j['currency'] ?? ''}',
      issuedAt: _utc(j['issued_at']),
      refundedAt: _utc(j['refunded_at']),
      taxNumber: tax.isEmpty ? null : tax,
      studentName: _name(j['student']),
      billedTo: _name(j['billed_to']),
      courseName: _name(j['course']),
      method: '${j['method'] ?? ''}',
      items: _lines(j['items']),
      vat: _lines(j['vat']),
      subtotal: (j['subtotal'] as num?)?.toDouble() ?? 0,
      total: (j['total'] as num?)?.toDouble() ?? 0,
      totalLabel: '${j['total_label'] ?? ''}',
    );
  }
}

/// Saves a PDF: the share sheet on a phone (save to Files, send on WhatsApp), a download on the web.
Future<void> paSavePdf(Uint8List bytes, String name) async {
  if (kIsWeb) {
    await FileSaver.instance.saveFile(name: name, bytes: bytes, fileExtension: 'pdf', mimeType: MimeType.pdf);
    return;
  }
  try {
    await SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(bytes, mimeType: 'application/pdf', name: '$name.pdf')],
      fileNameOverrides: ['$name.pdf'],
    ));
  } catch (_) {
    await FileSaver.instance.saveFile(name: name, bytes: bytes, fileExtension: 'pdf', mimeType: MimeType.pdf);
  }
}

class PaInvoicePage extends StatefulWidget {
  const PaInvoicePage({super.key, required this.childId, required this.paymentId, this.api, this.sheet = false});

  final int childId, paymentId;
  final ApiClient? api;

  /// Drawn as the side sheet's content (the payments list opens it so, Pa2Pay `screen=invoice`) instead of a page.
  final bool sheet;

  @override
  State<PaInvoicePage> createState() => _PaInvoicePageState();
}

class _PaInvoicePageState extends State<PaInvoicePage> {
  late final ApiClient _api = widget.api ?? ApiClient();
  PaInvoice? _invoice;
  String? _error, _code;
  bool _pdfBusy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _code = null;
    });
    try {
      final r = await _api.get('/api/v1/parent/children/${widget.childId}/payments/${widget.paymentId}/invoice', headers: _langHeader);
      if (mounted) setState(() => _invoice = PaInvoice.fromJson(r is Map ? Map<String, dynamic>.from(r) : const {}));
    } catch (e) {
      final x = ApiException.from(e);
      if (mounted) {
        setState(() {
          _code = x.code;
          _error = x.message;
        });
      }
    }
  }

  Future<void> _pdf() async {
    if (_pdfBusy) return;
    setState(() => _pdfBusy = true);
    try {
      final bytes = await _api.getBytes('/api/v1/parent/children/${widget.childId}/payments/${widget.paymentId}/invoice/pdf', headers: _langHeader);
      final inv = _invoice;
      await paSavePdf(bytes, inv == null || inv.number.isEmpty ? 'invoice-${widget.paymentId}' : inv.number);
      if (kIsWeb) showAppNotice('pa_invoice_saved'.tr);
    } catch (e) {
      final x = e is ApiException ? e : null;
      showAppNotice(x == null || x.code == 'invoice_pdf_failed' ? 'pa_invoice_pdf_failed'.tr : x.message, error: true);
    } finally {
      if (mounted) setState(() => _pdfBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inv = _invoice;
    final Widget body;
    if (inv != null) {
      body = PaInvoiceView(invoice: inv, onPdf: _pdf, pdfBusy: _pdfBusy);
    } else if (_code == 'invoice_not_ready') {
      body = AppEmpty(icon: Icons.hourglass_top_rounded, title: 'pa_invoice_not_ready'.tr, message: 'pa_invoice_not_ready_sub'.tr);
    } else if (_code == 'child_not_linked') {
      body = AppEmpty(icon: Icons.link_off_rounded, title: 'pa_pay_not_linked'.tr, message: 'pa_pay_not_linked_sub'.tr);
    } else if (_error != null) {
      body = ErrorRetry(message: _error!, onRetry: _load);
    } else {
      body = const AppListSkeleton(items: 4, padding: EdgeInsets.zero);
    }
    if (widget.sheet) {
      return AppSheetContent(title: _invoiceTitle(inv), icon: Icons.receipt_long_outlined, children: [body]);
    }
    return BasePage(
      key: const ValueKey(kParentPaymentsKey),
      appBar: ScreenAppBar(title: _invoiceTitle(inv)),
      child: ListView(
        padding: const EdgeInsets.all(AppSpace.md),
        children: [
          Center(
            child: ConstrainedBox(constraints: BoxConstraints(maxWidth: AppWidth.form.max), child: body),
          ),
        ],
      ),
    );
  }
}

/// "Simplified tax invoice" when VAT was charged (Pa2Pay's drawer), else "Invoice".
String _invoiceTitle(PaInvoice? inv) => (inv != null && inv.vat.isNotEmpty ? 'pa_invoice_tax_title' : 'pa_invoice').tr;

/// The invoice with plain values (the layout tests, the goldens), as Pa2Pay's drawer draws it: the number and its
/// status, From / To, the lines with the VAT and the total, the payment method, Download PDF.
class PaInvoiceView extends StatelessWidget {
  const PaInvoiceView({super.key, required this.invoice, this.onPdf, this.pdfBusy = false});

  final PaInvoice invoice;
  final VoidCallback? onPdf;
  final bool pdfBusy;

  @override
  Widget build(BuildContext context) {
    final inv = invoice;
    final cur = inv.currency;
    final c = context.colors;
    final seller = AppIdentity.instance.name;
    final to = inv.billedTo.isNotEmpty ? inv.billedTo : inv.studentName;
    final rule = Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.kit.line);
    return PaStack(gap: AppSpace.sm, children: [
      // the number, the date and the status
      Container(
        padding: const EdgeInsets.all(AppSpace.md),
        decoration: BoxDecoration(color: c.kit.well, borderRadius: BorderRadius.circular(AppRadius.tile)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('pa_invoice_no'.tr, style: AppType.meta(context)),
              Text(inv.number, textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.headline(context)),
              if (inv.issuedAt != null) Text(AppTime.date(inv.issuedAt!), style: AppType.meta(context)),
            ]),
          ),
          const SizedBox(width: AppSpace.sm),
          Flexible(
            child: AppStatusBadge(
              key: ValueKey('pa.invoice.${inv.refunded ? 'refunded' : 'paid'}'),
              label: (inv.refunded ? 'pa_invoice_refunded' : 'pa_pay_status_paid').tr,
              tone: inv.refunded ? AppTone.info : AppTone.success,
            ),
          ),
        ]),
      ),
      if (inv.refunded && inv.refundedAt != null)
        PaNote(icon: Icons.undo_rounded, text: paFmt('pa_invoice_refunded_at', {'date': AppTime.date(inv.refundedAt!)})),
      // From / To
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (seller.isNotEmpty || inv.taxNumber != null) ...[
            Expanded(
              child: _Party(label: 'pa_invoice_from'.tr, name: seller, children: [
                if (inv.taxNumber != null) ...[
                  Text('pa_invoice_tax_no'.tr, style: AppType.meta(context)),
                  Text(inv.taxNumber!,
                      key: const ValueKey('pa.invoice.tax_number'), textDirection: TextDirection.ltr, style: AppType.meta(context)),
                ],
              ]),
            ),
            const SizedBox(width: AppSpace.sm),
          ],
          Expanded(
            child: _Party(label: 'pa_invoice_to'.tr, name: to, children: [
              if (inv.billedTo.isNotEmpty && inv.studentName.isNotEmpty)
                Text(paFmt('pa_invoice_parent_of', {'name': inv.studentName}), style: AppType.meta(context)),
            ]),
          ),
        ]),
      ),
      // the lines
      Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.tile),
          border: Border.all(color: c.kit.line, width: AppBorder.strong),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, l) in inv.items.indexed) ...[
            if (i > 0) rule,
            _Line(
              label: l.label,
              value: _amount(l.amount, cur),
              strong: l.key == 'course',
              sub: l.key == 'course' && inv.courseName.isNotEmpty && inv.courseName != l.label ? inv.courseName : null,
              boxed: true,
            ),
          ],
          if (inv.vat.isNotEmpty) ...[
            // the subtotal only adds something over more than one line
            if (inv.items.length > 1) ...[
              rule,
              _Line(label: 'pa_invoice_subtotal'.tr, value: _amount(inv.subtotal, cur), boxed: true),
            ],
            for (final (i, v) in inv.vat.indexed) ...[
              rule,
              _Line(key: ValueKey('pa.invoice.vat.$i'), label: v.label, value: _amount(v.amount, cur), boxed: true),
            ],
          ],
          rule,
          ColoredBox(
            color: c.kit.well,
            child: _Line(
              label: (inv.vat.isNotEmpty ? 'pa_invoice_total_vat' : 'pa_invoice_total').tr,
              value: inv.totalLabel.isNotEmpty ? appDigits(inv.totalLabel) : _amount(inv.total, cur),
              total: true,
              boxed: true,
            ),
          ),
        ]),
      ),
      if (inv.method.isNotEmpty)
        Container(
          padding: const EdgeInsets.all(AppSpace.sm),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: c.kit.line, width: AppBorder.strong),
          ),
          child: Row(children: [
            AppIconBox(icon: Icons.credit_card_rounded),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('pa_receipt_method'.tr, style: AppType.meta(context)),
                Text(inv.method, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
              ]),
            ),
          ]),
        ),
      if (onPdf != null) ...[
        const SizedBox(height: AppSpace.xs),
        AppButton.primary(
          key: const ValueKey('pa.invoice.pdf'),
          label: 'pa_invoice_pdf'.tr,
          glyph: 'download',
          expand: true,
          busy: pdfBusy,
          onPressed: onPdf,
        ),
      ],
    ]);
  }
}

/// One side of the invoice (Pa2Pay `.py-box`): "From" or "To", the name, a line under it.
class _Party extends StatelessWidget {
  const _Party({required this.label, required this.name, this.children = const []});

  final String label, name;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(AppSpace.sm),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.tile),
          border: Border.all(color: context.colors.kit.line, width: AppBorder.strong),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: AppType.meta(context)),
          if (name.isNotEmpty) Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
          ...children,
        ]),
      );
}
