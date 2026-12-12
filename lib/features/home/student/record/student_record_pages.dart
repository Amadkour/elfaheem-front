// lib/features/home/student/record/student_record_pages.dart — a student's own record (D-290, phase 7): configurations of the
// shared list (entity_list_page.dart), nothing of their own.
//
//   Grades and certificates    StudentGradesPage: every assessment (GET /entities/students/{me}/grades) · certificates
//   Payments and subscriptions StudentMoneyPage:  payments · subscription events
//   Courses I left             studentLeftCoursesList: My courses' "Left" filter, with the date and reason
//
// A grade or payment opens its course's panel: progress, lessons, deadlines, the assessments of that course and the
// student's history in it. The server scopes every list to the student themselves.
library;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_widgets.dart' show enrollMoney;
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart' show currencySymbolFor;
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/core/entities/entities_api.dart';
import 'package:flutter_education_app/core/entities/entity_models.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/master_detail/entity_chip.dart';
import 'package:flutter_education_app/design/master_detail/entity_list_page.dart';
import 'package:flutter_education_app/design/master_detail/entity_specs.dart';
import 'package:flutter_education_app/design/master_detail/entity_exports.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart' show MyAuthProvider;
import 'package:flutter_education_app/features/certificates/student/my_certificates_screen.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:provider/provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/course_access.dart' show parseUtc;
import 'package:flutter_education_app/design/app_table_export.dart';

Future<EntityPage<T>> _rows<T extends EntityItem>(int studentId, String section, EntityListQuery q) async {
  final p = await EntitiesApi.instance.page(EntityRef(EntityKind.student, studentId), section, query: q);
  return EntityPage<T>(items: p.items.whereType<T>().toList(), total: p.total, page: p.page, size: p.size, pages: p.pages);
}

/// The score as marks, "44 of 50", in the result's tone (failed red, low amber, the rest green); [gradeBadge] when the
/// grade has no marks yet (held, waiting for review).
Widget _marksBadge(GradeRow g) {
  final s = g.score, m = g.maxScore;
  if (s == null || m == null || m <= 0 || g.percentage == null) return gradeBadge(g);
  final tone = g.passed == false ? AppTone.danger : ((g.percentage ?? 0) < 70 ? AppTone.warning : AppTone.success);
  return AppStatusBadge(label: mdText('sp_marks_of', {'a': appNumber(s, decimals: s == s.roundToDouble() ? 0 : 1), 'b': appNumber(m, decimals: m == m.roundToDouble() ? 0 : 1)}), tone: tone, dense: true);
}

final ValueNotifier<List<AppHeroStat>> _noStats = ValueNotifier(const []);

Widget _courseCell(EntityCourse? course) => course == null ? const SizedBox.shrink() : EntityChip(course.ref);

// ── Grades ───────────────────────────────────────────────────────────────────

