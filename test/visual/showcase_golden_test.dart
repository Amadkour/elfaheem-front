// VISUAL review renders of the Projects Showcase (SHOWCASE_PLAN F2): the main page and a project page over FakeScApi,
// production palette (petrol + orange), real fonts, a phone and a wide window drawn tall so the whole page shows,
// ar / en, into test/visual/goldens/showcase_*.png. Not a CI suite; compared by eye.
//
//   flutter test test/visual/showcase_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/org/showcase/sc_api.dart';
import 'package:flutter_education_app/features/org/showcase/sc_models.dart';
import 'package:flutter_education_app/features/org/showcase/sc_project_page.dart';
import 'package:flutter_education_app/features/org/showcase/sc_vitrine_page.dart';
import 'package:flutter_test/flutter_test.dart';

import 'home_screens_golden_test.dart' show pubspecFonts;

String _sdkFonts() {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null && root.isNotEmpty) return '$root/bin/cache/artifacts/material_fonts';
  final exe = File(Platform.resolvedExecutable).absolute.path.replaceAll('\\', '/');
  return '${exe.substring(0, exe.indexOf('/bin/cache/'))}/bin/cache/artifacts/material_fonts';
}

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final p in paths) {
      loader.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
    }
    await loader.load();
  }

  for (final (family, assets) in pubspecFonts(File('pubspec.yaml').readAsStringSync())) {
    await load(family, assets);
  }
  final sdk = _sdkFonts();
  await load('Roboto', [for (final w in ['regular', 'medium', 'bold']) '$sdk/roboto-$w.ttf']);
  await load('MaterialIcons', ['$sdk/materialicons-regular.otf']);
}

final _prod = jsonDecode(File('test/visual/fixtures/theme_production.json').readAsStringSync()) as Map<String, dynamic>;

const _titles = [
  ('نظام ري ذكي يعتمد على إنترنت الأشياء لترشيد استهلاك المياه', 'IoT smart irrigation that saves water'),
  ('مساعد قراءة للمكفوفين', 'A reading assistant for the blind'),
  ('منصة لإدارة المعامل', 'Lab management platform'),
  ('تطبيق تعلم لغة الإشارة', 'Sign language learning app'),
  ('روبوت فرز النفايات', 'Waste sorting robot'),
  ('نظام حجز العيادات', 'Clinic booking system'),
  ('خريطة الحرم الجامعي التفاعلية', 'Interactive campus map'),
  ('تحليل مشاعر التغريدات العربية', 'Arabic tweet sentiment analysis'),
];

String _l((String, String) p) => AppConfig.lang == 'ar' ? p.$1 : p.$2;

ScCard _card(int i) => ScCard(
      id: 10 + i,
      title: _l(_titles[i % _titles.length]),
      summary: _l(('مشروع تخرج يحل مشكلة حقيقية في المجتمع المحلي.', 'A graduation project that solves a real local problem.')),
      programId: i % 2 + 1,
      programTitle: i.isEven ? _l(('قسم علوم الحاسب', 'Computer Science')) : _l(('قسم نظم المعلومات', 'Information Systems')),
      levelKey: '4',
      levelLabel: _l(('الفرقة الرابعة', 'Year 4')),
      year: 2026,
      tags: i.isEven ? const ['IoT', 'زراعة'] : const ['AI'],
      likesCount: [12, 0, 99999, 47, 3, 210, 8, 1][i % 8],
      students: [
        ScMember(userId: 1, name: _l(('أحمد علي', 'Ahmed Ali'))),
        ScMember(userId: 2, name: _l(('منى سعيد', 'Mona Saeed'))),
        if (i.isOdd) const ScMember(userId: 3, showName: false),
        const ScMember(userId: 4, showName: false),
      ],
      awards: [
        if (i == 0) const ScAward(key: 'best_of_year'),
        if (i == 1) const ScAward(key: 'innovation'),
        if (i == 3) const ScAward(key: 'first'),
      ],
      featured: i < 4,
      liked: i == 2,
    );

ScProject _project(int i) => ScProject(
      card: _card(i),
      description: _l((
        'يقيس النظام رطوبة التربة بحساسات منخفضة التكلفة ويرسل القراءات إلى خادم سحابي يقرر موعد الري وكميته. '
            'جُرّب النظام في مزرعة الكلية لمدة ثلاثة أشهر ووفّر نحو 35٪ من المياه مقارنة بالري التقليدي.',
        'The system reads soil moisture with low-cost sensors and sends it to a cloud service that decides when and how much '
            'to water. It ran on the faculty farm for three months and saved about 35% of the water.',
      )),
      team: _card(i).students,
      supervisors: [ScMember(userId: 9, name: _l(('د. هالة محمود', 'Dr. Hala Mahmoud')), kind: 'supervisor')],
      courseTitle: _l(('مشروع التخرج', 'Graduation project')),
      media: const [
        ScMedia(id: 4, kind: 'pdf', name: 'report.pdf', size: 2400000),
        ScMedia(id: 5, kind: 'video', name: 'demo.mp4'),
      ],
      links: const [ScLink(kind: 'repo', url: 'https://github.com/fci/smart-irrigation'), ScLink(kind: 'demo', url: 'https://irrigation.example.org')],
      evaluation: const ScEvaluation(gradeLabel: 'امتياز', score: 96, outOf: 100, public: true),
      related: [_card(i + 1), _card(i + 2), _card(i + 3)],
    );

Future<FakeScApi> _api() async {
  final api = FakeScApi(projects: [for (var i = 0; i < 8; i++) _project(i)]);
  for (var i = 0; i < 4; i++) {
    await api.addHighlight(10 + i, const ScScope(year: 2026));
  }
  return api;
}

void main() {
  setUpAll(() async {
    await _loadFonts();
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  });

  for (final size in const [Size(390, 2000), Size(1400, 1900)]) {
    for (final lang in ['ar', 'en']) {
      for (final page in ['vitrine', 'project']) {
        final name = '${page}_${size.width.toInt()}_$lang';
        testWidgets('showcase $name', (tester) async {
          AppConfig.lang = lang;
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = size;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });
          final api = await _api();
          final theme = ThemeConfigProvider(api: ApiClient())..debugUseColors(_prod);
          await tester.pumpWidget(ThemeConfigScope(
            provider: theme,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: theme.materialTheme(dark: false),
              builder: (context, w) => Directionality(textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr, child: w!),
              home: RepaintBoundary(
                key: const ValueKey('shot'),
                child: page == 'vitrine'
                    ? ScVitrinePage(api: api, orgName: _l(('كلية الحاسبات والمعلومات', 'Faculty of Computers')), onAdd: () async {})
                    : ScProjectPage(api: api, projectId: 10, orgId: 1, onEdit: (_) {}),
              ),
            ),
          ));
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 200));
          }
          await expectLater(find.byKey(const ValueKey('shot')), matchesGoldenFile('goldens/showcase_$name.png'));
        });
      }
    }
  }
}
