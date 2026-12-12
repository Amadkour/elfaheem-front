// lib/features/admin/landing/landing_content.dart
//
// The editable content of the public home page: the hero's words in both languages, and the order and visibility of
// its sections. The server sends it as `content` of GET /api/v1/admin/landing once the site can read it (until then
// the page shows the sections read-only):
//
//   content: {hero: {title_ar, title_en, line_ar, line_en, button_ar, button_en, target}, sections: [{key, visible}]}
//   PUT /api/v1/admin/landing/content   the same object, whole → the overview
//
//   LandingContent / LandingHero / LandingSectionState   plain values
//   LandingHeroCard       the hero's words: Arabic | English, title, text, button, where the button goes
//   LandingSectionsCard   the sections: drag to order, a switch to show or hide
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../admin_common.dart' show t;
import '../sup/sup_parts_e.dart';
import '../sup/sup_parts_e_site.dart' show SupSiteSource, kSupSiteSections;

Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

/// The hero of the public home page, in both languages.
class LandingHero {
  const LandingHero(this.values);

  /// title_ar, title_en, line_ar, line_en, button_ar, button_en, target.
  final Map<String, String> values;

  static const keys = ['title_ar', 'title_en', 'line_ar', 'line_en', 'button_ar', 'button_en', 'target'];

  factory LandingHero.fromJson(dynamic json) {
    final j = _map(json);
    return LandingHero({for (final k in keys) k: '${j[k] ?? ''}'});
  }

  String text(String field, String lang) => values['${field}_$lang'] ?? '';
  String get target => values['target'] ?? '';

  LandingHero copyWith(String key, String value) => LandingHero({...values, key: value});

  bool same(LandingHero o) => keys.every((k) => values[k] == o.values[k]);
}

class LandingSectionState {
  const LandingSectionState(this.key, {this.visible = true});

  final String key;
  final bool visible;

  Map<String, dynamic> toJson() => {'key': key, 'visible': visible};
}

class LandingContent {
  const LandingContent({required this.hero, required this.sections});

  final LandingHero hero;
  final List<LandingSectionState> sections;

  static LandingContent? fromJson(dynamic json) {
    if (json is! Map || json['sections'] is! List) return null;
    return LandingContent(
      hero: LandingHero.fromJson(json['hero']),
      sections: [
        for (final s in json['sections'] as List)
          if (s is Map && '${s['key'] ?? ''}'.isNotEmpty) LandingSectionState('${s['key']}', visible: s['visible'] != false),
      ],
    );
  }

  Map<String, dynamic> toJson() => {'hero': hero.values, 'sections': [for (final s in sections) s.toJson()]};

  int get shown => sections.where((s) => s.visible).length;

  LandingContent withHero(LandingHero h) => LandingContent(hero: h, sections: sections);

  LandingContent toggled(String key) => LandingContent(hero: hero, sections: [
        for (final s in sections) s.key == key ? LandingSectionState(key, visible: !s.visible) : s,
      ]);

  LandingContent moved(int from, int to) {
    final list = List.of(sections);
    if (landingPinned(list[from].key)) return this;
    list.insert(to, list.removeAt(from));
    // the hero opens the page and the footer closes it, wherever a section was dropped
    final pinned = {for (final s in list) if (landingPinned(s.key)) s.key: s};
    list.removeWhere((s) => landingPinned(s.key));
    if (pinned['hero'] != null) list.insert(0, pinned['hero']!);
    if (pinned['footer'] != null) list.add(pinned['footer']!);
    return LandingContent(hero: hero, sections: list);
  }

  bool sameSections(LandingContent o) {
    if (o.sections.length != sections.length) return false;
    for (var i = 0; i < sections.length; i++) {
      if (o.sections[i].key != sections[i].key || o.sections[i].visible != sections[i].visible) return false;
    }
    return true;
  }
}

/// Always on show and always in their place (the server refuses to hide them: `section_required`).
bool landingPinned(String key) => key == 'hero' || key == 'footer';

/// The most characters of the hero's words (the server's own limits).
const Map<String, int> kLandingHeroLimits = {'title': 120, 'line': 300, 'button': 40};

/// A section's name and line: the hero, the known sections, or the key itself.
(String, String) landingSectionText(String key) {
  if (key == 'hero') return (t('الواجهة الرئيسية', 'Main hero'), t('العنوان والوصف وزر البدء', 'Title, text and the start button'));
  if (key == 'app') return (t('حمّل التطبيق', 'Get the app'), t('روابط المتاجر', 'Store links'));
  if (key == 'teachers') return (t('المعلمون المميزون', 'Featured teachers'), t('المعلمون الذين وافقوا على الظهور', 'Teachers who agreed to be shown'));
  if (key == 'footer') return (t('أسفل الصفحة', 'Footer'), t('روابط وتواصل', 'Links and contact'));
  for (final s in kSupSiteSections) {
    if (s.id == key) return (s.titleKey.tr, s.lineKey.tr);
  }
  return (key, '');
}

/// Where the hero's button may lead.
Map<String, String> landingTargets() => {
      'signup': t('صفحة التسجيل', 'The sign-up page'),
      'courses': t('صفحة الدورات', 'The courses page'),
      'finder': t('ابحث عن دورتك', 'Find your course'),
    };

/// Editing the hero's words.
class LandingHeroCard extends StatefulWidget {
  const LandingHeroCard({super.key, required this.hero, required this.lang, required this.onLang, required this.onChanged, this.enabled = true});

  final LandingHero hero;

  /// The language being edited: 'ar' | 'en'.
  final String lang;
  final ValueChanged<String> onLang;
  final ValueChanged<LandingHero> onChanged;
  final bool enabled;

