// lib/features/parent/pay/pa_book_page.dart — "Book for your child" (Pa2Pay `screen=book`, phase 4).
//
//   who      the linked children as cards (avatar · name · grade), one picked
//   which    the subjects of the child's grade (GET /edu/catalog for the child's curriculum country, or the platform
//            default when the child row does not say), one picked
//   offer    for the picked subject: GET /booking/options?subject_id=&grade_id= — remote / in person, group and فردي
//            prices ("from") in the server's currency; nothing is shown that the server did not send
//   next     the booking flow (openBookFlow) for the picked child: every booking call carries `student_id`, the
//            server checks the link (403 child_not_linked) and the booking is the child's; the parent pays by card
//            or bank transfer (owner 2026-11-27).
//   packages the courses of that subject and grade sold by a teacher's package (D-2967): each opens its packages for
//            the picked child (PaCoursePackagesPage); with the platform booking switched off (`booking`) this is the
//            only way, and the platform's offer and prices are never asked for.
// Kill switch `booking` hides the platform's flow; `packages` hides the teachers' packages; the entry stays while either
// is on (paBookEntryOn).
library;

import 'package:flutter_education_app/core/money_text.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/edu/edu_catalog.dart';
import 'package:flutter_education_app/core/edu/edu_countries.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/booking/booking_flow_page.dart' show openBookFlow;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import '../pa_kit.dart';
import '../parent_pulse_widgets.dart' show parentSubjectIcon;
import 'pa_package_card.dart' show paPackagePrice;
import 'pa_packages_api.dart';
import 'pa_packages_page.dart' show PaCoursePackagesPage;
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show packagesOff;
import '../parent_link_providers.dart';
import 'package:flutter_education_app/core/plural.dart';

bool paBookingOn() => !AppConfig.disableList.contains('booking');

/// The parent's «احجز لطفلك» entry: open while either way to book is on. With `booking` off it still leads to the
/// teachers' packages (and only those, D-2946); hidden only when both `booking` and `packages` are off.
bool paBookEntryOn() => paBookingOn() || !packagesOff();

class ParentBookPage extends StatefulWidget {
  const ParentBookPage({super.key, this.childId, this.api});

  /// The child picked when the page opens (a child's page "Book a subject").
  final int? childId;
  final ApiClient? api;

  @override
  State<ParentBookPage> createState() => _ParentBookPageState();
}

class _ParentBookPageState extends State<ParentBookPage> {
  late final ApiClient _api = widget.api ?? ApiClient();
  ParentLinkProvider? _own;
  int? _child;
  int? _subject;
  EduCountryCatalog? _catalog;
  String? _catalogFor;
  Map<String, dynamic>? _options;
  bool _optionsLoading = false;

  /// What each subject card says, per child and grade (GET /booking/subjects): null while loading or not sent.
  Map<int, PaBookSubject>? _facts;
  String? _factsFor;

  /// The courses of the picked subject sold by a teacher's package (null while loading or not asked).
  List<PaPackageCourse>? _pkgCourses;
  String? _pkgFor;

  Future<void> _loadPackageCourses(int subjectId, int? gradeId) async {
    if (packagesOff()) return;
    final key = '$subjectId/$gradeId';
    if (key == _pkgFor) return;
    _pkgFor = key;
    setState(() => _pkgCourses = null);
    try {
      final r = await PaPackagesApi(_api).packageCourses(gradeId: gradeId, subjectId: subjectId);
      if (mounted && _pkgFor == key) setState(() => _pkgCourses = r);
    } catch (_) {
      if (mounted && _pkgFor == key) setState(() => _pkgCourses = const []);
    }
  }

  Future<void> _loadFacts(int childId, int gradeId) async {
    if (!paBookingOn()) return;
    final key = '$childId/$gradeId';
    if (key == _factsFor) return;
    _factsFor = key;
    _facts = null;
    try {
      final r = await _api.get('/api/v1/booking/subjects', queryParams: {'grade_id': gradeId, 'student_id': childId});
      if (mounted && _factsFor == key) setState(() => _facts = PaBookSubject.listOf(r));
    } catch (_) {
      // the cards stay with their names only
    }
  }