EntityListConfig<GradeRow> studentGradesList(int studentId) => EntityListConfig<GradeRow>(
      id: 'student_grades',
      title: 'md_p7_sec_grades'.tr,
      rowKind: EntityKind.course,
      load: (q) => _rows<GradeRow>(studentId, 'grades', q),
      idOf: (r) => '${r.source}:${r.id}',
      refOf: (r) => r.course?.ref,
      searchHint: 'sv_md_p7_search_grades'.tr,
      plain: true,
      sorts: const ['newest', 'oldest', 'score_desc', 'score_asc'],
      empty: EntityListEmpty(Icons.grading_rounded, 'md_p7_empty_grades'.tr),
      columns: [
        AppTableColumn(
          key: 'title',
          label: 'md_p7_assessment'.tr,
          primary: true,
          flex: 3,
          cell: (context, r) => Text(r.title.isEmpty ? 'md_p7_grade_untitled'.tr : r.title,
              maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
        ),
        AppTableColumn(
          key: 'course',
          label: 'md_kind_course'.tr,
          flex: 2,
          cell: (context, r) => Text(r.course?.ref.name ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        ),
        AppTableColumn(key: 'score', label: 'md_p7_score'.tr, cell: (context, r) => _marksBadge(r)),
        AppTableColumn.text(key: 'at', label: 'md_p7_date'.tr, text: (r) => mdDate(r.at)),
      ],
      // a phone row (Stu2Profile grades): the assessment, its course, and the marks under them
      card: (context, r) => Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(r.title.isEmpty ? 'md_p7_grade_untitled'.tr : r.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
          if (r.course != null) Text(r.course!.ref.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          const SizedBox(height: AppSpace.xs),
          _marksBadge(r),
        ]),
      ),
      export: entityGradeExport(),
    );

// ── Payments and subscriptions ───────────────────────────────────────────────

String _payMoney(PaymentRow r) => enrollMoney(r.amount!, currencySymbolFor(r.currency));

/// "How it was paid" in words; an unknown method as the server names it.
String _payMethod(String m) => switch (m.toLowerCase()) {
      'card' || 'paymob' || 'moyasar' => 'c1_hs_card'.tr,
      'bank_transfer' || 'bank' => 'c1_hs_bank'.tr,
      'instapay' => 'c1_hs_instapay'.tr,
      _ => mdHumanize(m),
    };

Widget _payTitle(BuildContext context, PaymentRow r) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(r.course?.ref.name ?? '—', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
      if ([if (r.method != null) _payMethod(r.method!), ?payCovers(r.json)] case final meta when meta.isNotEmpty)
        Text(meta.join(AppConfig.lang == 'ar' ? '، ' : ', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
    ]);

/// The period a payment paid for: the month of a monthly plan ("December 2026"), else its dates; null when not kept.
String? payCovers(Map<String, dynamic> j) {
  final from = parseUtc(j['covers_from']), to = parseUtc(j['covers_to']);
  if (from == null || to == null) return null;
  if (j['plan'] == 'monthly') return AppTime.date(from, pattern: 'MMMM y');
  return 'w3_covers'.tr.replaceAll('{a}', AppTime.date(from)).replaceAll('{b}', AppTime.date(to));
}

/// My own payments: `GET /my-payments` (with the course, the currency, the period paid for, and on the first page the
/// `summary` of the hero).
Future<EntityPage<PaymentRow>> myPayments(EntityListQuery q) async {
  final j = entityMap(await ApiClient().get('/api/v1/my-payments', queryParams: {'skip': (q.page - 1) * q.size, 'limit': q.size})) ?? const {};
  final items = [
    for (final raw in (j['items'] as List? ?? const []))
      if (entityMap(raw) case final Map<String, dynamic> p)
        PaymentRow.fromJson({
          ...p,
          'method': p['payment_method'],
          'course': {'id': p['course_id'], 'name_ar': p['course_name'], 'name_en': p['course_name_en']},
        }),
  ];
  final total = entityInt(j['total']);
  return EntityPage(items: items, total: total, page: q.page, size: q.size, pages: (total / q.size).ceil(), summary: entityMap(j['summary']) ?? const {});
}

/// The hero of the history: what was paid, the courses open now, what is under review and what was left.
List<AppHeroStat> paymentStats(Map<String, dynamic> s) {
  if (s.isEmpty) return const [];
  final paid = [
    for (final p in (s['paid'] as List? ?? const []))
      if (p is Map && p['amount'] is num) enrollMoney((p['amount'] as num).toDouble(), currencySymbolFor('${p['currency']}')),
  ];
  return [
    if (paid.isNotEmpty) AppHeroStat(value: paid.take(2).join(' + '), label: 'w3_paid_all'.tr),
    AppHeroStat(value: appNumber(entityInt(s['active_subscriptions'])), label: 'w3_active_subs'.tr),
    if (entityInt(s['pending_count']) > 0) AppHeroStat(value: appNumber(entityInt(s['pending_count'])), label: 'w3_under_review'.tr),
    if (entityInt(s['left_count']) > 0) AppHeroStat(value: appNumber(entityInt(s['left_count'])), label: 'w3_left'.tr),
  ];
}

/// A row of the history on a phone: the title, the date, then the figure with the state at the end.
class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.title, required this.meta, this.value, this.badge});

  final Widget title;
  final String meta;
  final String? value;
  final Widget? badge;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          title,
          Text(meta, style: AppType.meta(context)),
          if (value != null || badge != null)
            Row(children: [
              Expanded(child: Text(value ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context))),
              ?badge,
            ]),
        ]),
      );
}

