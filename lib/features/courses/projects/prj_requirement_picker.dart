// lib/features/courses/projects/prj_requirement_picker.dart — step 2 of the project editor: «ما يجب إنجازه أولًا».
// The teacher picks from THIS course only (the server checks the same, 422 `invalid_requirement`):
//
//   exams      GET /api/v1/courses/{cid}/exam-links           (staff: every published engine exam of the course;
//                                                              `exam_id` is the engine id the requirement stores)
//   lessons    GET /api/v1/courses/{cid}/sessions?skip&limit  (paged by 100, in the course's order)
//   materials  GET /api/v1/sessions/{sid}/materials           (a lesson first, then one of its materials)
//
// [PrjReqEdit] is the editor's line (the kind, the picked id, «كل ما قبله أيضًا» and a sentence to show before the
// server names it); [PrjRequirementList] draws the lines from plain values; [showPrjRequirementSheet] is the picker.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMapList, asStr, t;

import 'prj_models.dart';
import 'prj_texts.dart';

// ── what can be picked ───────────────────────────────────────────────────────

/// An exam, a lesson or a material of the course.
class PrjPickItem {
  const PrjPickItem({required this.id, required this.title, this.order = 0, this.meta = ''});
  final int id;
  final String title;
  final int order;

  /// A short second line (the lesson's kind, the material's type).
  final String meta;
}

/// Where the pickers read the course's content from (a fake in tests).
abstract class PrjContentSource {
  Future<List<PrjPickItem>> exams(int courseId);
  Future<List<PrjPickItem>> sessions(int courseId);
  Future<List<PrjPickItem>> materials(int sessionId);
}

class RemotePrjContentSource implements PrjContentSource {
  RemotePrjContentSource([ApiClient? api]) : _api = api ?? ApiClient();
  final ApiClient _api;

  List<Map<String, dynamic>> _items(dynamic body) => asMapList(body is Map ? body['items'] : body);

  @override
  Future<List<PrjPickItem>> exams(int courseId) async {
    final seen = <int>{};
    return [
      for (final j in _items(await _api.get('/api/v1/courses/$courseId/exam-links')))
        if (asInt(j['exam_id']) > 0 && seen.add(asInt(j['exam_id'])))
          PrjPickItem(id: asInt(j['exam_id']), title: asStr(j['title']).trim()),
    ];
  }

  @override
  Future<List<PrjPickItem>> sessions(int courseId) async {
    const page = 100;
    final all = <PrjPickItem>[];
    for (var skip = 0;; skip += page) {
      final got = _items(await _api.get('/api/v1/courses/$courseId/sessions', queryParams: {'skip': skip, 'limit': page}));
      for (final s in got) {
        all.add(PrjPickItem(
          id: asInt(s['id']),
          title: asStr(s['name']).trim(),
          order: asInt(s['order']),
          meta: s['type'] == 'live' ? t('جلسة مباشرة', 'Live session') : '',
        ));
      }
      if (got.length < page) break;
    }
    all.sort((a, b) => a.order != b.order ? a.order.compareTo(b.order) : a.id.compareTo(b.id));
    return all;
  }

  @override
  Future<List<PrjPickItem>> materials(int sessionId) async => [
        for (final m in _items(await _api.get('/api/v1/sessions/$sessionId/materials')))
          PrjPickItem(id: asInt(m['id']), title: asStr(m['name']).trim(), meta: prjMaterialTypeLabel(asStr(m['type']))),
      ];
}

/// The tests' source: answers what the test sets, records `name(arg)` in [calls].
class FakePrjContentSource implements PrjContentSource {
  FakePrjContentSource({this.examItems = const [], this.sessionItems = const [], this.materialItems = const {}, this.error});
  List<PrjPickItem> examItems;
  List<PrjPickItem> sessionItems;
  Map<int, List<PrjPickItem>> materialItems;
  Object? error;
  final calls = <String>[];

  Future<List<PrjPickItem>> _go(String call, List<PrjPickItem> answer) async {
    calls.add(call);
    if (error != null) throw error!;
    return answer;
  }

  @override
  Future<List<PrjPickItem>> exams(int courseId) => _go('exams($courseId)', examItems);
  @override
  Future<List<PrjPickItem>> sessions(int courseId) => _go('sessions($courseId)', sessionItems);
  @override
  Future<List<PrjPickItem>> materials(int sessionId) => _go('materials($sessionId)', materialItems[sessionId] ?? const []);
}

String prjMaterialTypeLabel(String type) => switch (type) {
      'video' || 'recorded' => t('فيديو', 'Video'),
      'pdf' || 'file' || 'document' => t('ملف', 'File'),
      'link' => t('رابط', 'Link'),
      'audio' => t('صوت', 'Audio'),
      'image' => t('صورة', 'Image'),
      _ => '',
    };

