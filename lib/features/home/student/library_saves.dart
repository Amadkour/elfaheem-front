// lib/features/home/student/library_saves.dart — "Add to my library" (home v2): a student saves a course, a study
// subject or a store book to "My library" without owning it yet; the home's bookcase and the cabinet then show it
// after the owned ones, with a "Saved" mark.
//
//   LibrarySaves.instance   the saved ids (GET /api/v1/me/library/saves, loaded once per screen that shows a toggle)
//                           and the optimistic toggle (PUT / DELETE /api/v1/me/library/{kind}/{id}): the button
//                           flips at once, a failure flips it back and says so (showAppNotice); a change refreshes
//                           /me/home (MeHomeService), whose `library_saved` block fills the shelf.
//   LibrarySaveToggle       the button itself, plain values (what the layout harness tests).
//   LibrarySaveButton       the toggle wired to LibrarySaves; draws nothing for a guest or for anyone but a student.
//
// kind = course (a learning course or a study subject) | book (a store item).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:provider/provider.dart';

/// One item of /me/home's `library_saved` (plain values): a saved course / study subject (kind course) or store
/// book (kind book) the student does not own or attend yet.
class HomeSavedItem {
  const HomeSavedItem({required this.kind, required this.id, required this.title, this.programKind = 'course', this.byline = ''});

  /// course | book.
  final String kind;
  final int id;
  final String title;

  /// course | subject | quran (courses).
  final String programKind;

  /// The teacher (a course) or the writer (a book); '' when none.
  final String byline;

  bool get isCourse => kind == 'course';

  /// null for a malformed entry (no id, no title, an unknown kind).
  static HomeSavedItem? fromHome(Map<String, dynamic> j) {
    final kind = j['kind'];
    final id = j['id'];
    if ((kind != 'course' && kind != 'book') || id is! num || id <= 0) return null;
    String s(Object? v) => v is String ? v.trim() : '';
    final ar = s(j['name_ar']), en = s(j['name_en']);
    final title = AppConfig.lang == 'ar' ? (ar.isNotEmpty ? ar : en) : (en.isNotEmpty ? en : ar);
    if (title.isEmpty) return null;
    final pk = j['program_kind'];
    return HomeSavedItem(
      kind: '$kind',
      id: id.toInt(),
      title: title,
      programKind: pk == 'subject' || pk == 'quran' ? '$pk' : 'course',
      byline: s(kind == 'course' ? j['teacher_name'] : j['author']),
    );
  }

  /// Every well-formed item of [raw], in its order.
  static List<HomeSavedItem> listOf(List<Map<String, dynamic>> raw) => [for (final j in raw) ?fromHome(j)];
}

class LibrarySaves extends ChangeNotifier {
  LibrarySaves._(this._apiOverride);

  static final LibrarySaves instance = LibrarySaves._(null);

  /// A store of its own over [api] (tests).
  @visibleForTesting
  factory LibrarySaves.forTest(ApiClient api) => LibrarySaves._(api);

  final ApiClient? _apiOverride;
  ApiClient get _api => _apiOverride ?? ApiClient();

  final Set<String> _saved = {};
  final Set<String> _busy = {};
  Future<void>? _loading;

  static String _key(String kind, int id) => '$kind:$id';

  bool isSaved(String kind, int id) => _saved.contains(_key(kind, id));
  bool isBusy(String kind, int id) => _busy.contains(_key(kind, id));

  /// The saved ids from the server (one call; calls made while it runs share it). A failure keeps what is known.
  Future<void> load() => _loading ??= _fetch().whenComplete(() => _loading = null);

  Future<void> _fetch() async {
    try {
      final r = await _api.get('/api/v1/me/library/saves');
      if (r is! Map) return;
      final next = <String>{};
      for (final kind in const ['course', 'book']) {
        final ids = r[kind];
        if (ids is List) {
          for (final x in ids) {
            if (x is num) next.add(_key(kind, x.toInt()));
          }
        }
      }
      // a toggle still on its way keeps the state the student just chose
      for (final k in _busy) {
        if (_saved.contains(k)) {
          next.add(k);
        } else {
          next.remove(k);
        }
      }
      _saved
        ..clear()
        ..addAll(next);
      notifyListeners();
    } catch (_) {
      // the toggle still works; it starts from "not saved"
    }
  }

  /// Saves or removes [kind] [id] at once, then asks the server. Returns the state the item ends in.
  Future<bool> toggle(String kind, int id) async {
    final k = _key(kind, id);
    if (_busy.contains(k)) return _saved.contains(k);
    final want = !_saved.contains(k);
    _busy.add(k);
    want ? _saved.add(k) : _saved.remove(k);
    notifyListeners();
    try {
      if (want) {
        await _api.put('/api/v1/me/library/$kind/$id');
      } else {
        await _api.delete('/api/v1/me/library/$kind/$id');
      }
      MeHomeService.instance.refresh();
    } catch (e) {
      want ? _saved.remove(k) : _saved.add(k);
      final err = ApiException.from(e);
      showAppNotice(err.code == null ? 'hv2_lib_failed'.tr : apiErrorText(err), error: true);
    } finally {
      _busy.remove(k);
      notifyListeners();
    }
    return _saved.contains(k);
  }
}

/// "Add to my library" / "In your library": a bookmark that fills once saved. Plain values.
class LibrarySaveToggle extends StatelessWidget {
  const LibrarySaveToggle({super.key, required this.saved, required this.onTap, this.busy = false, this.expand = false});

  final bool saved, busy;

  /// Null = disabled.
  final VoidCallback? onTap;

  /// As wide as its column (the store page's buttons).
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final label = saved ? 'hv2_lib_in'.tr : 'hv2_lib_add'.tr;
    final button = saved
        ? AppButton.tonal(
            key: const ValueKey('library.save.on'),
            label: label,
            icon: Icons.bookmark_added_rounded,
            expand: expand,
            onPressed: busy ? null : onTap,
          )
        : AppButton.secondary(
            key: const ValueKey('library.save.off'),
            label: label,
            icon: Icons.bookmark_add_outlined,
            expand: expand,
            onPressed: busy ? null : onTap,
          );
    return Semantics(toggled: saved, child: button);
  }
}

/// [LibrarySaveToggle] wired to [LibrarySaves.instance]; nothing for a guest or for anyone but a student.
class LibrarySaveButton extends StatefulWidget {
  const LibrarySaveButton({super.key, required this.kind, required this.id, this.expand = false});

  /// course | book.
  final String kind;
  final int id;
  final bool expand;

  @override
  State<LibrarySaveButton> createState() => _LibrarySaveButtonState();
}

class _LibrarySaveButtonState extends State<LibrarySaveButton> {
  bool _student = false;

  @override
  void initState() {
    super.initState();
    try {
      _student = context.read<MyAuthProvider>().isStudent;
    } catch (_) {
      _student = false;                  // no signed-in account here
    }
    if (_student && !GuestState.active) LibrarySaves.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    if (!_student || GuestState.active || widget.id <= 0) return const SizedBox.shrink();
    final store = LibrarySaves.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => LibrarySaveToggle(
        saved: store.isSaved(widget.kind, widget.id),
        busy: store.isBusy(widget.kind, widget.id),
        expand: widget.expand,
        onTap: () => store.toggle(widget.kind, widget.id),
      ),
    );
  }
}
