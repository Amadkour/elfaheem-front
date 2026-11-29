// The phone's floating bar follows the page's scroll like YouTube's (MobileShell): it slides out by the scroll's own
// distance, comes back on any scroll up, settles on the nearer end when the scroll ends (instant under Reduce motion),
// and stays shown at the top, on short pages, on a tab change, when the keyboard closes and under a screen reader.
// Horizontal lists and vertical lists nested in the page's own scroll never move it. The bar overlays the page, so the
// page never resizes, and its bottom padding lets the last row scroll clear of the shown bar.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_shell.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../layout_harness.dart';

const _h = 844.0;
const _bar = ValueKey('app.shell.bottom');

void main() {
  late StorageService storage;
  late ScrollController long, inner;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = await StorageService.getInstance();
    AppConfig.lang = 'ar';
    ShellBadge.source = () => ValueNotifier(0);
    ShellBadge.countOf = (_, _) => 0;
    long = ScrollController();
    inner = ScrollController();
  });

  List<DashboardItem> items() => [
        // 0: a long page
        DashboardItem(Icons.home_outlined, Icons.home, 'tab0', null, BasePage(child: ListView.builder(
          controller: long,
          itemCount: 60,
          itemBuilder: (_, i) => SizedBox(height: 60, child: Text('row $i')),
        ))),
        // 1: a short page
        DashboardItem(Icons.book_outlined, Icons.book, 'tab1', null, ListView(children: const [Text('short')])),
        // 2: a horizontal list, and a vertical list nested in the page's own scroll
        DashboardItem(Icons.games_outlined, Icons.games, 'tab2', null, ListView(children: [
          SizedBox(
            height: 120,
            child: ListView.builder(
              key: const ValueKey('h'),
              scrollDirection: Axis.horizontal,
              itemCount: 30,
              itemBuilder: (_, i) => SizedBox(width: 100, child: Text('h $i')),
            ),
          ),
          SizedBox(
            height: 200,
            child: ListView.builder(
              controller: inner,
              itemCount: 40,
              itemBuilder: (_, i) => SizedBox(height: 50, child: Text('n $i')),
            ),
          ),
          for (var i = 0; i < 30; i++) SizedBox(height: 60, child: Text('o $i')),
        ])),
      ];

  Widget host(int index, {bool motion = false, bool a11y = false, double keyboard = 0}) => ThemeConfigScope(
        provider: ThemeConfigProvider(api: ApiClient()),
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => MyAuthProvider(storage: storage)),
            ChangeNotifierProvider(create: (_) => LangProvider(storage: storage)),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            builder: (context, w) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                  disableAnimations: !motion,
                  accessibleNavigation: a11y,
                  viewInsets: EdgeInsets.only(bottom: keyboard),
                  padding: const EdgeInsets.only(bottom: 34),
                  viewPadding: const EdgeInsets.only(bottom: 34)),
              child: Directionality(textDirection: TextDirection.rtl, child: w!),
            ),
            home: MobileShell(currentIndex: index, onTap: (_) {}, dashboardItems: items()),
          ),
        ),
      );

  Future<void> open(WidgetTester tester, int index, {bool motion = false, bool a11y = false}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, _h);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(host(index, motion: motion, a11y: a11y));
    await tester.pump();
  }

  /// How far the bar has slid out: 0 shown, 1 hidden.
  double hidden(WidgetTester tester) {
    final r = tester.getRect(find.byKey(_bar));
    return (r.top - (_h - r.height)) / r.height;
  }

  double barH(WidgetTester tester) => tester.getSize(find.byKey(_bar)).height;

  Future<void> jump(WidgetTester tester, ScrollController c, double to) async {
    c.jumpTo(to);
    await tester.pump();
  }

  testWidgets('scrolling down slides the bar out by the scroll distance, and it ends hidden', (tester) async {
    await open(tester, 0);
    final h = barH(tester);
    expect(hidden(tester), 0);
    final g = await tester.startGesture(const Offset(195, 500));
    await g.moveBy(const Offset(0, -30));
    await tester.pump();
    final f0 = hidden(tester), p0 = long.offset;
    await g.moveBy(const Offset(0, -20));
    await tester.pump();
    expect(long.offset - p0, closeTo(20, 0.01));
    expect(hidden(tester) - f0, closeTo(20 / h, 0.01), reason: 'follows the finger');
    await g.moveBy(Offset(0, -h));
    await tester.pump();
    expect(hidden(tester), 1);
    expect(tester.widget<Visibility>(find.ancestor(of: find.byKey(_bar), matching: find.byType(Visibility)).first).visible,
        isFalse,
        reason: 'fully out: no shadow peeking, no taps');
    await g.up();
    await tester.pumpAndSettle();
    expect(hidden(tester), 1);
  });

  testWidgets('any scroll up brings it back by the same distance', (tester) async {
    await open(tester, 0);
    final h = barH(tester);
    await jump(tester, long, 1200);
    expect(hidden(tester), 1);
    final g = await tester.startGesture(const Offset(195, 300));
    await g.moveBy(const Offset(0, 30));
    await tester.pump();
    final f0 = hidden(tester);
    expect(f0, lessThan(1));
    await g.moveBy(const Offset(0, 15));
    await tester.pump();
    expect(f0 - hidden(tester), closeTo(15 / h, 0.01));
    await g.up();
  });

  testWidgets('the scroll ends: it settles on the nearer end, with a short eased slide', (tester) async {
    await open(tester, 0, motion: true);
    final h = barH(tester);
    await jump(tester, long, 0.3 * h); // 30 % out, nearer shown
    expect(hidden(tester), inExclusiveRange(0, 0.3 + 1e-6));
    await tester.pumpAndSettle();
    expect(hidden(tester), 0);
    await jump(tester, long, 0.3 * h + 0.7 * h); // 70 % out, nearer hidden
    expect(hidden(tester), lessThan(1), reason: 'animates, not a jump');
    await tester.pumpAndSettle();
    expect(hidden(tester), 1);
  });

  testWidgets('under Reduce motion the settle is instant', (tester) async {
    await open(tester, 0);
    final h = barH(tester);
    await jump(tester, long, 0.7 * h);
    expect(hidden(tester), 1, reason: 'one frame');
    await jump(tester, long, 0.7 * h - 0.6 * h);
    expect(hidden(tester), 0);
  });

  testWidgets('back at the top it is fully shown, even mid-drag', (tester) async {
    await open(tester, 0);
    final h = barH(tester);
    await jump(tester, long, 0.6 * h);
    expect(hidden(tester), 1);
    final g = await tester.startGesture(const Offset(195, 300));
    await g.moveBy(Offset(0, h)); // past the top: the delta alone would leave it 40 % out
    await tester.pump();
    expect(long.offset, 0);
    expect(hidden(tester), 0);
    await g.up();
  });

  testWidgets('a short page, a tab change, a closed keyboard and a screen reader keep it shown', (tester) async {
    await open(tester, 1);
    await tester.drag(find.text('short'), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(hidden(tester), 0, reason: 'short page');

    await tester.pumpWidget(host(0));
    await jump(tester, long, 1200);
    expect(hidden(tester), 1);
    await tester.pumpWidget(host(1));
    await tester.pump();
    expect(hidden(tester), 0, reason: 'tab change');

    await tester.pumpWidget(host(0));
    await jump(tester, long, 2400);
    expect(hidden(tester), 1);
    await tester.pumpWidget(host(0, keyboard: 300));
    await tester.pumpWidget(host(0));
    await tester.pump();
    expect(hidden(tester), 0, reason: 'keyboard closed');

    await tester.pumpWidget(host(0, a11y: true));
    await jump(tester, long, 3000);
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(hidden(tester), 0, reason: 'screen reader');
  });

  testWidgets('horizontal lists and nested vertical lists never move it', (tester) async {
    await open(tester, 2);
    await tester.drag(find.byKey(const ValueKey('h')), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(hidden(tester), 0, reason: 'horizontal');
    await jump(tester, inner, 600);
    await tester.pumpAndSettle();
    expect(inner.offset, 600);
    expect(hidden(tester), 0, reason: 'nested vertical');
  });

  testWidgets('the page never resizes, and its last row scrolls clear of the shown bar', (tester) async {
    await open(tester, 0);
    final stack = tester.getSize(find.byType(LazyTabStack));
    final bar = tester.getRect(find.byKey(_bar));
    await jump(tester, long, long.position.maxScrollExtent);
    expect(hidden(tester), 1);
    expect(tester.getSize(find.byType(LazyTabStack)), stack, reason: 'no jump');
    // the tab's own BasePage runs under the bar to the screen's edge (no safe area stopping it above the bar)
    expect(tester.getRect(find.byType(Scaffold).last).bottom, _h);
    expect(tester.getRect(find.byType(ListView).first).bottom, _h);
    expect(tester.getRect(find.text('row 59')).bottom, lessThanOrEqualTo(bar.top + 0.5));
  });

  testWidgets('MobileShell x the harness: no overflow', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => MultiProvider(providers: [
              ChangeNotifierProvider(create: (_) => MyAuthProvider(storage: storage)),
              ChangeNotifierProvider(create: (_) => LangProvider(storage: storage)),
            ], child: MobileShell(currentIndex: 0, onTap: (_) {}, dashboardItems: items())),
        scaffold: false);
    await tester.pumpWidget(const SizedBox());
  });
}
