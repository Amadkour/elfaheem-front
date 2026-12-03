// A mouse click held for 150 ms (a normal human click) must still press the login button (web bug, 2026-12-03).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/providers.dart';
import 'package:flutter_education_app/design/app_hscroll.dart';
import 'package:flutter_education_app/features/auth/login_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';

void main() {
  for (final hold in [0, 150]) {
    testWidgets('login button: a mouse click held $hold ms signs in', (tester) async {
      tester.view.physicalSize = const Size(1260, 1266);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
      SharedPreferences.setMockInitialValues({});
      mockRequestPlugins();
      final storage = await StorageService.getInstance();
      final api = FakeApi({'POST /api/v1/auth/login': (_) => throw Exception('stop')});
      api.install();
      addTearDown(api.uninstall);
      await tester.pumpWidget(MultiProvider(
        providers: appProviders(storage: storage, api: ApiClient()),
        child: ThemeConfigScope(
          provider: ThemeConfigProvider(api: ApiClient()),
          child: const MaterialApp(scrollBehavior: AppScrollBehavior(), home: LoginScreen()),
        ),
      ));
      await tester.pump(const Duration(seconds: 2));
      final fields = find.byType(EditableText);
      await tester.enterText(fields.at(0), 'engy');
      await tester.enterText(fields.at(1), 'Secret-pass-1');
      await tester.pump(const Duration(milliseconds: 300));
      final btn = find.byType(FilledButton).first;
      final g = await tester.startGesture(tester.getCenter(btn), kind: PointerDeviceKind.mouse);
      for (var t = 0; t < hold; t += 16) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await tester.pump(const Duration(milliseconds: 500));
      expect(api.calls.where((c) => c.path.endsWith('/auth/login')), isNotEmpty);
    });
  }
}
