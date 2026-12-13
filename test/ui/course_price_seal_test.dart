// The price seal (D-2311): free, paid, discounted and a long price fit the medallion at 320x640 and 1400x900, ar / en,
// textScaler 1.3; the screen reader hears one label.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/course_price_seal.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrency;
import 'package:flutter_education_app/features/home/student/home_market.dart';
import 'package:flutter_education_app/features/courses/course_space/course_space.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

void main() {
  setUp(() => AppConfig.lang = 'ar');

  testWidgets('seals fit', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => const Wrap(spacing: 8, runSpacing: 8, children: [
        CoursePriceSeal(amount: 0, currency: AppCurrency.egp),
        CoursePriceSeal(amount: 450, currency: AppCurrency.egp),
        CoursePriceSeal(amount: 12450, currency: AppCurrency.egp, original: 15000),
        CoursePriceSeal(amount: 12450.5, currency: AppCurrency.usd, original: 15000.75, compact: true),
        CoursePriceSeal(amount: 99, currency: AppCurrency.sar, compact: true),
      ]),
    );
  });

  _homeAndHero();

  test('label', () {
    AppConfig.lang = 'en';
    const s = CoursePriceSeal(amount: 450, currency: AppCurrency.usd, original: 600);
    expect(s.semanticLabel(), contains('450'));
    expect(s.semanticLabel(), contains('600'));
    expect(const CoursePriceSeal(amount: 0, currency: AppCurrency.usd).semanticLabel(), isNotEmpty);
  });
}

const _long = 'الكيمياء العضوية والتفاعلات الكيميائية المتقدمة للصف الثالث الثانوي';
const _price = HomeCardPrice(amount: 12450, original: 15000, currency: AppCurrency.egp);

void _homeAndHero() {
  testWidgets('home cards carry the seal and still fit', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          HomeExploreGrid(
            courses: const [
              HomeExploreItem(name: _long, teacher: 'د. هالة عمر', lessons: 18, price: _price),
              HomeExploreItem(name: 'برمجة بايثون', teacher: 'م. عمر حسن', lessons: 30, price: HomeCardPrice(amount: 0, currency: AppCurrency.egp)),
              HomeExploreItem(name: 'قواعد اللغة', teacher: 'أ. سامي علي', lessons: 12),
            ],
            onOpen: (_) {},
            onAll: () {},
          ),
          HomeLevelSubjects(
            levels: const HomeLevels(
              own: HomeLevel(gradeId: 9, stageId: 2, name: 'الصف الثالث الإعدادي', subjects: [
                HomeLevelSubject(id: 11, name: _long, subject: 'الكيمياء', teacher: 'د. هالة عمر', price: _price),
                HomeLevelSubject(id: 12, name: 'العلوم', mine: true, progress: 40),
              ]),
              next: HomeLevel(gradeId: 10, stageId: 3, name: 'الصف الأول الثانوي', subjects: [
                HomeLevelSubject(id: 21, name: _long, subject: 'الفيزياء', price: _price),
              ]),
            ),
            onOpen: (_, _) {},
          ),
        ]),
      ),
    );
  });

  testWidgets('the hero draws the seal on the cover and the CTA has no price', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(child: CourseSpaceHero(
        background: const ColoredBox(color: Color(0xFF2E6F95)),
        data: CourseSpaceHeroData(
          title: _long,
          seal: const CoursePriceSeal(amount: 12450, currency: AppCurrency.egp, original: 15000),
          cta: CourseSpaceCta(primary: CourseSpaceButton(label: 'انضم الآن', onTap: () {})),
        ),
      )),
      act: (tester) async => expect(find.byType(CoursePriceSeal), findsOneWidget),
    );
  });
}