// ── the editor's line ────────────────────────────────────────────────────────

/// One requirement in the editor. [title] is the picked thing's name (empty for a line read from the server, which
/// names it in [labelAr] / [labelEn] already).
class PrjReqEdit {
  const PrjReqEdit({required this.kind, required this.refId, this.through = true, this.title = '', this.labelAr = '', this.labelEn = ''});

  final PrjRequirementKind kind;
  final int refId;

  /// Lessons only: every lesson up to and including this one.
  final bool through;
  final String title;
  final String labelAr;
  final String labelEn;

  bool get isSession => kind == PrjRequirementKind.sessionCompleted;

  /// What the line reads: built from [title] when the editor picked it, else the server's label.
  String get sentence {
    if (title.isNotEmpty) return prjRequirementSentence(kind, title, through: through);
    final s = t(labelAr, labelEn);
    return s.isNotEmpty ? s : t(labelEn, labelAr);
  }

  PrjReqEdit withThrough(bool v) => PrjReqEdit(kind: kind, refId: refId, through: v, title: title, labelAr: labelAr, labelEn: labelEn);

  /// The create / PUT line (`through` only means something for a lesson).
  PrjRequirement toRequirement() => PrjRequirement(kind: kind, refId: refId, through: isSession && through);

  static PrjReqEdit? fromRequirement(PrjRequirement r) {
    if (r.kind == PrjRequirementKind.opensAt || r.refId == null) return null;
    return PrjReqEdit(kind: r.kind, refId: r.refId!, through: r.through, labelAr: r.labelAr, labelEn: r.labelEn);
  }
}

/// «اجتز اختبار «الوحدة الأولى»».
String prjRequirementSentence(PrjRequirementKind kind, String title, {bool through = true}) => switch (kind) {
      PrjRequirementKind.examFinished => t('أنهِ اختبار «$title»', 'Finish the exam “$title”'),
      PrjRequirementKind.examPassed => t('اجتز اختبار «$title»', 'Pass the exam “$title”'),
      PrjRequirementKind.sessionCompleted =>
        through ? t('أنهِ الدروس حتى «$title»', 'Finish the lessons up to “$title”') : t('أنهِ درس «$title»', 'Finish the lesson “$title”'),
      PrjRequirementKind.materialCompleted => t('أكمل «$title»', 'Complete “$title”'),
      PrjRequirementKind.opensAt => title,
    };

IconData prjRequirementIcon(PrjRequirementKind k) => switch (k) {
      PrjRequirementKind.examFinished => Icons.assignment_turned_in_outlined,
      PrjRequirementKind.examPassed => Icons.verified_outlined,
      PrjRequirementKind.sessionCompleted => Icons.menu_book_outlined,
      PrjRequirementKind.materialCompleted => Icons.play_circle_outline_rounded,
      PrjRequirementKind.opensAt => Icons.event_outlined,
    };

/// The four kinds the teacher can pick (the opening time is its own field).
const kPrjPickableKinds = <PrjRequirementKind>[
  PrjRequirementKind.examPassed,
  PrjRequirementKind.examFinished,
  PrjRequirementKind.sessionCompleted,
  PrjRequirementKind.materialCompleted,
];

// ── the list ─────────────────────────────────────────────────────────────────

/// The chosen lines from plain values: icon, sentence, kind, «كل ما قبله أيضًا» for a lesson, remove. ALL must be met.
class PrjRequirementList extends StatelessWidget {
  const PrjRequirementList({super.key, required this.items, required this.onAdd, required this.onRemove, required this.onThrough, this.enabled = true});

  final List<PrjReqEdit> items;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;
  final void Function(int index, bool through) onThrough;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (items.isEmpty)
        AppCard(
          variant: AppCardVariant.flat,
          child: Row(children: [
            Icon(Icons.lock_open_rounded, size: AppIconSize.md, color: c.textMedium),
            AppSpace.gapSm,
            Expanded(
              child: Text(t('بدون متطلبات: المشروع ينفتح لكل طلاب الدورة أول ما ينتشر', 'No requirements: the project opens to every student of the course when published'),
                  style: AppType.body(context).copyWith(color: c.textMedium)),
            ),
          ]),
        )
      else ...[
        Text(t('يجب أن يُنجز الطالب كل ما يلي', 'The student must complete ALL of these'), style: AppType.meta(context)),
        AppSpace.gapXs,
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) AppSpace.gapXs,
          _ReqRow(item: items[i], index: i, enabled: enabled, onRemove: () => onRemove(i), onThrough: (v) => onThrough(i, v)),
        ],
      ],
      AppSpace.gapSm,
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: AppButton.tonal(
          key: const ValueKey('prj.req.add'),
          label: t('أضف متطلبًا', 'Add a requirement'),
          icon: Icons.add_rounded,
          onPressed: enabled ? onAdd : null,
        ),
      ),
    ]);
  }
}

