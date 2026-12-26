// The shared design fixes of w29: the subject page's pinned bar runs edge to edge like its hero, a picked chip is the
// strongest of its row in dark mode too, the More page's switch box is as high as its neighbour, a guest course row
// has a place line, an empty section of the guest subject page takes no gap, the "get ready" card ticks only what is
// done. Each with the layout harness (320 / 1400, ar / en, scale 1.3).
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_contrast.dart' show contrastRatio;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/booking/booking_parts.dart';
import 'package:flutter_education_app/features/courses/course_list_card.dart';
import 'package:flutter_education_app/features/courses/student/details/subject_guest_space.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_frame.dart' show WzReadyCard;
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

Widget _scroll(Widget child) => SingleChildScrollView(padding: const EdgeInsets.all(AppSpace.md), child: child);

Widget _guest({List<Widget> extras = const []}) => SubjectGuestSpace(
      title: 'رياضيات ثالث متوسط',
      teacher: 'فهد القحطاني',
      price: 'من ٣٠٠ ر.س',
      extras: extras,
      includes: const ['مسار كامل يمشي مع المنهج'],
    );

Widget _page() => BasePage(useWebCard: true, enableFooterWidget: false, width: AppWidth.wide, child: _guest(extras: const [SizedBox.shrink()]));

Widget _more() => AppMoreGrid(sections: [
      AppMoreSection.tiles(title: 'Settings', children: [
        AppSettingsTile(
            key: const ValueKey('switch'), icon: Icons.notifications_rounded, label: AppConfig.lang == 'ar' ? 'الإشعارات' : 'Notifications',
            trailing: AppSwitch(value: true, onChanged: (_) {}, semanticLabel: 'n')),
        AppSettingsTile(key: const ValueKey('plain'), icon: Icons.tune_rounded, label: 'VIP', onTap: () {}),
      ]),
    ]);

Widget _course() => CourseListCard(
      shape: CourseCardShape.row,
      bookKey: 'math',
      title: 'رياضيات ثالث متوسط',
      imageUrl: '',
      meta: const ['فهد القحطاني'],
      metaPlace: 'أونلاين وحضوري · في المركز · في البيت',
      footer: const Text('300'),
    );