EntityListConfig<PaymentRow> studentPaymentsList({ValueChanged<Map<String, dynamic>>? onSummary}) => EntityListConfig<PaymentRow>(
      id: 'student_payments',
      title: 'md_sec_payments'.tr,
      rowKind: EntityKind.course,
      load: (q) async {
        final p = await myPayments(q);
        if (q.page == 1) onSummary?.call(p.summary);
        return p;
      },

      idOf: (r) => r.id,
      refOf: (r) => r.course?.ref,
      searchable: false,
      savedViews: false,
      plain: true,
      empty: EntityListEmpty(Icons.payments_outlined, 'md_empty_section'.tr),
      columns: [
        AppTableColumn(key: 'course', label: 'md_kind_course'.tr, primary: true, flex: 3, cell: (context, r) => _payTitle(context, r)),
        AppTableColumn.text(
            key: 'amount',
            label: 'md_p7_amount'.tr,
            numeric: true,
            text: (r) => r.amount == null ? '—' : _payMoney(r)),
        AppTableColumn(
          key: 'status',
          label: 'md_p7_status'.tr,
          cell: (context, r) => AppStatusBadge(label: mdPaymentStatus(r.status), tone: mdPaymentTone(r.status), dense: true),
        ),
        AppTableColumn.text(key: 'at', label: 'md_p7_date'.tr, text: (r) => mdDate(r.paidAt ?? r.createdAt)),
      ],
      // a phone row (Stu2Money screen=history): the course, how and when, then the amount with its state at the end
      card: (context, r) => _HistoryRow(
        title: _payTitle(context, r),
        meta: mdDate(r.paidAt ?? r.createdAt),
        value: r.amount == null ? null : _payMoney(r),
        badge: AppStatusBadge(label: mdPaymentStatus(r.status), tone: mdPaymentTone(r.status), dense: true),
      ),
    );