class _ReqRow extends StatelessWidget {
  const _ReqRow({required this.item, required this.index, required this.enabled, required this.onRemove, required this.onThrough});
  final PrjReqEdit item;
  final int index;
  final bool enabled;
  final VoidCallback onRemove;
  final ValueChanged<bool> onThrough;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      key: ValueKey('prj.req.$index'),
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.md, AppSpace.xs, AppSpace.xxs, AppSpace.xs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: AppTouch.min - AppSpace.xs,
            height: AppTouch.min - AppSpace.xs,
            decoration: BoxDecoration(color: c.primaryWash, borderRadius: AppRadius.chipAll),
            child: Icon(prjRequirementIcon(item.kind), size: AppIconSize.md, color: c.primary),
          ),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.sentence, style: AppType.row(context), maxLines: 3, overflow: TextOverflow.ellipsis),
              Text(prjRequirementKindLabel(item.kind), style: AppType.meta(context)),
            ]),
          ),
          AppIconButton(
            key: ValueKey('prj.req.$index.remove'),
            icon: Icons.close_rounded,
            tooltip: t('احذف المتطلب', 'Remove the requirement'),
            danger: true,
            onPressed: enabled ? onRemove : null,
          ),
        ]),
        if (item.isSession)
          AppSwitchTile(
            key: ValueKey('prj.req.$index.through'),
            dense: true,
            title: t('وكل الدروس قبله', 'And every lesson before it'),
            subtitle: t('بين دروس الطالب نفسه بس', 'Among the student\'s own lessons only'),
            value: item.through,
            onChanged: enabled ? onThrough : null,
          ),
      ]),
    );
  }
}

// ── the picker ───────────────────────────────────────────────────────────────

/// Opens the picker; the chosen line, or null. [taken] = the lines already chosen (shown ticked, not offered twice).
Future<PrjReqEdit?> showPrjRequirementSheet(BuildContext context,
        {required int courseId, required PrjContentSource source, List<PrjReqEdit> taken = const []}) =>
    showAppSheet<PrjReqEdit>(context, (_) => PrjRequirementSheet(courseId: courseId, source: source, taken: taken));

class PrjRequirementSheet extends StatefulWidget {
  const PrjRequirementSheet({super.key, required this.courseId, required this.source, this.taken = const [], this.onPicked});
  final int courseId;
  final PrjContentSource source;
  final List<PrjReqEdit> taken;

  /// Tests; the sheet pops the line otherwise.
  final ValueChanged<PrjReqEdit>? onPicked;

  @override
  State<PrjRequirementSheet> createState() => _PrjRequirementSheetState();
}

class _PrjRequirementSheetState extends State<PrjRequirementSheet> {
  int _kind = 0;
  bool _through = true;
  PrjPickItem? _session; // materials: the lesson they are under
  Future<List<PrjPickItem>>? _load;