void main() {
  void phone(WidgetTester t, [Size size = const Size(390, 844)]) {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(t.view.reset);
  }

  setUp(() => AppConfig.lang = 'ar');

  testWidgets('layout: every touched piece', (t) async {
    await expectNoLayoutErrors(t, _page, scaffold: false);
    await expectNoLayoutErrors(t, () => _scroll(_more()));
    await expectNoLayoutErrors(t, () => _scroll(_course()));
    await expectNoLayoutErrors(t, () => _scroll(const WzReadyCard(items: [('اسم الدورة ووصفها', true), ('المواعيد', false)])));
    await expectNoLayoutErrors(
        t,
        () => _scroll(Column(children: [
              BkDayRow(day: 'الأربعاء', onPick: (_) {}, times: const [
                BkTimeOption(id: 1, label: '٤:٠٠ م', selected: true),
                BkTimeOption(id: 2, label: '٧:٣٠ م', selected: false, blocked: true),
              ]),
              BkPickChip(label: 'حي الروضة، شرق الرياض، قريب من طريق خريص', icon: Icons.place_outlined, selected: true, onTap: () {}),
            ])));
  });

  testWidgets('desktop: the pinned bar reaches the window edges with its hero', (t) async {
    phone(t, const Size(1400, 900));
    final shot = GlobalKey();
    await t.pumpWidget(layoutHost(RepaintBoundary(key: shot, child: _page()), scale: 1, scaffold: false));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    final box = shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bytes = (await t.runAsync(() async {
      final image = await box.toImage();
      return image.toByteData(format: ui.ImageByteFormat.rawRgba);
    }))!;
    Color at(int x, int y) {
      final i = (y * 1400 + x) * 4;
      return Color.fromARGB(255, bytes.getUint8(i), bytes.getUint8(i + 1), bytes.getUint8(i + 2));
    }

    for (final x in [4, 1395]) {
      expect(at(x, 20).computeLuminance(), lessThan(.3), reason: 'x $x: the hero colour, not the light page');
      // no step where the bar meets the card's edge
      final inside = x < 700 ? 30 : 1369;
      expect((at(x, 20).computeLuminance() - at(inside, 20).computeLuminance()).abs(), lessThan(.05));
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('a section that draws nothing takes no gap', (t) async {
    phone(t, const Size(390, 2400));
    Future<double> top(List<Widget> extras) async {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(layoutHost(_guest(extras: extras), scale: 1));
      await t.pump(const Duration(seconds: 2));
      return t.getTopLeft(find.text('فهد القحطاني').last).dy;
    }

    final plain = await top(const []);
    expect(await top(const [SizedBox.shrink()]), plain);
    expect(await top(const [SizedBox(height: 40)]), plain + 40 + AppSpace.md);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('phone: the switch box is one row, as high as a plain box', (t) async {
    phone(t);
    // each box alone in its grid, so no neighbour stretches it
    Future<Size> alone(String key) async {
      await t.pumpWidget(const SizedBox());
      final all = (_more() as AppMoreGrid).sections.first.children;
      await t.pumpWidget(layoutHost(
          _scroll(AppMoreGrid(sections: [AppMoreSection.tiles(children: [all.firstWhere((w) => w.key == ValueKey(key))])])), scale: 1));
      await t.pump(const Duration(seconds: 1));
      return t.getSize(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(AppCard)));
    }

    // the test font is a full square a letter: a short word stands for «الإشعارات» in the real face
    final tile = AppSettingsTile(
        key: const ValueKey('short'), icon: Icons.notifications_rounded, label: 'On', trailing: AppSwitch(value: true, onChanged: (_) {}));
    await t.pumpWidget(layoutHost(_scroll(AppMoreGrid(sections: [AppMoreSection.tiles(children: [tile])])), scale: 1));
    await t.pump(const Duration(seconds: 1));
    final card = t.getSize(find.descendant(of: find.byKey(const ValueKey('short')), matching: find.byType(AppCard)));
    expect(t.getCenter(find.byType(AppSwitch)).dy, moreOrLessEquals(t.getCenter(find.text('On')).dy, epsilon: 1));
    expect(card.height, (await alone('plain')).height);
  });

  testWidgets('the ready card ticks only what is done', (t) async {
    await t.pumpWidget(layoutHost(_scroll(const WzReadyCard(items: [('a', true), ('b', false), ('c', false)])), scale: 1));
    await t.pump();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
  });

  testWidgets('the place is whole on its own line', (t) async {
    await t.pumpWidget(layoutHost(_scroll(_course()), scale: 1));
    await t.pump();
    final who = t.getRect(find.textContaining('فهد القحطاني')), place = t.getRect(find.textContaining('في المركز'));
    expect(place.top, greaterThanOrEqualTo(who.bottom));
  });

  testWidgets('dark: the picked chip stands out more than the plain one, and the booking chip matches it', (t) async {
    final theme = ThemeConfigProvider(api: ApiClient())..isDark = true;
    late BuildContext ctx;
    await t.pumpWidget(ThemeConfigScope(
      provider: theme,
      child: MaterialApp(
        theme: theme.materialTheme(dark: true),
        home: Scaffold(
          body: AppAreaScope(
            area: AppArea.learn,
            child: Builder(builder: (context) {
              ctx = context;
              return Column(children: [
                AppChip(key: const ValueKey('on'), label: 'a', selected: true, onTap: () {}),
                AppChip(key: const ValueKey('off'), label: 'b', onTap: () {}),
                BkPickChip(key: const ValueKey('bk'), label: 'c', selected: true, onTap: () {}),
              ]);
            }),
          ),
        ),
      ),
    ));
    await t.pump(const Duration(seconds: 1));
    Color fill(String key) => (t
            .widget<AnimatedContainer>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(AnimatedContainer)).first)
            .decoration! as BoxDecoration)
        .color!;
    final page = ctx.colors.background;
    expect(ctx.colors.isDark, isTrue);
    expect(contrastRatio(fill('on'), page), greaterThan(3));
    expect(contrastRatio(fill('on'), page), greaterThan(contrastRatio(fill('off'), page)));
    expect(fill('bk'), fill('on'));
    final label = t.widget<Text>(find.text('a')).style!.color!;
    expect(contrastRatio(label, fill('on')), greaterThanOrEqualTo(4.5));
  });
}
