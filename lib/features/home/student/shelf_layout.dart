// lib/features/home/student/shelf_layout.dart — how the home bookcase stands its books (student, teacher): upright
// spines ('vertical', the default) or lying face-out covers ('horizontal', «وضع الكتب بالعرض», the way My courses
// shows them). One choice per person, kept on this device (SharedPreferences `shelf_layout.<userId>`): the server
// has no merging preference PATCH, so nothing is sent. Every bookcase listens to [ShelfLayout.instance].
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_education_app/core/offline/sync/outbox.dart' show savedUserId;
import 'package:shared_preferences/shared_preferences.dart';

/// The bookcase's layout: `true` = the books lie face-out (horizontal).
class ShelfLayout extends ValueNotifier<bool> {
  ShelfLayout._() : super(false);

  static final ShelfLayout instance = ShelfLayout._();

  /// The stored values.
  static const vertical = 'vertical', horizontal = 'horizontal';

  static String keyFor(int? userId) => 'shelf_layout.${userId ?? 0}';

  int? _loadedFor;
  bool _loading = false;

  /// Reads the signed-in person's choice once per person (cheap after the first call).
  Future<void> ensureLoaded() async {
    if (_loading) return;
    _loading = true;
    try {
      final uid = await savedUserId();
      if (_loadedFor == (uid ?? 0)) return;
      final p = await SharedPreferences.getInstance();
      _loadedFor = uid ?? 0;
      value = p.getString(keyFor(uid)) == horizontal;
    } catch (_) {
      // no storage (tests, a private window): keep the default
    } finally {
      _loading = false;
    }
  }

  /// Sets and keeps the layout.
  Future<void> set(bool lying) async {
    value = lying;
    try {
      final uid = await savedUserId();
      _loadedFor = uid ?? 0;
      await (await SharedPreferences.getInstance()).setString(keyFor(uid), lying ? horizontal : vertical);
    } catch (_) {}
  }

  @visibleForTesting
  void resetForTest() {
    _loadedFor = null;
    value = false;
  }
}
