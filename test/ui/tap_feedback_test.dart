// Loading from the first press (D-1937): every kit control whose handler returns a Future shows its busy state on the
// next frame, ignores taps while it runs (no duplicate request), and comes back after success AND after an error
// (the error still reaches the tap's zone). Plus the busy states at 320 / 1400, ar + en, textScaler 1.3.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/org/org_page_header.dart' show OrgHeaderButton;
import 'package:flutter_education_app/features/org/org_page_kit.dart' show OrgPrimaryAction, OrgPrimaryButton;
import 'package:flutter_education_app/utils/widget/outline_button.dart';
import 'package:flutter_education_app/utils/widget/app_loading_indicator.dart';
import 'package:flutter_education_app/utils/widget/primary_button.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _wait = Duration(seconds: 2);

typedef _Build = Widget Function(AppAsyncCallback onTap);

/// One control: [build] wires the handler, [target] is what a finger taps, [spinner] finds the busy look.
Future<void> _check(WidgetTester tester, _Build build, Finder target, Finder spinner, {Finder? box}) async {
  final control = box ?? target;
  var calls = 0;
  var fail = false;
  Future<void> action() async {
    calls++;
    await Future<void>.delayed(_wait);
    if (fail) throw StateError('server said no');
  }

  await tester.pumpWidget(layoutHost(Center(child: build(action)), scale: 1));
  expect(spinner, findsNothing);
  final size = tester.getSize(control);

  // first press: busy on the very next frame, same size
  await tester.tap(target);
  await tester.pump();
  expect(calls, 1);
  expect(spinner, findsWidgets);
  expect(tester.getSize(control), size, reason: 'busy must not change the size');

  // a second press while busy is ignored
  await tester.tap(target, warnIfMissed: false);
  await tester.pump();
  expect(calls, 1);

  // success: back to idle, a new press runs again
  await tester.pump(_wait);
  await tester.pump();
  expect(spinner, findsNothing);
  expect(tester.takeException(), isNull);

  // error: busy clears, the error reaches the zone the tap ran in, the control works again
  fail = true;
  Object? caught;
  await runZonedGuarded(() => tester.tap(target), (e, _) => caught = e);
  await tester.pump();
  expect(calls, 2);
  expect(spinner, findsWidgets);
  await tester.pump(_wait);
  await tester.pump();
  expect(caught, isA<StateError>());
  expect(spinner, findsNothing);

  fail = false;
  await tester.tap(target);
  await tester.pump();
  expect(calls, 3);
  await tester.pump(_wait);
  await tester.pump();
  await tester.pumpWidget(const SizedBox());
}

