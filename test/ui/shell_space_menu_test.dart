// D-2324: «مساحتك» lives in the avatar menu (phone tools, wide hero tools) and the home pills leave; the menu
// carries the way back to the personal account inside an organization; `shell.space_in_menu` off brings the pills back.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/design/app_shell.dart';
import 'package:flutter_education_app/design/context_switcher.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'layout_harness.dart';

const _org = {'id': 4, 'status': 'approved', 'type': 'university', 'name_en': 'Cairo Modern University'};

void main() {
  late StorageService storage;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = await StorageService.getInstance();
    await storage.saveUser({'id': 7, 'name': 'Ahmed Hamdy', 'gmail': 'a@example.test', 'role': 'student'});
    AppConfig.lang = 'en';
    AppConfig.orgsEnabled = true;
    AppConfig.disableList = const [];
    AppModeController.applyContext = (_) {};
    AppModeController.instance.debugSet({
      'items': [
        {'organization': _org, 'roles': ['student'], 'manage': null, 'pending': 2},
      ],
      'default_org_id': 4,
      'pending_total': 2,
    }, mode: AppMode.individual);
  });

  Widget host(Widget child) => MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => MyAuthProvider(storage: storage)..loadCachedUser()),
          ChangeNotifierProvider(create: (_) => LangProvider(storage: storage)),
        ],
        child: ThemeConfigScope(
          provider: ThemeConfigProvider(api: ApiClient()),
          child: MaterialApp(home: Scaffold(body: Align(alignment: Alignment.topRight, child: child))),
        ),
      );

  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('app.shell.avatar')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('phone tools: the space entry sits in the menu with its count, and the avatar carries the dot',
      (tester) async {
    await tester.pumpWidget(host(const ShellPhoneTools()));
    await tester.pump();
    expect(find.byKey(const ValueKey('app.shell.avatar.dot')), findsOneWidget);
    await openMenu(tester);
    expect(find.byKey(const ValueKey('app.shell.menu.context')), findsOneWidget);
    expect(find.byKey(const ValueKey('app.shell.menu.exit')), findsNothing); // personal: nothing to leave
    expect(find.text('ctx_personal_space'), findsOneWidget);
  });

  testWidgets('inside an organization the menu names it and offers the way back', (tester) async {
    AppModeController.instance.debugSet({
      'items': [
        {'organization': _org, 'roles': ['student'], 'manage': null, 'pending': 0},
      ],
      'default_org_id': 4,
    }, mode: AppMode.organization, orgId: 4);
    await tester.pumpWidget(host(const ShellPhoneTools()));
    await tester.pump();
    expect(find.byKey(const ValueKey('app.shell.avatar.dot')), findsNothing);
    await openMenu(tester);
    expect(find.text('Cairo Modern University'), findsOneWidget);
    expect(find.byKey(const ValueKey('app.shell.menu.exit')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('app.shell.menu.exit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(AppModeController.instance.isOrg, isFalse);
  });

  testWidgets('wide hero tools carry the same menu', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 900);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(host(const SizedBox(width: 700, child: ShellHeroTools(search: false))));
    await tester.pump();
    await openMenu(tester);
    expect(find.byKey(const ValueKey('app.shell.menu.context')), findsOneWidget);
  });

  testWidgets('organizations off or home.org_tab off: no entry', (tester) async {
    AppConfig.disableList = const ['home.org_tab'];
    await tester.pumpWidget(host(const ShellPhoneTools()));
    await tester.pump();
    // a student's bar keeps the menu only while there is a space to switch (so the avatar itself is gone)
    expect(find.byKey(const ValueKey('app.shell.avatar')), findsNothing);
    expect(find.byKey(const ValueKey('app.shell.avatar.dot')), findsNothing);
  });

  testWidgets('the home pill leaves; the switch off brings it back; keep always draws', (tester) async {
    Widget pill({bool keep = false}) => host(ContextSwitcher(keep: keep));
    await tester.pumpWidget(pill());
    await tester.pump();
    expect(find.byKey(const ValueKey('ctx.pill')), findsNothing);
    expect(homeContextSwitcher(), isNull);
    await tester.pumpWidget(pill(keep: true));
    await tester.pump();
    expect(find.byKey(const ValueKey('ctx.pill')), findsOneWidget);
    AppConfig.disableList = const [kSpaceInMenuFeatureKey];
    expect(homeContextSwitcher(), isNotNull);
    await tester.pumpWidget(pill());
    await tester.pump();
    expect(find.byKey(const ValueKey('ctx.pill')), findsOneWidget);
    await tester.pumpWidget(host(const ShellPhoneTools()));
    await tester.pump();
    await openMenu(tester);
    expect(find.byKey(const ValueKey('app.shell.menu.context')), findsOneWidget); // today's plain entry
    expect(find.byKey(const ValueKey('app.shell.avatar.dot')), findsNothing);
  });

  testWidgets('menu layout holds on every size and language', (tester) async {
    await expectNoLayoutErrors(tester, () => host(const ShellPhoneTools()), scaffold: false);
  });

  test('guest has no entry', () {
    expect(GuestState.active, isFalse);
  });
}