EntityListConfig<SubscriptionRow> studentSubscriptionsList(int studentId) => EntityListConfig<SubscriptionRow>(
      id: 'student_subscriptions',
      title: 'md_sec_subscriptions'.tr,
      rowKind: EntityKind.course,
      load: (q) => _rows<SubscriptionRow>(studentId, 'subscriptions', q),
      idOf: (r) => r.json['id'] as Object? ?? r.hashCode,
      refOf: (r) => r.course?.ref,
      searchable: false,
      savedViews: false,
      plain: true,
      empty: EntityListEmpty(Icons.receipt_long_outlined, 'md_empty_section'.tr),
      columns: [
        AppTableColumn.text(key: 'type', label: 'md_p7_status'.tr, primary: true, flex: 2, text: (r) => mdSubscriptionText(r.type)),
        AppTableColumn(key: 'course', label: 'md_kind_course'.tr, flex: 3, cell: (context, r) => _courseCell(r.course)),
        AppTableColumn.text(key: 'at', label: 'md_p7_date'.tr, text: (r) => mdDateTime(r.occurredAt)),
      ],
      card: (context, r) => _HistoryRow(
        title: Text(r.course?.ref.name ?? mdSubscriptionText(r.type), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
        meta: mdDateTime(r.occurredAt),
        value: r.course == null ? null : mdSubscriptionText(r.type),
      ),
    );

// ── Courses I left ───────────────────────────────────────────────────────────

/// The courses the student left (My courses shows the active ones): the date and the reason on each.
EntityListConfig<EnrollmentRow> studentLeftCoursesList(int studentId) => EntityListConfig<EnrollmentRow>(
      id: 'student_left_courses',
      title: 'sv_courses'.tr,
      rowKind: EntityKind.course,
      load: (q) => _rows<EnrollmentRow>(studentId, 'courses', q),
      idOf: (r) => r.subject.id,
      refOf: (r) => r.subject,
      fixedFilter: const {'state': 'withdrawn'},
      searchable: false,
      empty: EntityListEmpty(Icons.sentiment_satisfied_alt_rounded, 'sv_md_p7_empty_left'.tr),
      columns: [
        AppTableColumn(key: 'course', label: 'md_kind_course'.tr, primary: true, flex: 3, cell: (context, r) => EntityChip(r.subject)),
        AppTableColumn(
          key: 'progress',
          label: 'md_progress'.tr,
          flex: 2,
          cell: (context, r) => EntityProgress(r.enrollment.progress),
        ),
        AppTableColumn.text(key: 'at', label: 'md_p7_date'.tr, text: (r) => mdDate(r.enrollment.withdrawnAt)),
        AppTableColumn.text(
            key: 'reason',
            label: 'md_p7_reason'.tr,
            flex: 2,
            text: (r) => mdReasonLabel(r.enrollment.withdrawalReasonCode)),
      ],
      card: (context, r) => IgnorePointer(child: entityRowFor(context, r)),
    );

// ── Pages ────────────────────────────────────────────────────────────────────

/// A page of two lists under one strip.
class _TwoListsPage extends StatefulWidget {
  const _TwoListsPage({required this.pageKey, required this.title, required this.tabs, required this.builder, this.stats, this.headAction});

  /// The hero's own control (a download).
  final Widget? headAction;

  /// The hero's stat chips, filled by the list once it has loaded (null: none).
  final ValueListenable<List<AppHeroStat>>? stats;

  final String pageKey;
  final String title;
  final List<AppTabItem> tabs;
  final Widget Function(BuildContext context, int tab, int studentId) builder;

  @override
  State<_TwoListsPage> createState() => _TwoListsPageState();
}

class _TwoListsPageState extends State<_TwoListsPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final me = context.select<MyAuthProvider, int?>((a) => a.currentUser?.id);
    return SdArea(area: AppArea.me, child: BasePage(
      key: ValueKey(widget.pageKey),
      appBar: ScreenAppBar(title: widget.title),
      // Stu2Profile screen=grades: the hero, and ONE card riding up over its edge with the switch at its head and the
      // list filling the rest of the window (the list keeps its own scrolling)
      child: SafeArea(
        bottom: false,
        child: me == null
            ? const SizedBox.shrink()
            : _HeroFill(
                hero: ValueListenableBuilder<List<AppHeroStat>>(
                  valueListenable: widget.stats ?? _noStats,
                  builder: (context, stats, _) => AppHero(
                    title: widget.title,
                    subtitle: widget.pageKey.contains('payments') ? 'sd_h_payments_d'.tr : 'sd_h_grades_d'.tr,
                    stats: stats,
                    headAction: widget.headAction,
                  ),
                ),
                body: LayoutBuilder(builder: (context, box) {
                  final side = AppSpace.gutter(box.maxWidth);
                  return Padding(
                    padding: EdgeInsets.fromLTRB(side, 0, side, AppSpace.md),
                    child: AppWidthBox(
                      width: AppWidth.wide,
                      gutters: false,
                      child: AppCard(
                        padding: const EdgeInsets.fromLTRB(0, AppSpace.md, 0, 0),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: AppWidth.form.max * .65),
                                child: AppTabs(
                                  items: widget.tabs,
                                  index: _tab,
                                  onChanged: (i) => setState(() => _tab = i),
                                  expand: true,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpace.sm),
                          Expanded(
                            child: KeyedSubtree(key: ValueKey('${widget.pageKey}.$_tab'), child: widget.builder(context, _tab, me)),
                          ),
                        ]),
                      ),
                    ),
                  );
                }),
              ),
      ),
    ));
  }
}

/// The hero on top and [body] riding up over its lower edge, the body filling the rest of the window (for a body that
/// scrolls on its own, where [SdHeroList] cannot hold it).
class _HeroFill extends StatelessWidget {
  const _HeroFill({required this.hero, required this.body});

  final Widget hero;
  final Widget body;

  @override
  Widget build(BuildContext context) => CustomMultiChildLayout(
        delegate: _HeroFillLayout(AppHeroOverlap.defaultOverlap(context)),
        // the hero inside an AppHeroOverlap of its own, so it keeps the bottom room the card rides up over
        children: [LayoutId(id: 0, child: AppHeroOverlap(hero: hero, body: const SizedBox.shrink())), LayoutId(id: 1, child: body)],
      );
}

class _HeroFillLayout extends MultiChildLayoutDelegate {
  _HeroFillLayout(this.overlap);

  final double overlap;

  @override
  void performLayout(Size size) {
    final hero = layoutChild(0, BoxConstraints(minWidth: size.width, maxWidth: size.width, maxHeight: size.height));
    final top = (hero.height - overlap).clamp(0.0, size.height);
    layoutChild(1, BoxConstraints.tightFor(width: size.width, height: size.height - top));
    positionChild(0, Offset.zero);
    positionChild(1, Offset(0, top));
  }

