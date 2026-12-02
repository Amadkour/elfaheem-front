// D-1936: a tap that needs a deferred web part shows that it is working. Calling `x.loadLibrary()` directly, or
// awaiting `loadDeferred(` in tap code, gave no feedback while the part downloaded (people tapped again and opened
// the page twice). Tap code goes through `loadDeferredShown` (or pushes a `DeferredPage` at once); AppNavigator's
// `_deferred(` must stay on top of it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Files allowed to await `loadDeferred(` directly, with the reason.
const Map<String, String> _loadDeferredAllowed = {
  'lib/core/routing/deferred_screens.dart': 'the helpers themselves (DeferredPage, DeferredSlot, the shown loader, prefetch)',
  'lib/features/games/core/deferred_hold.dart': 'the game round is held with its own loading state while the part loads',
  'lib/design/master_detail/student_detail.dart': 'loaded by the detail view while it already shows its own loading state',
};

void main() {
  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .map((f) => (f.path.replaceAll(r'\', '/'), f.readAsStringSync()))
      .toList();

  test('no direct loadLibrary() call', () {
    final bad = [
      for (final (path, src) in files)
        if (RegExp(r'\.loadLibrary\(\)').hasMatch(src.split('\n').where((l) => !l.trimLeft().startsWith('//')).join('\n')))
          path,
    ];
    expect(bad, isEmpty, reason: 'use loadDeferredShown(id, lib.loadLibrary) or a DeferredPage');
  });

  test('tap code awaits loadDeferredShown, not loadDeferred', () {
    final bad = [
      for (final (path, src) in files)
        if (!_loadDeferredAllowed.containsKey(path) && RegExp(r'await\s+loadDeferred\(').hasMatch(src)) path,
    ];
    expect(bad, isEmpty, reason: 'loadDeferredShown gives the tap a progress bar and drops a second tap');
    for (final path in _loadDeferredAllowed.keys) {
      expect(files.any((f) => f.$1 == path), isTrue, reason: '$path is gone: drop it from the allowlist');
    }
  });

  test("AppNavigator's _deferred goes through the progress helper", () {
    final src = File('lib/utils/widget/app_navigator.dart').readAsStringSync();
    final body = RegExp(r'static Future<T> _deferred<T>\([^)]*\)[^{]*\{([^}]*)\}').firstMatch(src);
    expect(body, isNotNull, reason: '_deferred is gone: point this test at its replacement');
    expect(body!.group(1), contains('loadDeferredShown('));
    expect(body.group(1), isNot(contains('await loadDeferred(')));
  });
}