  @override
  void initState() {
    super.initState();
    _child = widget.childId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        context.read<ParentLinkProvider>().ensureLoaded();
      } on ProviderNotFoundException {
        setState(() => _own = ParentLinkProvider()..loadAll());
      }
    });
  }

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  Future<void> _loadCatalog(String? country) async {
    final code = country ?? pickEduCountry(await EduCountries.load(), null)?.code;
    if (code == null || code == _catalogFor) return;
    _catalogFor = code;
    final cat = await EduCatalog.instance.load(code);
    if (mounted) setState(() => _catalog = cat);
  }

  Future<void> _book({required int childId, required String childName, required int gradeId, required String grade}) async {
    final s = _catalog?.subjects.where((x) => x.id == _subject).firstOrNull;
    if (s == null) return;
    await openBookFlow(
      context,
      subjectId: s.id,
      gradeId: gradeId,
      subjectTitle: s.name,
      gradeTitle: grade.isEmpty ? null : grade,
      subjectKey: s.key,
      studentId: childId,
      childName: childName,
    );
  }

  Future<void> _loadOptions(int subjectId, int? gradeId) async {
    _loadPackageCourses(subjectId, gradeId);
    if (!paBookingOn()) return;
    setState(() {
      _options = null;
      _optionsLoading = true;
    });
    try {
      final r = await _api.get('/api/v1/booking/options',
          queryParams: {'subject_id': subjectId, 'grade_id': ?gradeId, 'student_id': ?_child});
      if (mounted && _subject == subjectId) setState(() => _options = r is Map ? Map<String, dynamic>.from(r) : null);
    } catch (_) {
      // no offer for this subject: the card says so
    } finally {
      if (mounted) setState(() => _optionsLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final own = _own;
    if (own != null) return ChangeNotifierProvider.value(value: own, child: Builder(builder: _build));
    return _build(context);
  }

  Widget _build(BuildContext context) {
    ParentLinkProvider? p;
    try {
      p = context.watch<ParentLinkProvider>();
    } on ProviderNotFoundException {
      p = null;
    }
    final kids = [for (final ch in p?.children ?? const <Map<String, dynamic>>[]) if (ch['id'] is num) ch];
    _child ??= kids.isEmpty ? null : (kids.first['id'] as num).toInt();
    final row = kids.where((k) => (k['id'] as num).toInt() == _child).firstOrNull;
    final gradeId = (row?['grade_id'] as num?)?.toInt();
    if (row != null) _loadCatalog(row['curriculum_country_code'] as String? ?? row['country_code'] as String?);
    if (row != null && gradeId != null) _loadFacts(_child!, gradeId);
    final subjects = _catalog == null ? null : (gradeId == null ? _catalog!.subjects : _catalog!.subjectsOf(gradeId));
    final grade = '${row?['grade_name'] ?? ''}';
    final c = context.colors;

    final hero = PaHero(kicker: 'pa_book_for_child'.tr, title: 'pa_book_title'.tr, subtitle: 'pa_book_sub'.tr);
    final who = AppCard(
      title: 'pa_book_who'.tr,
      child: kids.isEmpty
          ? (p == null || !p.loadedOnce ? const AppListSkeleton(items: 1, padding: EdgeInsets.zero) : Text('pl_no_children'.tr))
          : _picks(context, phone: 3, children: [
              for (final k in kids)
                _PickCard(
                  key: ValueKey('pa.book.kid.${k['id']}'),
                  selected: (k['id'] as num).toInt() == _child,
                  tone: paKidTone(context, (k['id'] as num).toInt()),
                  centre: true,
                  onTap: () => setState(() {
                    _child = (k['id'] as num).toInt();
                    _subject = null;
                    _options = null;
                    _pkgCourses = null;
                    _pkgFor = null;
                  }),
                  child: Column(children: [
                    PaKidAvatar(id: (k['id'] as num).toInt(), name: '${k['name']}', size: paWide(context) ? AppSpace.xxxl : AppTouch.min),
                    const SizedBox(height: AppSpace.xs),
                    Text('${k['name']}', textAlign: TextAlign.center, maxLines: 2, style: AppType.tileTitle(context)),
                    if ('${k['grade_name'] ?? ''}'.isNotEmpty)
                      Text('${k['grade_name']}', textAlign: TextAlign.center, maxLines: 2, style: AppType.meta(context)),
                  ]),
                ),
            ]),
    );
    final which = row == null
        ? null
        : AppCard(
            title: 'pa_book_which'.tr,
            action: grade.isEmpty ? null : PaCardHint(paFmt('pa_book_grade_subjects', {'grade': grade})),
            child: subjects == null
                ? const AppListSkeleton(items: 2, padding: EdgeInsets.zero)
                : subjects.isEmpty
                    ? Text('pa_book_no_subjects'.tr, style: AppType.body(context))
                    : _picks(context, phone: 2, children: [
                        for (final s in subjects)
                          _PickCard(
                            key: ValueKey('pa.book.subject.${s.id}'),
                            selected: s.id == _subject,
                            onTap: _facts?[s.id]?.taken == true ? null : () {
                              setState(() => _subject = s.id);
                              _loadOptions(s.id, gradeId);
                            },
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              paIconBox(parentSubjectIcon(s.name), tone: subjectColors(context, s.key).tone),
                              const SizedBox(height: AppSpace.xs),
                              Text(s.name, maxLines: 2, style: AppType.tileTitle(context)),
                              if (_facts case final Map<int, PaBookSubject> f) ..._subjectFacts(context, f[s.id]),
                            ]),
                          ),
                      ]),
          );
    final subject = _catalog?.subjects.where((x) => x.id == _subject).firstOrNull;
    // a subject only teachers' packages teach: its price and the way on are the packages', never the platform's offer
    final fact = _facts?[_subject];
    final byPackage = !packagesOff() && (fact?.packagesOnly ?? false);
    final sold = _pkgCourses ?? const <PaPackageCourse>[];
    final factPrice = fact?.fromPrice;
    final from = !byPackage
        ? _fromPrice(_options)
        : factPrice == null
            ? null
            : paFmt('pa_from_price', {'p': moneyLabel(factPrice.round(), fact!.currency)});
    // Pa2Pay `.sum`: the picked child, the subject, "starts from", the offer, then the way on
    final summary = AppCard(
      title: 'pa2_book_summary'.tr,
      child: PaStack(gap: AppSpace.sm, children: [
        if (row != null)
          Container(
            padding: const EdgeInsets.all(AppSpace.xs),
            decoration: BoxDecoration(color: c.kit.well, borderRadius: BorderRadius.circular(AppRadius.tile)),
            child: Row(children: [
              PaKidAvatar(id: _child!, name: '${row['name']}', size: AppDashSize.glyph),
              const SizedBox(width: AppSpace.xs),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${row['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
                  if (grade.isNotEmpty) Text(grade, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                ]),
              ),
            ]),
          ),
        if (subject == null)
          Text('pa2_book_pick'.tr, style: AppType.meta(context).copyWith(color: c.textMedium))
        else ...[
          _SumRow(label: 'pa2_book_subject'.tr, value: subject.name),
          if (from != null) _SumRow(label: 'pa2_book_from'.tr, value: from, strong: true),
          if (byPackage)
            Text((sold.length == 1 ? 'pa_book_by_package' : 'pa_book_by_packages').tr, style: AppType.body(context))
          else if (_optionsLoading)
            const AppListSkeleton(items: 1, padding: EdgeInsets.zero)
          else
            _offer(context, _options),
        ],
        // several courses: the list beside / above is the way on, each opens its own packages
        if (!byPackage || sold.length == 1) AppButton.primary(
          key: const ValueKey('pa.book.next'),
          label: (byPackage ? 'pa_book_pick_package' : 'pa_book_next').tr,
          expand: true,
          onPressed: byPackage
              ? () => _openPackages(sold.single, '${row?['name'] ?? ''}')
              : row == null || gradeId == null || _subject == null || _options == null
              ? null
              : () => _book(childId: _child!, childName: '${row['name'] ?? ''}', gradeId: gradeId, grade: grade),
        ),
        Text('ow_pa_book_note'.tr, style: AppType.meta(context).copyWith(color: c.textMedium)),
      ]),
    );
    final packages = row == null || subject == null || packagesOff() ? null : _packagesCard(context, row);
    final platform = paBookingOn();
    final main = PaStack(children: [who, ?which, if (!platform || paWide(context)) ?packages]);
    return BasePage(
      appBar: ScreenAppBar(title: 'pa_book_for_child'.tr, actions: paBarTools(context)),
      child: Column(children: [
        PaSwitcherBand(showAll: false, selectedId: _child, onSelect: (id) => setState(() {
              _child = id;
              _subject = null;
              _options = null;
              _pkgCourses = null;
              _pkgFor = null;
            })),
        Expanded(
          child: PaHeroPage(
            hero: hero,
            // a wide screen: the choices at the start, the summary at the end (Pa2Pay `.two`); a phone stacks them
            body: !platform
                ? main
                : paWide(context)
                    ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(child: main),
                        const SizedBox(width: AppSpace.md),
                        SizedBox(width: AppWidth.form.max * .6, child: summary),
                      ])
                    : PaStack(children: [main, ?packages, summary]),
          ),
        ),
      ]),
    );
  }

  Future<void> _openPackages(PaPackageCourse c, String childName) => paPush<void>(
      context, PaCoursePackagesPage(courseId: c.id, courseName: c.name, childId: _child!, childName: childName));

  /// The subject's courses sold by a teacher's package: each opens its packages for the picked child.
  Widget? _packagesCard(BuildContext context, Map<String, dynamic> row) {
    final list = _pkgCourses;
    if (list != null && list.isEmpty && paBookingOn()) return null; // the platform's offer is the way for this subject
    final childName = '${row['name'] ?? ''}';
    return AppCard(
      key: const ValueKey('pkp.book.packages'),
      title: 'pkp_book_packages'.tr,
      action: PaCardHint('pkp_book_packages_hint'.tr),
      child: list == null
          ? const AppListSkeleton(items: 1, padding: EdgeInsets.zero)
          : list.isEmpty
              ? Text('pkp_book_no_courses'.tr, style: AppType.body(context))
              : PaStack(gap: AppSpace.xs, children: [
                  for (final c in list)
                    AppTile(
                      key: ValueKey('pkp.book.course.${c.id}'),
                      leading: AppAvatar(name: c.teacherName.isEmpty ? '?' : c.teacherName, url: c.teacherAvatar, size: AppDashSize.avatarSm),
                      title: c.name,
                      subtitle: [
                        if (c.teacherName.isNotEmpty) c.teacherName,
                        if (c.fromPrice case final double p when p > 0) paFmt('pkp_from', {'p': paPackagePrice(p, c.currency)}),
                      ].join(' · '),
                      trailing: const Icon(Icons.chevron_right_rounded, size: AppIconSize.md),
                      onTap: () => _openPackages(c, childName),
                    ),
                ]),
    );
  }

  /// The teachers of a subject's card and its tag: "from 450 EGP", "enrolled", or no teacher now.
  List<Widget> _subjectFacts(BuildContext context, PaBookSubject? f) {
    final String tag;
    if (f?.taken == true) {
      tag = 'w3_book_taken'.tr;
    } else if (f == null || f.teachers == 0) {
      tag = 'w3_book_none'.tr;
    } else if (f.fromPrice case final num p) {
      tag = paFmt('pa_from_price', {'p': moneyLabel(p.round(), f.currency)});
    } else if (f.packages > 0) {
      tag = 'pa_book_free'.tr; // every open package is free
    } else {
      tag = '';
    }
    final open = f != null && !f.taken && f.teachers > 0;
    return [
      if (f != null && f.teachers > 0)
        Text(
          countText(f.teachers, ar1: 'معلم واحد', ar2: 'معلمين', arFew: '{n} معلمين', arMany: '{n} معلم', en1: '1 teacher', en: '{n} teachers'),
          style: AppType.meta(context),
        ),
      if (tag.isNotEmpty) ...[
        const SizedBox(height: AppSpace.xs),
        AppStatusBadge(label: tag, tone: open ? AppTone.success : AppTone.neutral, dense: true),
      ],
    ];
  }

  /// Three equal cards in a row ([phone] on a phone; one fewer on large text).
  Widget _picks(BuildContext context, {required int phone, required List<Widget> children}) {
    final wide = paWide(context);
    final big = MediaQuery.textScalerOf(context).scale(1) > 1.2 || MediaQuery.sizeOf(context).width < 360;
    return PaGrid(columns: wide ? 3 : (big ? 1 : phone), gap: AppSpace.xs, children: children);
  }

  /// The lowest price of the offer ("from ..."), or null when the server sent none.
  String? _fromPrice(Map<String, dynamic>? o) {
    if (o == null) return null;
    final modes = [for (final m in (o['modes'] as List? ?? const [])) if (m is Map && m['available'] == true) '${m['key']}'];
    final vals = <num>[
      for (final k in (o['kinds'] as List? ?? const []))
        if (k is Map && k['available'] == true)
          for (final m in modes)
            if ((k['prices'] as Map?)?[m] is num) (k['prices'] as Map)[m] as num,
    ];
    if (vals.isEmpty) return null;
    final min = vals.reduce((a, b) => a < b ? a : b);
    return paFmt('pa_from_price', {'p': moneyLabel(min.round(), '${o['currency'] ?? ''}')});
  }

  Widget _offer(BuildContext context, Map<String, dynamic>? o) {
    if (o == null) return Text('pa_book_no_offer'.tr, style: AppType.body(context));
    final currency = '${o['currency'] ?? ''}';
    final kinds = [for (final k in (o['kinds'] as List? ?? const [])) if (k is Map && k['available'] == true) k];
    final modes = [for (final m in (o['modes'] as List? ?? const [])) if (m is Map && m['available'] == true) '${m['key']}'];
    String price(Map k) {
      final prices = (k['prices'] as Map?) ?? const {};
      final vals = [for (final m in modes) if (prices[m] is num) prices[m] as num];
      if (vals.isEmpty) return '—';
      final min = vals.reduce((a, b) => a < b ? a : b);
      return paFmt('pa_from_price', {'p': moneyLabel(min.round(), currency)});
    }

    return PaStack(gap: AppSpace.sm, children: [
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final m in modes) AppStatusBadge(label: m == 'remote' ? 'pa_remote'.tr : 'pa_in_person'.tr, tone: AppTone.info),
      ]),
      for (final k in kinds)
        AppTile(
          icon: k['key'] == 'group' ? Icons.groups_outlined : Icons.person_outline_rounded,
          title: k['key'] == 'group' ? 'pa_kind_group'.tr : 'pa_kind_individual'.tr,
          subtitle: k['key'] == 'group'
              ? paFmt('pa_group_size', {'a': appDigits('${(o['group_size'] as Map?)?['min'] ?? 5}'), 'b': appDigits('${(o['group_size'] as Map?)?['max'] ?? 10}')})
              : null,
          trailing: AppStatusBadge(label: price(k), tone: AppTone.success),
        ),
    ]);
  }
}