  @override
  bool shouldRelayout(_HeroFillLayout old) => old.overlap != overlap;
}

/// Grades and certificates.
class StudentGradesPage extends StatefulWidget {
  const StudentGradesPage({super.key});

  @override
  State<StudentGradesPage> createState() => _StudentGradesPageState();
}

class _StudentGradesPageState extends State<StudentGradesPage> {
  final _stats = ValueNotifier<List<AppHeroStat>>(const []);

  @override
  void dispose() {
    _stats.dispose();
    super.dispose();
  }

  /// The grades list, reporting its count and average into the hero's chips once a page has loaded.
  EntityListConfig<GradeRow> _config(int me) {
    final base = studentGradesList(me);
    return EntityListConfig<GradeRow>(
      id: base.id,
      title: base.title,
      rowKind: base.rowKind,
      load: (q) async {
        final p = await base.load(q);
        final pct = [for (final r in p.items) ?r.percentage];
        if (q.search.isEmpty && mounted) {
          _stats.value = [
            AppHeroStat(value: appNumber(p.total), label: 'sp_gr_stat_grades'.tr),
            if (pct.isNotEmpty)
              AppHeroStat(value: '${appNumber(pct.reduce((a, b) => a + b) / pct.length)}%', label: 'sp_gr_stat_avg'.tr),
          ];
        }
        return p;
      },
      idOf: base.idOf,
      refOf: base.refOf,
      columns: base.columns,
      card: base.card,
      empty: base.empty,
      searchHint: base.searchHint,
      sorts: base.sorts,
      plain: true,
      export: base.export,
    );
  }

  @override
  Widget build(BuildContext context) => _TwoListsPage(
        stats: _stats,
        pageKey: 'student_grades',
        title: 'md_p7_grades_certificates'.tr,
        tabs: [AppTabItem('md_p7_sec_grades'.tr), AppTabItem('my_certificates'.tr)],
        builder: (context, tab, me) => tab == 0
            ? EntityListPage<GradeRow>(config: _config(me))
            : const MyCertificatesScreen(embedded: true),
      );
}

/// Payments and subscriptions.
class StudentMoneyPage extends StatefulWidget {
  const StudentMoneyPage({super.key});

  @override
  State<StudentMoneyPage> createState() => _StudentMoneyPageState();
}

class _StudentMoneyPageState extends State<StudentMoneyPage> {
  final _stats = ValueNotifier<List<AppHeroStat>>(const []);
  bool _busy = false;

  @override
  void dispose() {
    _stats.dispose();
    super.dispose();
  }

  /// Every payment as a file (the app's export sheet).
  Future<void> _statement() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final rows = <PaymentRow>[];
      for (var page = 1; page <= 20; page++) {
        final p = await myPayments(EntityListQuery(page: page, size: 100));
        rows.addAll(p.items);
        if (page >= p.pages) break;
      }
      if (!mounted) return;
      final e = entityPaymentExport();
      await showAppExportSheet(
        context,
        bilingualExport(() => AppTableExport(
              id: 'student.payments',
              title: 'md_p7_payments_subscriptions'.tr,
              columns: entityPaymentExport().columns,
              rows: [for (final r in rows) e.row(r)],
            )),
      );
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _TwoListsPage(
        stats: _stats,
        headAction: AppIconButton(
          key: const ValueKey('student_payments.statement'),
          icon: Icons.file_download_outlined,
          tooltip: 'w3_statement'.tr,
          onHero: true,
          onPressed: _busy ? null : _statement,
        ),
        pageKey: 'student_payments',
        title: 'md_p7_payments_subscriptions'.tr,
        tabs: [AppTabItem('md_sec_payments'.tr), AppTabItem('md_sec_subscriptions'.tr), AppTabItem('w3_tab_left'.tr)],
        builder: (context, tab, me) => switch (tab) {
          0 => EntityListPage<PaymentRow>(
              config: studentPaymentsList(onSummary: (s) {
                if (mounted) _stats.value = paymentStats(s);
              }),
            ),
          1 => EntityListPage<SubscriptionRow>(config: studentSubscriptionsList(me)),
          _ => EntityListPage<EnrollmentRow>(config: studentLeftCoursesList(me)),
        },
      );
}