  @override
  State<LandingHeroCard> createState() => _LandingHeroCardState();
}

class _LandingHeroCardState extends State<LandingHeroCard> {
  final _ctl = {for (final f in const ['title', 'line', 'button']) f: TextEditingController()};

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(LandingHeroCard old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    for (final e in _ctl.entries) {
      final v = widget.hero.text(e.key, widget.lang);
      if (e.value.text != v) e.value.text = v;
    }
  }

  @override
  void dispose() {
    for (final c in _ctl.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ltr = widget.lang == 'en';
    final targets = landingTargets();
    Widget field(String f, String label, {int lines = 1}) => AppField(
          key: ValueKey('landing.hero.$f'),
          controller: _ctl[f]!,
          label: label,
          maxLines: lines,
          maxLength: kLandingHeroLimits[f],
          ltr: ltr,
          enabled: widget.enabled,
          onChanged: (v) => widget.onChanged(widget.hero.copyWith('${f}_${widget.lang}', v)),
        );
    final button = field('button', t('نص الزر', 'Button text'));
    final target = AppDropdown<String>(
      key: const ValueKey('landing.hero.target'),
      decoration: InputDecoration(labelText: t('الزر يفتح', 'The button opens')),
      value: targets.containsKey(widget.hero.target) ? widget.hero.target : null,
      enabled: widget.enabled,
      items: [for (final e in targets.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
      onChanged: (v) => v == null ? null : widget.onChanged(widget.hero.copyWith('target', v)),
    );
    return SupBox(
      title: t('تعديل: الواجهة الرئيسية', 'Edit: main hero'),
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppTabs(
            items: const [AppTabItem('عربي'), AppTabItem('English')],
            index: ltr ? 1 : 0,
            onChanged: (i) => widget.onLang(i == 1 ? 'en' : 'ar'),
            hug: true,
          ),
        ),
        AppSpace.gapMd,
        field('title', t('العنوان', 'Title')),
        field('line', t('الوصف', 'Text'), lines: 3),
        LayoutBuilder(
          builder: (context, box) => box.maxWidth < AppWidth.strip
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [button, target])
              : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: button), AppSpace.gapSm, Expanded(child: target)]),
        ),
      ],
    );
  }
}

/// The page's sections: drag to order, a switch to show or hide; a section edited in another tab opens it.
class LandingSectionsCard extends StatelessWidget {
  const LandingSectionsCard({
    super.key,
    required this.sections,
    required this.onMove,
    required this.onToggle,
    this.onOpen,
    this.enabled = true,
  });

  final List<LandingSectionState> sections;
  final void Function(int from, int to) onMove;
  final ValueChanged<String> onToggle;

  /// Opens the tab that edits a section (reviews, the numbers' protection).
  final ValueChanged<SupSiteSource>? onOpen;
  final bool enabled;

  SupSiteSource? _source(String key) {
    for (final s in kSupSiteSections) {
      if (s.id == key && (s.source == SupSiteSource.reviews || s.source == SupSiteSource.protection)) return s.source;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => SupBox(
        title: t('ترتيب الأقسام', 'Order of the sections'),
        trailing: Text(t('اسحب للترتيب', 'Drag to reorder'), style: AppType.meta(context)),
        children: [
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: sections.length,
            onReorderItem: enabled ? onMove : (_, _) {},
            proxyDecorator: (child, _, _) => Material(color: Colors.transparent, child: child),
            itemBuilder: (context, i) => Padding(
              key: ValueKey('landing.section.${sections[i].key}'),
              padding: EdgeInsets.only(bottom: sections[i] == sections.last ? 0 : AppSpace.sm),
              child: _row(context, i),
            ),
          ),
        ],
      );

  Widget _row(BuildContext context, int i) {
    final c = context.colors;
    final s = sections[i];
    final (title, line) = landingSectionText(s.key);
    final hero = s.key == 'hero';
    final k = c.kit.role(AppRoleAccent.superAdmin);
    final src = _source(s.key);
    final radius = BorderRadius.circular(AppRadius.control);
    return Opacity(
      opacity: s.visible ? 1 : .6,
      child: Material(
        color: hero ? Color.alphaBlend(k.tint.withValues(alpha: .35), c.cardBg) : c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: hero ? k.mark.withValues(alpha: .5) : c.divider, width: AppBorder.strong),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: src == null || onOpen == null ? null : () => onOpen!(src),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSpace.sm, top: AppSpace.xxs, bottom: AppSpace.xxs),
            child: Row(children: [
              if (landingPinned(s.key))
                SizedBox(
                  width: AppSpace.xl + AppSpace.xxs,
                  height: AppTouch.min,
                  child: Icon(Icons.push_pin_outlined, size: AppIconSize.sm, color: c.textLight, semanticLabel: t('مكانه ثابت', 'Stays in place')),
                )
              else
              ReorderableDragStartListener(
                index: i,
                enabled: enabled,
                child: SizedBox(
                  width: AppSpace.xl + AppSpace.xxs,
                  height: AppTouch.min,
                  child: Icon(Icons.drag_indicator_rounded, size: AppIconSize.md, color: c.textLight, semanticLabel: t('اسحب لإعادة الترتيب', 'Drag to reorder')),
                ),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
                  if (line.isNotEmpty) Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                ]),
              ),
              AppSpace.gapSm,
              if (landingPinned(s.key))
                Text(t('ظاهر دائمًا', 'Always shown'), style: AppType.meta(context))
              else
              AppSwitch(value: s.visible, semanticLabel: title, onChanged: enabled ? (_) => onToggle(s.key) : null),
            ]),
          ),
        ),
      ),
    );
  }
}
