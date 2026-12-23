// The visible reload (D-2862, lib/design/app_reload.dart): a refresh in a kit header, the shell's bar or a pull shows
// the page's loading look over the body, keeps the body's state, waits for the requests the callback only started,
// stands at least AppMotion.reloadMin, and lays out at 320x640 and 1400x900 in Arabic and English.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/net_activity.dart';
import 'package:flutter_education_app/design/app_header.dart';
import 'package:flutter_education_app/design/app_refresh.dart';
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _loading = ValueKey('app.reload.loading');

/// A page with a header refresh whose data changes on every load.
class _Page extends StatefulWidget {
  const _Page({required this.load, this.pull = false});

  final Future<void> Function(_PageState page) load;
  final bool pull;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  int version = 1;
  final field = TextEditingController();

  void bump() => setState(() => version++);

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = ListView(children: [
      Text('data v$version'),
      TextField(controller: field),
    ]);
    return BasePage(
      appBar: AppHeader(title: 'Page', onRefresh: () => widget.load(this)),
      child: widget.pull ? AppRefresh(onRefresh: () => widget.load(this), child: list) : list,
    );
  }
}

Future<void> _tapRefresh(WidgetTester t) async {
  await t.tap(find.byIcon(Icons.refresh_rounded));
  await t.pump();
}

void main() {
  setUp(() => AppConfig.lang = 'ar');

  testWidgets('a header refresh shows the loading look, then the fresh data, and keeps the body\'s state',
      (t) async {
    await t.pumpWidget(layoutHost(_Page(load: (p) async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      p.bump();
    }), scaffold: false));
    await t.enterText(find.byType(TextField), 'typed');
    expect(find.byKey(_loading), findsNothing);

    await _tapRefresh(t);
    expect(find.byKey(_loading), findsOneWidget, reason: 'the skeleton stands over the body');

    // the data is in after 100 ms, but the look stays for the minimum so it never just flickers
    await t.pump(const Duration(milliseconds: 150));
    expect(find.byKey(_loading), findsOneWidget);

    await t.pump(AppMotion.reloadMin);
    await t.pumpAndSettle();
    expect(find.byKey(_loading), findsNothing);
    expect(find.text('data v2'), findsOneWidget);
    expect(find.text('typed'), findsOneWidget, reason: 'the body was hidden, not rebuilt');
  });

  testWidgets('a callback that only starts its load keeps the look until the request is answered', (t) async {
    await t.pumpWidget(layoutHost(_Page(load: (p) async {
      // fire and forget: returns at once, the answer comes 1 s later
      unawaited(NetActivity.track(() => Future<void>.delayed(const Duration(seconds: 1))).then((_) => p.bump()));
    }), scaffold: false));

    await _tapRefresh(t);
    await t.pump(const Duration(milliseconds: 800));
    expect(find.byKey(_loading), findsOneWidget, reason: 'past the minimum, the request is still out');
    expect(find.text('data v1'), findsOneWidget);

    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    expect(find.byKey(_loading), findsNothing);
    expect(find.text('data v2'), findsOneWidget);
  });

  testWidgets('a pull to refresh shows the same look', (t) async {
    var calls = 0;
    await t.pumpWidget(layoutHost(_Page(pull: true, load: (p) async => calls++), scaffold: false));
    t.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show();
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(calls, 1);
    expect(find.byKey(_loading), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(find.byKey(_loading), findsNothing);
  });

  testWidgets('Reduce motion: the look still shows, and its shimmer is parked', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await t.pumpWidget(layoutHost(_Page(load: (p) async {}), scaffold: false));
    await _tapRefresh(t);
    expect(find.byKey(_loading), findsOneWidget);
    double fade() => t.widget<FadeTransition>(find.descendant(of: find.byKey(_loading), matching: find.byType(FadeTransition)).first).opacity.value;
    final first = fade();
    await t.pump(const Duration(milliseconds: 200));
    expect(fade(), first, reason: 'the shimmer stands still under Reduce motion');
    await t.pump(AppMotion.reloadMin);
    await t.pump();
    expect(find.byKey(_loading), findsNothing);
  });

  testWidgets('the loading look lays out on every size', (t) async {
    await expectNoLayoutErrors(
      t,
      () => _Page(load: (p) => Future<void>.delayed(const Duration(seconds: 1))),
      scaffold: false,
      act: (t) async {
        await _tapRefresh(t);
        expect(find.byKey(_loading), findsOneWidget);
      },
    );
    await t.pump(const Duration(seconds: 2));
  });
}