/// A subject's card facts (GET /booking/subjects); a subject the answer does not list has no teacher now.
class PaBookSubject {
  const PaBookSubject({this.taken = false, this.teachers = 0, this.fromPrice, this.currency = '', this.platformTeachers, this.packages = 0});

  final bool taken;
  final int teachers;
  final num? fromPrice;
  final String currency;

  /// Teachers of the platform's own flow alone (null: an older server, which counted only those), and the open
  /// packages of the teachers' own courses.
  final int? platformTeachers;
  final int packages;

  /// Taught now only through teachers' packages: the platform's offer and prices have nobody behind them.
  bool get packagesOnly => packages > 0 && platformTeachers == 0;

  static Map<int, PaBookSubject>? listOf(Object? r) {
    if (r is! Map || r['items'] is! List) return null;
    return {
      for (final x in r['items'] as List)
        if (x is Map && x['subject_id'] is num)
          (x['subject_id'] as num).toInt(): PaBookSubject(
            taken: x['taken'] == true,
            teachers: (x['teachers'] as num?)?.toInt() ?? 0,
            fromPrice: x['from_price'] as num?,
            currency: '${x['currency'] ?? ''}',
            platformTeachers: (x['platform_teachers'] as num?)?.toInt(),
            packages: (x['packages'] as num?)?.toInt() ?? 0,
          ),
    };
  }
}

