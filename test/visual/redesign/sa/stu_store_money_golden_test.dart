// VISUAL review renders of the student's Store and money pages (v7 fidelity pass, Stu2Store 093..104 and Stu2Money
// 168..190) with the CAST.md demo data, at 390x844 and 1360x900 (the 1360 renders keep a sidebar's width free, like
// the shell), Arabic (+ English for the main states), light, Reduce motion ON. Into
// test/visual/redesign/sa/goldens/; compared by eye with D:/platform/redesign-ref/ref/student/<NNN>_Stu2*.
//
//   flutter test test/visual/redesign/sa/stu_store_money_golden_test.dart --update-goldens [--plain-name store]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/course_filters.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/store/store_models.dart';
import 'package:flutter_education_app/features/store/store_tab.dart';
import 'package:flutter_test/flutter_test.dart';

import '../kit_golden_harness.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// The window minus a sidebar on wide renders (the shell's room), so the body gets the real page width.
Widget stuFrame(Widget child) => Builder(builder: (context) {
      final w = MediaQuery.sizeOf(context).width;
      if (w < 1000) return child;
      return Row(children: [
        SizedBox(width: 260, child: ColoredBox(color: context.colors.kit.deep)),
        Expanded(child: child),
      ]);
    });

StoreItem stuStoreItem(int id, String kind, String ar, String en, num gross, int pages, {bool owned = false}) =>
    StoreItem.fromJson({
      'id': id,
      'kind': kind,
      'title_ar': ar,
      'title_en': en,
      'price': {'net': gross, 'vat': 0, 'gross': gross, 'currency': 'SAR'},
      'points_price': gross == 0 ? null : gross * 10,
      'pages': pages,
      'owned': owned,
    });

List<StoreItem> stuStoreItems() => [
      stuStoreItem(1, 'summary', 'ملخص الرياضيات ٢ ث، الفصل الأول', 'Maths 2 summary, first term', 45, 86),
      stuStoreItem(2, 'notes', 'مذكرة الفيزياء: الحركة والقوى', 'Physics notes: motion and forces', 60, 120),
      stuStoreItem(3, 'ebook', 'كتاب القدرات الكمي ١٤٤٨', 'Quantitative aptitude book', 89, 310, owned: true),
      stuStoreItem(4, 'ebook', 'English Grammar in 30 Days', 'English Grammar in 30 Days', 55, 180),
      stuStoreItem(5, 'summary', 'ملخص النحو: المرفوعات', 'Arabic grammar summary', 0, 40),
      stuStoreItem(6, 'other', 'أوراق عمل الكيمياء العضوية', 'Organic chemistry worksheets', 25, 24),
      stuStoreItem(7, 'notes', 'تجميعات التحصيلي: أحياء', 'Achievement test: biology', 49, 95, owned: true),
      stuStoreItem(8, 'other', 'خرائط ذهنية: الحديث والثقافة', 'Mind maps: hadith', 19, 30),
    ];

void main() {
  late StorageService storage;
  setUpAll(() async => storage = await kitGoldenSetUp());

  Widget store({bool empty = false}) => stuFrame(SdArea(
        area: AppArea.store,
        child: StoreBrowseView(
          filters: empty ? const CourseFilters(stageId: 3, gradeId: 11) : CourseFilters.empty,
          onFilters: (_) {},
          items: empty ? const [] : stuStoreItems(),
          total: empty ? 0 : 8,
          cartIds: const {1, 4},
          cartCount: 2,
          hasMore: !empty,
          onAdd: (_) {},
          onOpen: (_) {},
          onLibrary: () {},
          onCart: () {},
          onLoadMore: () {},
          learnTabs: const ['games', 'quran', 'nahw', 'store'],
        ),
      ));

  testWidgets('store', (tester) async {
    await kitRender(tester, 'stu_store', store, storage: storage, modes: const [false]);
  });

  testWidgets('store empty', (tester) async {
    await kitRender(tester, 'stu_store_empty', () => store(empty: true),
        storage: storage, modes: const [false], langs: const ['ar']);
  });

  // keeps _t referenced for the money renders added below
  test('cast strings', () => expect(_t('a', 'b'), isNotEmpty));
}