void main() {
  setUp(() => AppConfig.lang = 'en');

  testWidgets('AppButton', (tester) async {
    await _check(tester, (f) => AppButton.primary(label: 'Save', onPressed: f), find.byType(AppButton),
        find.byType(AppBusySpinner));
  });

  testWidgets('AppIconButton', (tester) async {
    await _check(tester, (f) => AppIconButton(icon: Icons.refresh, tooltip: 'Reload', onPressed: f),
        find.byType(AppIconButton), find.byType(AppBusySpinner));
  });

  testWidgets('PrimaryButton', (tester) async {
    await _check(tester, (f) => SizedBox(width: 300, child: PrimaryButton(isLoading: false, label: 'Sign in', onPressed: f)),
        find.byType(PrimaryButton), find.byType(AppLoadingIndicator));
  });

  testWidgets('AppCard', (tester) async {
    await _check(tester, (f) => SizedBox(width: 300, child: AppCard(onTap: f, child: const Text('Open the course'))),
        find.text('Open the course'), find.byType(AppBusySpinner), box: find.byType(AppCard));
  });

  testWidgets('AppTile', (tester) async {
    await _check(tester, (f) => SizedBox(width: 300, child: AppTile(icon: Icons.book, title: 'Math', onTap: f)),
        find.text('Math'), find.byType(AppBusySpinner), box: find.byType(AppTile));
  });

  testWidgets('AppSettingsTile', (tester) async {
    await _check(tester, (f) => SizedBox(width: 300, child: AppSettingsTile(icon: Icons.lock, label: 'Password', onTap: f)),
        find.text('Password'), find.byType(AppBusySpinner), box: find.byType(AppSettingsTile));
  });

  testWidgets('AppChip', (tester) async {
    await _check(tester, (f) => AppChip(label: 'Math', icon: Icons.book, onTap: f), find.text('Math'),
        find.byType(AppBusySpinner), box: find.byType(AppChip));
  });

  testWidgets('AppChip without an icon keeps its width', (tester) async {
    await _check(tester, (f) => AppChip(label: 'Math', onTap: f), find.text('Math'), find.byType(AppBusySpinner),
        box: find.byType(AppChip));
  });

  testWidgets('AppActionCard', (tester) async {
    await _check(tester, (f) => SizedBox(width: 300, child: AppActionCard(icon: Icons.book, title: 'Plans', onTap: f)),
        find.text('Plans'), find.byType(AppBusySpinner), box: find.byType(AppActionCard));
  });

  testWidgets('OutlineButton', (tester) async {
    await _check(
        tester,
        (f) => SizedBox(
            width: 300, child: Row(children: [OutlineButton(label: 'Code', color: Colors.teal, icon: Icons.lock, onPressed: f)])),
        find.text('Code'),
        find.byType(AppBusySpinner),
        box: find.byType(OutlinedButton));
  });

  testWidgets('OrgPrimaryAction (button)', (tester) async {
    await _check(
        tester,
        (f) => OrgPrimaryButton(action: OrgPrimaryAction(icon: Icons.add, label: 'Add', onTap: f)),
        find.text('Add'),
        find.byType(AppBusySpinner),
        box: find.byType(FilledButton));
  });

  testWidgets('OrgHeaderButton', (tester) async {
    await _check(tester, (f) => OrgHeaderButton(icon: Icons.edit, label: 'Edit', onTap: f), find.text('Edit'),
        find.byType(AppBusySpinner), box: find.byType(OrgHeaderButton));
  });

  testWidgets('AppRowAction in a table row', (tester) async {
    var calls = 0;
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final never = Completer<void>();
    await tester.pumpWidget(layoutHost(SizedBox(
      width: 1000,
      height: 400,
      child: AppDataTable<String>(
        rows: const ['a'],
        rowId: (r) => r,
        columns: [AppTableColumn<String>.text(key: 'n', label: 'Name', text: (r) => r, primary: true)],
        rowActions: (r) => [AppRowAction(icon: Icons.delete, label: 'Del', onTap: () { calls++; return never.future; })],
      ),
    )));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.delete));
    await tester.pump();
    expect(find.byType(AppBusySpinner), findsOneWidget);
    await tester.tap(find.byType(AppBusySpinner), warnIfMissed: false);
    await tester.pump();
    expect(calls, 1);
  });

  testWidgets('AppAsyncTap on a raw button', (tester) async {
    await _check(
        tester,
        (f) => AppAsyncTap(
              onTap: f,
              builder: (busy, run) => TextButton(
                onPressed: run,
                child: SizedBox(
                  width: AppTouch.primary,
                  height: AppIconSize.md,
                  child: Center(child: busy ? const AppBusySpinner(size: AppIconSize.sm) : const Text('Join')),
                ),
              ),
            ),
        find.byType(TextButton),
        find.byType(AppBusySpinner));
  });

  testWidgets('a plain VoidCallback never shows busy', (tester) async {
    var taps = 0;
    await tester.pumpWidget(layoutHost(Center(child: AppButton.primary(label: 'Go', onPressed: () => taps++))));
    await tester.tap(find.byType(AppButton));
    await tester.pump();
    await tester.tap(find.byType(AppButton));
    await tester.pump();
    expect(taps, 2);
    expect(find.byType(AppBusySpinner), findsNothing);
  });

  testWidgets('Reduce motion: the busy ring stands still', (tester) async {
    await tester.pumpWidget(layoutHost(const MediaQuery(
        data: MediaQueryData(disableAnimations: true), child: Center(child: AppBusySpinner()))));
    final ring = tester.widget<CircularProgressIndicator>(find.byType(CircularProgressIndicator));
    expect(ring.value, isNotNull);
  });

  testWidgets('busy states lay out on every size', (tester) async {
    final never = Completer<void>();
    await expectNoLayoutErrors(
      tester,
      () => ListView(padding: const EdgeInsets.all(AppSpace.md), children: [
        const AppButton(label: 'Save the changes for every student now', onPressed: null, busy: true, expand: true),
        const AppIconButton(icon: Icons.refresh, tooltip: 'Reload', onPressed: null, busy: true),
        AppCard(onTap: () {}, busy: true, title: 'A long card title that wraps on a phone', child: const Text('Body')),
        AppTile(icon: Icons.book, title: 'A long tile title that wraps on a narrow phone', onTap: () {}, busy: true,
            trailing: const Icon(Icons.chevron_right)),
        AppTile(icon: Icons.book, title: 'No trailing', subtitle: 'Exponential functions', onTap: () {}, busy: true),
        AppSettingsTile(icon: Icons.lock, label: 'Change the password of this account', onTap: () => never.future),
        AppSettingsTile(icon: Icons.logout, label: 'Sign out', danger: true, onTap: () => never.future),
      ]),
      act: (tester) async {
        for (final e in find.byType(AppSettingsTile).evaluate().toList()) {
          await tester.tap(find.byWidget(e.widget), warnIfMissed: false);
        }
        await tester.pump();
        expect(find.byType(AppBusySpinner), findsWidgets);
      },
    );
  });
}
