// Layout checks (320x640 and 1400x900, ar / en, text scale 1.3) of the super admin's ads pieces, group A2x-e
// (SupAds 091–096): the ad card (waiting and live), the approve / paid sheet, the teacher ads settings, the ad editor
// and the message-to-everyone page.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/admin/admin_send_message_page.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_e_ads.dart';
import 'package:flutter_education_app/features/ads/admin_ad_editor_page.dart';
import 'package:flutter_education_app/features/ads/ads_pages.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../support/fake_api.dart';
import '../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../support/redesign/a2x_e_ads_fakes.dart';
import '../layout_harness.dart';

void main() {
  late StorageService storage;

  setUpAll(() {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    final extra = File('docs/redesign/strings/a2e_ads.json');
    if (extra.existsSync()) translation.addAll(jsonDecode(extra.readAsStringSync()) as Map<String, dynamic>);
  });

  setUp(() async {
    storage = await a1SignIn(role: 'super-admin');
    mockRequestPlugins();
    final fake = FakeApi(a2eAdsRoutes(), latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
  });

  Widget host(Widget child) => MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => MyAuthProvider(storage: storage)),
          ChangeNotifierProvider(create: (_) => LangProvider(storage: storage)),
        ],
        child: child,
      );

  testWidgets('ad cards', (t) => expectNoLayoutErrors(
        t,
        () => ListView(children: [
          for (final a in a2eAds())
            SupAdCard(ad: a, onOpen: () {}, onApprove: () {}, onReject: () {}, onDelete: () {}),
        ]),
      ));

  testWidgets('approve sheet', (t) => expectNoLayoutErrors(
        t,
        () => SingleChildScrollView(
          child: SupAdApproveView(ad: a2eAds().first, paid: true, onPaid: (_) {}, onConfirm: () {}, onCancel: () {}),
        ),
      ));

  testWidgets('settings sheet', (t) => expectNoLayoutErrors(
        t,
        () => SingleChildScrollView(
          child: SupAdSettingsView(
            enabled: true,
            approval: false,
            price: TextEditingController(text: '15'),
            days: TextEditingController(text: '30'),
            priceError: 'Enter a valid price (0 = free)',
            onEnabled: (_) {},
            onApproval: (_) {},
            onSave: () {},
            onCancel: () {},
          ),
        ),
      ));

  testWidgets('ads list page', (t) => expectNoLayoutErrors(t, () => host(const AdminAdsPage()), scaffold: false, frames: 12));

  testWidgets('ad editor', (t) => expectNoLayoutErrors(
        t,
        () => host(AdminAdEditorPage(ad: a2eAds()[1], courses: const [{'id': 21, 'title': 'Physics'}])),
        scaffold: false,
        frames: 8,
      ));

  testWidgets('new ad', (t) => expectNoLayoutErrors(t, () => host(const AdminAdEditorPage(courses: [])), scaffold: false, frames: 8));

  testWidgets('message to everyone', (t) => expectNoLayoutErrors(t, () => host(const AdminSendMessagePage()), scaffold: false, frames: 12));
}