  PrjRequirementKind get kind => kPrjPickableKinds[_kind];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    final k = kind;
    _load = switch (k) {
      PrjRequirementKind.examPassed || PrjRequirementKind.examFinished => widget.source.exams(widget.courseId),
      PrjRequirementKind.materialCompleted when _session != null => widget.source.materials(_session!.id),
      _ => widget.source.sessions(widget.courseId),
    };
  }

  bool _isTaken(PrjPickItem i) => widget.taken.any((r) => r.kind == kind && r.refId == i.id);

  void _pick(PrjPickItem i) {
    if (kind == PrjRequirementKind.materialCompleted && _session == null) {
      setState(() {
        _session = i;
        _reload();
      });
      return;
    }
    final line = PrjReqEdit(kind: kind, refId: i.id, through: _through, title: i.title.isEmpty ? '#${i.id}' : i.title);
    if (widget.onPicked != null) {
      widget.onPicked!(line);
    } else {
      Navigator.of(context).pop(line);
    }
  }

  String get _listTitle => switch (kind) {
        PrjRequirementKind.examPassed || PrjRequirementKind.examFinished => t('اختبارات الدورة المنشورة', 'The course\'s published exams'),
        PrjRequirementKind.materialCompleted when _session != null => t('مواد «${_session!.title}»', 'Materials of “${_session!.title}”'),
        PrjRequirementKind.materialCompleted => t('اختر الدرس أول', 'Pick the lesson first'),
        _ => t('دروس الدورة', 'The course\'s lessons'),
      };

  String get _emptyText => switch (kind) {
        PrjRequirementKind.examPassed || PrjRequirementKind.examFinished =>
          t('للحين ما فيه اختبارات منشورة في هذي الدورة', 'This course has no published exams yet'),
        PrjRequirementKind.materialCompleted when _session != null => t('ما فيه مواد في هذا الدرس', 'This lesson has no materials'),
        _ => t('للحين ما فيه دروس في هذي الدورة', 'This course has no lessons yet'),
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppSheetContent(
      title: t('متطلب جديد', 'New requirement'),
      icon: Icons.rule_rounded,
      subtitle: t('من محتوى هذي الدورة بس', 'From this course\'s content only'),
      children: [
        AppTabs(
          items: [for (final k in kPrjPickableKinds) AppTabItem(prjRequirementKindLabel(k), icon: prjRequirementIcon(k))],
          index: _kind,
          onChanged: (i) => setState(() {
            _kind = i;
            _session = null;
            _reload();
          }),
        ),
        AppSpace.gapMd,
        if (kind == PrjRequirementKind.sessionCompleted) ...[
          AppSwitchTile(
            key: const ValueKey('prj.req.sheet.through'),
            title: t('وكل الدروس قبله', 'And every lesson before it'),
            subtitle: t('الدرس المختار وما قبله بترتيب الدورة', 'The chosen lesson and those before it, in course order'),
            value: _through,
            onChanged: (v) => setState(() => _through = v),
          ),
          AppSpace.gapXs,
        ],
        if (_session != null && kind == PrjRequirementKind.materialCompleted) ...[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.ghost(
              label: t('درس آخر', 'Another lesson'),
              icon: Icons.arrow_back_rounded,
              onPressed: () => setState(() {
                _session = null;
                _reload();
              }),
            ),
          ),
          AppSpace.gapXs,
        ],
        Text(_listTitle, style: AppType.label(context).copyWith(color: c.textMedium)),
        AppSpace.gapXs,
        FutureBuilder<List<PrjPickItem>>(
          key: ValueKey('$_kind/${_session?.id}'),
          future: _load,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const AppListSkeleton(items: 3, withAvatar: false);
            if (snap.hasError) {
              return AppErrorState(
                compact: true,
                message: snap.error is ApiException ? prjErrorMessage(snap.error as ApiException) : null,
                onRetry: () => setState(_reload),
              );
            }
            final items = snap.data ?? const [];
            if (items.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
                child: Text(_emptyText, style: AppType.body(context).copyWith(color: c.textMedium)),
              );
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < items.length; i++)
                _PickRow(
                  key: ValueKey('prj.req.pick.${items[i].id}'),
                  item: items[i],
                  index: kind == PrjRequirementKind.sessionCompleted || (kind == PrjRequirementKind.materialCompleted && _session == null) ? i + 1 : null,
                  taken: _session == null && kind == PrjRequirementKind.materialCompleted ? false : _isTaken(items[i]),
                  drills: kind == PrjRequirementKind.materialCompleted && _session == null,
                  onTap: () => _pick(items[i]),
                ),
            ]);
          },
        ),
      ],
    );
  }
}

class _PickRow extends StatelessWidget {
  const _PickRow({super.key, required this.item, required this.taken, required this.onTap, this.index, this.drills = false});
  final PrjPickItem item;
  final bool taken;
  final bool drills;
  final int? index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = item.title.isEmpty ? '#${item.id}' : item.title;
    return Semantics(
      button: true,
      enabled: !taken,
      selected: taken,
      child: InkWell(
        onTap: taken ? null : onTap,
        borderRadius: AppRadius.controlAll,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
            child: Row(children: [
              if (index != null) ...[
                SizedBox(
                  width: AppIconSize.xl,
                  child: Text('$index', textAlign: TextAlign.center, style: AppType.label(context).copyWith(color: c.textMedium)),
                ),
                AppSpace.gapXs,
              ],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: AppType.row(context).copyWith(color: taken ? c.textMedium : c.textDark), maxLines: 2, overflow: TextOverflow.ellipsis),
                  if (item.meta.isNotEmpty) Text(item.meta, style: AppType.meta(context)),
                ]),
              ),
              AppSpace.gapXs,
              Icon(
                taken
                    ? Icons.check_circle_rounded
                    : drills
                        ? Icons.chevron_right_rounded
                        : Icons.add_circle_outline_rounded,
                size: AppIconSize.md,
                color: taken ? c.success : c.primary,
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