/// A selectable card (a child, a subject) with the check at its top corner.
class _PickCard extends StatelessWidget {
  const _PickCard({super.key, required this.selected, required this.onTap, required this.child, this.tone, this.centre = false});

  final bool selected;

  /// A child's card centres its avatar and name; a subject's starts at the start.
  final bool centre;

  /// A child's own colour for the outline (null = the page's accent).
  final KitTone? tone;

  /// Null: shown faded, cannot be picked.
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final edge = tone?.color ?? set.a;
    return Opacity(
      opacity: onTap == null ? .6 : 1,
      child: Semantics(
      button: true,
      enabled: onTap != null,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.tile),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            gradient: selected ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tone?.tint ?? set.tint, c.cardBg]) : null,
            color: selected ? null : c.cardBg,
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: selected ? edge : c.kit.line, width: selected ? AppBorder.focus : AppBorder.strong),
          ),
          child: Stack(children: [
            Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpace.sm, horizontal: centre ? AppSpace.xxs : AppSpace.sm),
              child: Align(alignment: centre ? Alignment.topCenter : AlignmentDirectional.topStart, child: child),
            ),
            PositionedDirectional(
              top: AppSpace.xs,
              end: AppSpace.xs,
              child: Icon(selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  size: AppIconSize.md, color: selected ? edge : c.kit.line),
            ),
          ]),
        ),
      )),
    );
  }
}

/// One label / value line of the booking summary.
class _SumRow extends StatelessWidget {
  const _SumRow({required this.label, required this.value, this.strong = false});

  final String label, value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Expanded(child: Text(label, style: AppType.meta(context))),
      const SizedBox(width: AppSpace.xs),
      Flexible(
        child: Text(value,
            textAlign: TextAlign.end, style: strong ? AppType.tileTitle(context) : AppType.row(context)),
      ),
    ]);
  }
}
