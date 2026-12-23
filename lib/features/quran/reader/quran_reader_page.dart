// lib/features/quran/reader/quran_reader_page.dart — the Quran reader: one surah, one page of the mushaf or one juz.
//
//   QuranReaderPage   loads the passage, the reciters (GET /games/reciters) and, on the first Play, the same passage with
//                     the reciter's audio; next / previous and the contents switch IN PLACE, never a second reader
//   QuranReaderView   plain values + a PathPlayer: the hero, the tools card (reciter, text size) riding up over it, the
//                     text card, then the audio bar. Focus: only the page, over the WHOLE window (a route of the
//                     root navigator, so a wide shell's sidebar and top bar are covered); a tap shows the controls.
//                     The ayah being recited wears its short meaning (quran_meanings.dart): beside the page in a
//                     wide focus, under the ayah elsewhere. A tap on it stops the recitation and opens the full
//                     explanation, which stays until Continue.
//                     The page wears one of four colours (QuranPaper)
//
// HARD RULE (hubs/quran_hub.dart): the text is drawn by `AyahText` exactly as the server sends it and by nothing else;
// the ayah's number is a drawn mark. The answer's `basmala` stands above an ayah with `basmala: true`, and the source is
// named under the text. No red, no shake here.
//
// The list is built AROUND the asked ayah (a two-way scroll view), so a continued surah opens on it without measuring
// the ayat before it. Where the person stopped and the text size: quran_place.dart.
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/chrome_button.dart' show ChromeIconButton;
import 'package:flutter_education_app/features/games/bases/stage_kit.dart' show quranFontGate;
import 'package:flutter_education_app/features/games/core/game_audio.dart';
import 'package:flutter_education_app/features/games/paths/path_kit.dart';
import 'package:flutter_education_app/features/games/paths/path_player.dart';
import 'package:flutter_education_app/features/games/paths/paths_api.dart' show PathAyah;
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/hubs/sources_page.dart' show QuranSourceLine;
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/quran/quran_api.dart' show quranOff;
import 'package:flutter_education_app/features/quran/quran_routes.dart';
import 'package:flutter_education_app/features/rag/app_assistant.dart' show AppAssistant;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'quran_index_page.dart' show quranReadFailure, quranUnavailable;
import 'quran_meanings.dart';
import 'quran_place.dart';

String _reciterName(GameReciter r) =>
    AppConfig.lang == 'ar' ? (r.nameAr.isEmpty ? r.nameEn : r.nameAr) : (r.nameEn.isEmpty ? r.nameAr : r.nameEn);

/// [a] for the shared text and player widgets, character for character.
PathAyah quranPathAyah(QuranAyah a, {RecitationSegment? audio}) =>
    PathAyah(surah: a.surah, ayah: a.ayah, text: a.text, checksum: a.checksum, audio: audio);

class QuranReaderPage extends StatefulWidget {
  const QuranReaderPage({super.key, required this.place, this.api, this.audio, this.meanings});

  final QuranPlace place;
  final QuranHubApi? api;
  final QuranMeaningsApi? meanings;
  final GameAudio? audio;

  @override
  State<QuranReaderPage> createState() => _QuranReaderPageState();
}

class _QuranReaderPageState extends State<QuranReaderPage> {
  late final QuranHubApi _api = widget.api ?? QuranHubApi();
  late final QuranMeaningsApi _meaningsApi = widget.meanings ?? QuranMeaningsApi();
  late final PathPlayer _player = PathPlayer(audio: widget.audio);
  late final String? _owner;
  late QuranPlace _place = widget.place;
  int? _step;
  QuranPaper? _paper;
  bool _focus = false;

  /// The focus page lives in the root navigator: it is rebuilt from here through [_tick].
  Route<void>? _focusRoute;
  final _tick = ValueNotifier<int>(0);

  QuranMeanings _meanings = const QuranMeanings();

  /// The ayah whose explanation is open (an index of the passage), and whether closing it goes on reciting.
  int? _tafsirAt;
  QuranTafsir? _tafsir;
  Object? _tafsirError;
  bool _tafsirResume = false;

  QuranSurahIndex? _index;
  QuranPassage? _passage;
  Object? _error;
  int _seq = 0;

  List<GameReciter> _reciters = const [];
  String? _reciter;
  bool _audioBusy = false;

  @override
  void initState() {
    super.initState();
    _owner = QuranReading.ownerOf(context);
    _step = QuranReading.sizeOf(_owner);
    _paper = QuranReading.paperOf(_owner);
    _restore();
    if (quranOff()) return;
    _load();
    _loadIndex();
    _loadReciters();
  }

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _tick.value++;
  }

  @override
  void dispose() {
    if (_focus) _chrome(false);
    final r = _focusRoute;
    _focusRoute = null;
    if (r != null && r.isActive) r.navigator?.removeRoute(r);
    _player.dispose();
    _tick.dispose();
    super.dispose();
  }

  /// Focus hides the app's own chrome too: the system bars on a phone and the assistant's bubble.
  void _chrome(bool focus) {
    focus ? AppAssistant.hide() : AppAssistant.release();
    if (!kIsWeb) unawaited(SystemChrome.setEnabledSystemUIMode(focus ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge).catchError((Object _) {}));
  }

  void _setFocus(bool on) {
    if (on == _focus) return;
    _chrome(on);
    setState(() => _focus = on);
    final was = _focusRoute;
    _focusRoute = null;
    if (was != null && was.isActive) was.navigator?.removeRoute(was);
    if (!on) return;
    showAppNotice('hub_q_focus_hint'.tr);
    final keep = AppAreaScope.keeper(context);
    final route = PageRouteBuilder<void>(
      settings: const RouteSettings(name: '/quran/read/focus'),
      pageBuilder: (_, _, _) => keep(ListenableBuilder(listenable: _tick, builder: (context, _) => _focusPage(context))),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    );
    _focusRoute = route;
    // the system's back leaves the focus
    unawaited(Navigator.of(context, rootNavigator: true).push(route).then((_) {
      if (!mounted || _focusRoute != route) return;
      _focusRoute = null;
      _chrome(false);
      setState(() => _focus = false);
    }));
  }

  Widget _focusPage(BuildContext context) {
    final p = _passage;
    return Material(
      color: quranPaperColors(context, _paper).bg,
      child: SafeArea(child: p == null || p.ayat.isEmpty ? const AppListSkeleton(items: 6) : _reader(p, focus: true)),
    );
  }

  /// The text size of the last run (the place is the contents page's business, this one was just opened on one).
  Future<void> _restore() async {
    await QuranReading.restore(_owner);
    final s = QuranReading.sizeOf(_owner);
    final paper = QuranReading.paperOf(_owner);
    if (mounted && (_step == null && s != null || _paper == null && paper != null)) {
      setState(() {
        _step ??= s;
        _paper ??= paper;
      });
    }
  }

  Future<QuranPassage> _read(QuranPlace p, {String? reciter}) => switch (p.by) {
        QuranReadBy.surah => _api.surah(p.number, reciter: reciter),
        QuranReadBy.page => _api.page(p.number, reciter: reciter),
        QuranReadBy.juz => _api.juz(p.number, reciter: reciter),
      };

  Future<void> _load() async {
    final seq = ++_seq;
    setState(() {
      _passage = null;
      _error = null;
      _audioBusy = false;
      _meanings = const QuranMeanings();
      _tafsirAt = null;
      _tafsir = null;
      _tafsirError = null;
    });
    try {
      final r = await _read(_place);
      if (!mounted || seq != _seq) return;
      _player.load([for (final a in r.ayat) quranPathAyah(a)]);
      setState(() => _passage = r);
      if (_place.ayah == null && r.ayat.isNotEmpty) _stopped(r.ayat.first);
      unawaited(_loadMeanings(seq));
    } catch (e) {
      if (!mounted || seq != _seq) return;
      _setFocus(false);
      setState(() => _error = e);
    }
  }

  /// The short meanings of the passage: one request, and the reader reads on without them.
  Future<void> _loadMeanings(int seq) async {
    if (quranMeaningsOff()) return;
    try {
      final m = await _meaningsApi.passage(_place.by.name, _place.number);
      if (mounted && seq == _seq) setState(() => _meanings = m);
    } catch (_) {}
  }

  /// Opens the explanation of ayah [i]: the recitation stops and stays stopped until [_closeTafsir].
  Future<void> _openTafsir(int i) async {
    final p = _passage;
    if (p == null || i < 0 || i >= p.ayat.length) return;
    final a = p.ayat[i];
    if (_tafsirAt == null) _tafsirResume = _player.playing;
    unawaited(_player.pause());
    setState(() {
      _tafsirAt = i;
      _tafsir = null;
      _tafsirError = null;
    });
    try {
      final t = await _meaningsApi.tafsir(a.surah, a.ayah);
      if (mounted && _tafsirAt == i) setState(() => _tafsir = t);
    } catch (e) {
      if (mounted && _tafsirAt == i) setState(() => _tafsirError = e);
    }
  }

  void _closeTafsir() {
    if (_tafsirAt == null) return;
    final resume = _tafsirResume;
    setState(() {
      _tafsirAt = null;
      _tafsir = null;
      _tafsirError = null;
      _tafsirResume = false;
    });
    if (resume) unawaited(_player.play());
  }

  /// The surahs' names for the title and the neighbours' buttons (the passage has its own: a failure costs nothing).
  Future<void> _loadIndex() async {
    try {
      final r = await _api.surahs();
      if (mounted) setState(() => _index = r);
    } catch (_) {}
  }

  /// No list (a guest, the games are off, offline) = no audio bar: the reader is for reading first.
  Future<void> _loadReciters() async {
    if (GuestState.active) return;
    try {
      final l = await _player.audio.loadReciters();
      if (!mounted || l.items.isEmpty) return;
      final keys = {for (final r in l.items) r.key};
      setState(() {
        _reciters = l.items;
        _reciter = [l.effective, l.mine, l.defaultKey].where(keys.contains).firstOrNull ?? l.items.first.key;
      });
    } catch (_) {}
  }

  void _go(QuranPlace p) {
    unawaited(_player.pause());
    _place = p;
    _load();
  }

  Future<void> _contents() async {
    final p = await pickQuranPlace(context);
    if (p != null && mounted) _go(p);
  }

  void _test() {
    unawaited(_player.pause());
    openQuranTest(
        context, QuranTestScope.range(switch (_place.by) { QuranReadBy.surah => 'surah', QuranReadBy.page => 'pages', _ => 'juz' }, _place.number));
  }

  void _learn() {
    unawaited(_player.pause());
    final page = _place.by == QuranReadBy.page;
    openQuranLearn(context, surah: page ? null : _place.number, page: page ? _place.number : null);
  }

  /// Also where a view built later opens (leaving or entering the focus).
  void _stopped(QuranAyah a) {
    _place = _place.at(a.surah, a.ayah);
    QuranReading.stoppedAt(_owner, _place);
  }

  /// Plays from ayah [i]; the audio of the passage is asked for the first time it is needed.
  Future<void> _play(int i) async {
    final p = _passage, who = _reciter;
    if (p == null || who == null || _audioBusy) return;
    if (_tafsirAt != null) {
      // Play is a Continue too
      _tafsirResume = false;
      _closeTafsir();
    }
    if (!_player.hasAudio) {
      final seq = _seq;
      setState(() => _audioBusy = true);
      try {
        final r = await _read(_place, reciter: who);
        if (!mounted || seq != _seq || who != _reciter) return;
        final audio = {for (final a in r.ayat) a.ref: a.audio};
        _player.load([for (final a in p.ayat) quranPathAyah(a, audio: audio[a.ref])], reciter: who);
        if (!_player.hasAudio) {
          showAppNotice('hub_q_no_audio'.tr, error: true);
          return;
        }
      } catch (e) {
        if (mounted && seq == _seq) {
          showAppNotice(isConnectionFailure(e) ? needsConnectionText() : apiErrorText(ApiException.from(e)), error: true);
        }
        return;
      } finally {
        if (mounted && seq == _seq && who == _reciter) setState(() => _audioBusy = false);
      }
    }
    await _player.play(i);
  }

  Future<void> _setReciter(String key) async {
    final p = _passage;
    if (key == _reciter || p == null) return;
    final was = _player.playing, at = _player.current;
    setState(() {
      _reciter = key;
      _audioBusy = false;
    });
    unawaited(_player.audio.saveReciter(key).catchError((Object _) {})); // the student's own choice, kept on the server
    final seq = _seq;
    await _player.pause();
    if (!mounted || seq != _seq || key != _reciter) return;
    _player.load([for (final a in p.ayat) quranPathAyah(a)]);
    if (was && at != null) await _play(at);
  }

  @override
  Widget build(BuildContext context) {
    final p = _passage, e = _error;
    final off = quranOff();
    return SdArea(
      area: AppArea.quran,
      child: BasePage(
        width: AppWidth.reading,
        appBar: ScreenAppBar(
          title: quranPlaceTitle(_place, _index),
          helpPageId: 'quran.reader',
          actions: [
            if (!off)
              ChromeIconButton(key: const ValueKey('quran.read.contents'), icon: Icons.toc_rounded, label: 'hub_q_index'.tr, onTap: _contents),
          ],
        ),
        child: SafeArea(
          child: off
              ? quranUnavailable()
              : e != null
                  ? quranReadFailure(e, _load)
                  : p == null
                      ? const AppListSkeleton(items: 6)
                      : p.ayat.isEmpty
                          ? AppEmpty(
                              icon: Icons.menu_book_outlined,
                              title: 'hub_q_empty'.tr,
                              message: 'hub_q_empty_sub'.tr,
                              actionLabel: 'hub_q_index'.tr,
                              onAction: _contents,
                            )
                          // in focus the page is drawn by the root navigator's route
                          : _focus
                              ? const SizedBox.expand()
                              : _reader(p, focus: false),
        ),
      ),
    );
  }

  Widget _reader(QuranPassage p, {required bool focus}) {
    final pages = _index?.pages ?? 604;
    return quranFontGate(QuranReaderView(
                              key: ValueKey(_seq),
                              place: _place,
                              passage: p,
                              index: _index,
                              player: _player,
                              sizeStep: _step,
                              onSize: (s) {
                                QuranReading.keepSize(_owner, s);
                                setState(() => _step = s);
                              },
                              paper: _paper,
                              onPaper: (x) {
                                QuranReading.keepPaper(_owner, x);
                                setState(() => _paper = x);
                              },
                              focus: focus,
                              onFocus: _setFocus,
                              meanings: _meanings,
                              tafsirAt: _tafsirAt,
                              tafsir: _tafsir,
                              tafsirError: _tafsirError,
                              tafsirResume: _tafsirResume,
                              onTafsir: _openTafsir,
                              onTafsirClose: _closeTafsir,
                              reciters: _reciters,
                              reciter: _reciter,
                              onReciter: _setReciter,
                              audioBusy: _audioBusy,
                              onPlay: _play,
                              onStopped: _stopped,
                              previous: _place.neighbour(-1, pages: pages),
                              next: _place.neighbour(1, pages: pages),
                              onGo: _go,
                              onTest: quranTestReady ? _test : null,
                              onLearn: quranLearnReady && _place.by != QuranReadBy.juz ? _learn : null,
                            ));
  }
}

class QuranReaderView extends StatefulWidget {
  const QuranReaderView({
    super.key,
    required this.place,
    required this.passage,
    required this.player,
    this.index,
    this.sizeStep,
    this.onSize,
    this.paper,
    this.onPaper,
    this.focus = false,
    this.onFocus,
    this.meanings = const QuranMeanings(),
    this.tafsirAt,
    this.tafsir,
    this.tafsirError,
    this.tafsirResume = false,
    this.onTafsir,
    this.onTafsirClose,
    this.reciters = const [],
    this.reciter,
    this.onReciter,
    this.audioBusy = false,
    this.onPlay,
    this.onStopped,
    this.previous,
    this.next,
    this.onGo,
    this.onTest,
    this.onLearn,
  });

  final QuranPlace place;
  final QuranPassage passage;
  final PathPlayer player;
  final QuranSurahIndex? index;

  /// An index into [QuranTextSize.steps] (null = by the window).
  final int? sizeStep;
  final ValueChanged<int>? onSize;

  /// The page's colour (null = the theme's card).
  final QuranPaper? paper;
  final ValueChanged<QuranPaper>? onPaper;

  /// Focus: only the page, full screen. A tap shows the controls (the audio bar, the page colours, the way out)
  /// and the next tap hides them. [onFocus] null = no focus button.
  final bool focus;
  final ValueChanged<bool>? onFocus;

  /// The short meanings of the passage; the ayah being recited wears its own. A tap on it calls [onTafsir] with
  /// the ayah's index, and the explanation panel ([tafsirAt] set; [tafsir] null = loading) stays until
  /// [onTafsirClose]. [tafsirResume]: closing goes on reciting.
  final QuranMeanings meanings;
  final int? tafsirAt;
  final QuranTafsir? tafsir;
  final Object? tafsirError;
  final bool tafsirResume;
  final ValueChanged<int>? onTafsir;
  final VoidCallback? onTafsirClose;

  /// Empty = no audio bar.
  final List<GameReciter> reciters;
  final String? reciter;
  final ValueChanged<String>? onReciter;
  final bool audioBusy;

  /// Plays from this ayah of the passage.
  final ValueChanged<int>? onPlay;

  /// The ayah at the top of the window when the scrolling ends, or the one being recited.
  final ValueChanged<QuranAyah>? onStopped;
  final QuranPlace? previous, next;
  final ValueChanged<QuranPlace>? onGo;

  /// A test over what is open, and its notes (null: not offered).
  final VoidCallback? onTest, onLearn;

  @override
  State<QuranReaderView> createState() => _QuranReaderViewState();
}

class _QuranReaderViewState extends State<QuranReaderView> {
  final _scroll = ScrollController();
  final _view = GlobalKey();
  final _foot = GlobalKey();
  final Map<int, GlobalKey> _keys = {};
  static const _center = ValueKey('quran.read.center');

  /// The row the list is built around: 0 = the top (hero), i + 1 = ayah i.
  late int _anchor = _startRow();
  int? _followed;

  /// In focus: whether the controls are on the page.
  bool _controls = false;

  /// A wide focus page: the meaning and the explanation stand beside the text, not inside it.
  bool _beside = false;

  /// The mouse is near the top edge: the leave button shows without a tap.
  bool _nearTop = false;

  /// Wide focus: where the meaning card stands, the top of its ayah inside the view (null = not placed yet).
  final _cardTop = ValueNotifier<double?>(null);
  final _card = GlobalKey(debugLabel: 'meaning card');

  void _toggleControls() => setState(() => _controls = !_controls);

  /// The X on the meaning: the text has the whole screen; an open explanation closes (the recitation goes on).
  void _hideMeaning() {
    final open = widget.tafsirAt != null;
    setState(() => QuranReading.keepMeaningOff(true));
    if (open) widget.onTafsirClose?.call();
  }

  /// The card follows its ayah: called after every frame that may have moved it, and while the text scrolls.
  void _placeCard() {
    if (!mounted || !_beside) return;
    final w = widget;
    final i = w.tafsirAt ?? w.player.current;
    final view = _box(_view), row = i == null ? null : _box(_keys[i]);
    if (view == null) return;
    // an ayah outside the built window keeps the card where it was
    if (row == null) return;
    final y = view.globalToLocal(row.localToGlobal(Offset.zero)).dy;
    final h = _box(_card)?.size.height ?? QuranMeaningDims.floatFallback;
    final top = y.clamp(AppSpace.md, (view.size.height - h - AppSpace.md).clamp(AppSpace.md, double.infinity)).toDouble();
    if (_cardTop.value == null || (top - _cardTop.value!).abs() >= 1) _cardTop.value = top;
  }

  List<QuranAyah> get _ayat => widget.passage.ayat;

  int _startRow() {
    final p = widget.place;
    if (p.ayah == null) return 0;
    final i = _ayat.indexWhere((a) => a.surah == (p.surah ?? a.surah) && a.ayah == p.ayah);
    return i <= 0 ? 0 : i + 1;
  }

  @override
  void initState() {
    super.initState();
    widget.player.addListener(_follow);
    _scroll.addListener(_placeCard);
    WidgetsBinding.instance.addPostFrameCallback((_) => _fillWindow());
  }

  @override
  void didUpdateWidget(QuranReaderView old) {
    super.didUpdateWidget(old);
    if (old.player != widget.player) {
      old.player.removeListener(_follow);
      widget.player.addListener(_follow);
    }
    if (old.focus != widget.focus) {
      _controls = false;
      _nearTop = false;
    }
  }

  @override
  void dispose() {
    widget.player.removeListener(_follow);
    _scroll.dispose();
    _cardTop.dispose();
    super.dispose();
  }

  RenderBox? _box(GlobalKey? k) {
    final r = k?.currentContext?.findRenderObject();
    return r is RenderBox && r.attached && r.hasSize ? r : null;
  }

  /// Started near the end: pull the text down so the window has no blank below the last row.
  void _fillWindow() {
    final view = _box(_view), foot = _box(_foot);
    if (!mounted || _anchor == 0 || view == null || foot == null || !_scroll.hasClients) return;
    final blank = view.size.height - view.globalToLocal(foot.localToGlobal(Offset(0, foot.size.height))).dy;
    if (blank > 0) _scroll.jumpTo((_scroll.offset - blank).clamp(_scroll.position.minScrollExtent, _scroll.position.maxScrollExtent));
  }

  /// Keeps the ayah being recited (or stepped to) in the window.
  void _follow() {
    final i = widget.player.current;
    if (i == null || i == _followed || i >= _ayat.length) return;
    _followed = i;
    widget.onStopped?.call(_ayat[i]);
    final ctx = _keys[i]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx, alignment: 0.3, duration: AppMotion.of(context).slow, curve: Curves.easeOutCubic);
      return;
    }
    // far from what is built: rebuild the list around it
    setState(() => _anchor = i + 1);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    WidgetsBinding.instance.addPostFrameCallback((_) => _fillWindow());
  }

  /// The first ayah still in the window when the scrolling ends.
  void _settled() {
    final view = _box(_view);
    if (view == null || widget.onStopped == null) return;
    for (var i = 0; i < _ayat.length; i++) {
      final row = _box(_keys[i]);
      if (row == null) continue;
      if (view.globalToLocal(row.localToGlobal(Offset(0, row.size.height))).dy > AppSpace.xl) {
        widget.onStopped!(_ayat[i]);
        return;
      }
    }
  }

  QuranSurahInfo? _surahInfo(int n) => widget.passage.surahs.where((s) => s.number == n).firstOrNull ?? widget.index?.surah(n);

  @override
  Widget build(BuildContext context) {
    final w = widget;
    return ListenableBuilder(
      listenable: w.player,
      builder: (context, _) => LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= AppWidth.phoneMax;
        final step = (w.sizeStep ?? (wide ? QuranTextSize.wide : QuranTextSize.phone)).clamp(0, QuranTextSize.steps.length - 1);
        // focus: the text takes the whole width
        final side = w.focus ? (wide ? AppSpace.lg : 0.0) : (box.maxWidth - AppWidth.reading.inside(box.maxWidth)) / 2;
        final n = _ayat.length;
        _beside = w.focus && wide;
        final at = !QuranReading.meaningOff && w.tafsirAt != null && w.tafsirAt! < n ? w.tafsirAt : null;
        final cur = w.player.current;
        // the meaning can be put away, and the text takes its room
        final hidden = QuranReading.meaningOff;
        final meaning = !hidden && cur != null && cur < n ? w.meanings.of(_ayat[cur].surah, _ayat[cur].ayah) : null;
        Widget tafsirPanel() => AyahTafsirPanel(
              ayah: _ayat[at!].ayah,
              tafsir: w.tafsir,
              error: w.tafsirError,
              onRetry: w.onTafsir == null ? null : () => w.onTafsir!(at),
              onDone: () => w.onTafsirClose?.call(),
              resume: w.tafsirResume,
              floating: _beside,
              onHide: _hideMeaning,
            );
        if (_beside) WidgetsBinding.instance.addPostFrameCallback((_) => _placeCard());
        // rows: 0 = the top, 1..n = the ayat, n + 1 = the end
        Widget row(int r) {
          if (r == 0) return w.focus ? const SizedBox(height: AppSpace.md) : _top(side, step);
          // focus is the text alone: no source line and no way to the next surah
          if (r == n + 1) return KeyedSubtree(key: _foot, child: w.focus ? const SizedBox(height: AppSpace.xl) : _end(side));
          return KeyedSubtree(key: _keys[r - 1] ??= GlobalKey(debugLabel: 'ayah ${r - 1}'), child: _ayah(r - 1, side, QuranTextSize.steps[step]));
        }

        final anchor = _anchor.clamp(0, n);
        final page = Column(children: [
          Expanded(
            child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            // every ayah is a labelled button that does the same: this one is for the finger on the page's blank
            excludeFromSemantics: true,
            onTap: w.focus ? _toggleControls : null,
            child: NotificationListener<ScrollEndNotification>(
              onNotification: (_) {
                // the rows take their new place in the next frame
                WidgetsBinding.instance
                  ..addPostFrameCallback((_) {
                    if (mounted) _settled();
                  })
                  ..ensureVisualUpdate();
                return false;
              },
              child: CustomScrollView(
                key: _view,
                controller: _scroll,
                center: _center,
                slivers: [
                  SliverList.builder(itemCount: anchor, itemBuilder: (_, i) => row(anchor - 1 - i)),
                  SliverList.builder(key: _center, itemCount: n + 2 - anchor, itemBuilder: (_, i) => row(anchor + i)),
                ],
              ),
            ),
            ),
          ),
          if (at != null && !_beside)
            SizedBox(height: box.maxHeight * QuranMeaningDims.sheetShare, child: tafsirPanel()),
          if (w.reciters.isNotEmpty && (!w.focus || _controls))
            _AudioBar(
                player: w.player,
                side: side,
                wide: wide,
                busy: w.audioBusy,
                by: w.place.by,
                onPlay: w.onPlay,
                onNext: w.next == null || w.onGo == null ? null : () => w.onGo!(w.next!),
                nextLabel: w.next == null ? null : (w.next!.by == QuranReadBy.surah && w.index != null ? quranPlaceTitle(w.next!, w.index) : 'hub_q_next'.tr)),
        ]);
        if (!w.focus) return page;
        final c = context.colors;
        final last = QuranTextSize.steps.length - 1;
        final panelW = (box.maxWidth * QuranMeaningDims.sideShare).clamp(QuranMeaningDims.sideMin, QuranMeaningDims.sideMax);
        // focus: the page's colour fills the screen; the controls come and go with a tap
        return ColoredBox(
          key: const ValueKey('quran.read.focus'),
          color: quranPaperColors(context, w.paper).bg,
          child: MouseRegion(
            onHover: (e) {
              final near = e.localPosition.dy <= QuranMeaningDims.nearTop;
              if (near != _nearTop) setState(() => _nearTop = near);
            },
            onExit: (_) {
              if (_nearTop) setState(() => _nearTop = false);
            },
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: Stack(children: [
            page,
            if (_controls || _nearTop)
              PositionedDirectional(
                top: AppSpace.xs,
                end: AppSpace.xs,
                child: Material(
                  color: c.cardBg,
                  shape: StadiumBorder(side: BorderSide(color: c.divider)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (_controls) ...[
                      if (w.onPaper != null) _PaperDots(value: w.paper, onChanged: w.onPaper!),
                      AppIconButton(
                        key: const ValueKey('quran.read.focus.size.less'),
                        icon: Icons.text_decrease_rounded,
                        tooltip: 'hub_q_size_less'.tr,
                        onPressed: step > 0 && w.onSize != null ? () => w.onSize!(step - 1) : null,
                      ),
                      AppIconButton(
                        key: const ValueKey('quran.read.focus.size.more'),
                        icon: Icons.text_increase_rounded,
                        tooltip: 'hub_q_size_more'.tr,
                        onPressed: step < last && w.onSize != null ? () => w.onSize!(step + 1) : null,
                      ),
                      ],
                      AppIconButton(
                        key: const ValueKey('quran.read.focus.exit'),
                        icon: Icons.close_rounded,
                        tooltip: 'hub_q_focus_exit'.tr,
                        onPressed: w.onFocus == null ? null : () => w.onFocus!(false),
                      ),
                    ]),
                    ),
                  ),
                ),
              ),
              ]),
            ),
            // beside the text: the meaning of the ayah being recited, or its explanation
            if (_beside && (at != null || meaning != null))
              SizedBox(
                key: const ValueKey('quran.read.beside'),
                width: panelW,
                // the card stands beside its ayah and glides to the next one
                child: ValueListenableBuilder<double?>(
                  valueListenable: _cardTop,
                  builder: (context, top, _) {
                    final motion = AppMotion.of(context);
                    final room = box.maxHeight - AppSpace.md * 2;
                    return Stack(children: [
                      AnimatedPositionedDirectional(
                        duration: top == null ? Duration.zero : motion.slow,
                        curve: Curves.easeOutCubic,
                        top: top ?? AppSpace.md,
                        start: AppSpace.sm,
                        end: AppSpace.md,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxHeight: room),
                          child: AnimatedSize(
                            key: _card,
                            duration: motion.slow,
                            curve: Curves.easeOutCubic,
                            alignment: AlignmentDirectional.topStart,
                            child: AnimatedSwitcher(
                              duration: motion.base,
                              layoutBuilder: (now, old) => Stack(alignment: AlignmentDirectional.topStart, children: [...old, ?now]),
                              child: KeyedSubtree(
                                key: ValueKey(at != null ? 'tafsir $at' : 'meaning $cur'),
                                child: Builder(
                                  builder: (_) => at != null
                                      ? SizedBox(height: room * QuranMeaningDims.floatShare, child: tafsirPanel())
                                      : SingleChildScrollView(
                                          child: AyahMeaningCard(
                                            meaning: meaning!,
                                            source: w.meanings.brief,
                                            roomy: true,
                                            onHide: _hideMeaning,
                                            onOpen: w.onTafsir == null ? null : () => w.onTafsir!(cur!),
                                          ),
                                        ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ]);
                  },
                ),
              ),
          ]),
          ),
        );
      }),
    );
  }

  /// The hero, with the tools card riding up over it.
  Widget _top(double side, int step) {
    final w = widget;
    final p = w.passage;
    final s = p.surah;
    final first = _ayat.first;
    final where = quranJoin([
      if (w.place.by != QuranReadBy.juz && first.juz != null) 'hub_q_juz_n'.tr.replaceAll('{n}', appDigits('${first.juz}')),
      if (w.place.by != QuranReadBy.page && first.page != null) 'hub_q_page_n'.tr.replaceAll('{n}', appDigits('${first.page}')),
    ]);
    final facts = s != null
        ? quranJoin([quranSurahFacts(s), where])
        : quranJoin([
            // a page or a juz: the surahs on it (the first and the last when there are many)
            if (p.surahs.length <= 3) for (final x in p.surahs) x.name.text else '${p.surahs.first.name.text} – ${p.surahs.last.name.text}',
            where,
          ]);
    return AppHeroOverlap(
      hero: AppHero(title: quranPlaceTitle(w.place, w.index ?? QuranSurahIndex(surahs: [?s])), subtitle: facts, wipe: false),
      body: Padding(
        padding: EdgeInsets.fromLTRB(side, 0, side, AppSpace.md),
        child: _ToolsCard(
            step: step,
            onSize: w.onSize,
            reciters: w.reciters,
            reciter: w.reciter,
            onReciter: w.onReciter,
            onTest: w.onTest,
            onLearn: w.onLearn,
            paper: w.paper,
            onPaper: w.onPaper,
            onFocus: w.onFocus == null ? null : () => w.onFocus!(true)),
      ),
    );
  }

  Widget _ayah(int i, double side, double size) {
    final a = _ayat[i];
    final first = i == 0, opens = first || _ayat[i - 1].surah != a.surah;
    final active = widget.player.current == i;
    final paper = quranPaperColors(context, widget.paper);
    // the surah's name where it opens; a surah's own page names it in the hero
    final info = opens && widget.place.by != QuranReadBy.surah ? _surahInfo(a.surah) : null;
    // the rows join into one card: the first has its upper corners, [_end] its lower ones
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: side),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: paper.bg,
          borderRadius: first && !widget.focus ? const BorderRadius.vertical(top: Radius.circular(AppRadius.cardWide)) : null,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(AppSpace.sm, first ? AppSpace.sm : 0, AppSpace.sm, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            if (info != null) ...[
              if (!first) const SizedBox(height: AppSpace.md),
              _SurahPlate(surah: info),
              const SizedBox(height: AppSpace.sm),
            ],
            if (a.basmala && widget.passage.basmala.isNotEmpty) BasmalaHeader(text: widget.passage.basmala, size: size, color: paper.ink),
            _AyahRow(
              index: i,
              ayah: a,
              size: size,
              active: active,
              playing: active && widget.player.playing,
              ink: paper.ink,
              // in focus a tap is for the controls; the audio bar plays
              onTap: widget.focus ? _toggleControls : (widget.reciters.isNotEmpty && widget.onPlay != null ? () => widget.onPlay!(i) : null),
              // the meanings are put away: the ayah being recited carries the way back
              onMeaning: active && QuranReading.meaningOff && widget.meanings.of(a.surah, a.ayah) != null
                  ? () => setState(() => QuranReading.keepMeaningOff(false))
                  : null,
            ),
            if (active && !_beside && !QuranReading.meaningOff && widget.meanings.of(a.surah, a.ayah) != null)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: AyahMeaningCard(
                  meaning: widget.meanings.of(a.surah, a.ayah)!,
                  source: widget.meanings.brief,
                  onOpen: widget.onTafsir == null ? null : () => widget.onTafsir!(i),
                  onHide: _hideMeaning,
                ),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _end(double side) {
    final c = context.colors;
    final w = widget;
    Widget go(QuranPlace? p, String word, IconData? icon, String key, {IconData? trailing}) => Expanded(
          child: p == null
              ? const SizedBox.shrink()
              : AppButton.secondary(
                  key: ValueKey(key),
                  label: p.by == QuranReadBy.surah && w.index != null ? quranPlaceTitle(p, w.index) : word,
                  icon: icon,
                  trailingIcon: trailing,
                  expand: true,
                  onPressed: w.onGo == null ? null : () => w.onGo!(p),
                ),
        );
    return Padding(
      padding: EdgeInsets.fromLTRB(side, 0, side, AppSpace.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        DecoratedBox(
          decoration: BoxDecoration(color: c.cardBg, borderRadius: const BorderRadius.vertical(bottom: Radius.circular(AppRadius.cardWide))),
          child: Padding(padding: const EdgeInsets.all(AppSpace.sm), child: QuranSourceLine(source: w.passage.attribution)),
        ),
        const SizedBox(height: AppSpace.md),
        Row(children: [
          go(w.previous, 'hub_q_prev'.tr, Icons.arrow_back_rounded, 'quran.read.previous'),
          const SizedBox(width: AppSpace.sm),
          go(w.next, 'hub_q_next'.tr, null, 'quran.read.next', trailing: Icons.arrow_forward_rounded),
        ]),
      ]),
    );
  }
}

/// The reciter, the text size, and the ways to a test and to the notes.
class _ToolsCard extends StatelessWidget {
  const _ToolsCard({
    required this.step,
    this.onSize,
    required this.reciters,
    this.reciter,
    this.onReciter,
    this.onTest,
    this.onLearn,
    this.paper,
    this.onPaper,
    this.onFocus,
  });

  final int step;
  final ValueChanged<int>? onSize;
  final List<GameReciter> reciters;
  final String? reciter;
  final ValueChanged<String>? onReciter;
  final VoidCallback? onTest, onLearn, onFocus;
  final QuranPaper? paper;
  final ValueChanged<QuranPaper>? onPaper;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final last = QuranTextSize.steps.length - 1;
    final size = Row(mainAxisSize: MainAxisSize.min, children: [
      AppIconButton(
        key: const ValueKey('quran.read.size.less'),
        icon: Icons.text_decrease_rounded,
        tooltip: 'hub_q_size_less'.tr,
        onPressed: step > 0 && onSize != null ? () => onSize!(step - 1) : null,
      ),
      const SizedBox(width: AppSpace.xs),
      AppIconButton(
        key: const ValueKey('quran.read.size.more'),
        icon: Icons.text_increase_rounded,
        tooltip: 'hub_q_size_more'.tr,
        onPressed: step < last && onSize != null ? () => onSize!(step + 1) : null,
      ),
    ]);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            child: reciters.isEmpty
                ? Text('hub_q_size'.tr, style: AppType.tileTitle(context).copyWith(color: c.textDark))
                : AppDropdown<String>(
                    key: const ValueKey('quran.read.reciter'),
                    decoration: InputDecoration(labelText: 'hub_q_reciter'.tr),
                    value: reciter,
                    items: [for (final r in reciters) DropdownMenuItem(value: r.key, child: Text(_reciterName(r), overflow: TextOverflow.ellipsis))],
                    onChanged: (k) => k == null ? null : onReciter?.call(k),
                  ),
          ),
          const SizedBox(width: AppSpace.sm),
          size,
        ]),
        if (reciters.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xs),
          Text('hub_q_listen_hint'.tr, style: AppType.meta(context).copyWith(color: c.textMedium)),
        ],
        if (onPaper != null) ...[
          const SizedBox(height: AppSpace.xs),
          Row(children: [
            Expanded(child: Text('hub_q_paper'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: c.textDark))),
            _PaperDots(value: paper, onChanged: onPaper!),
          ]),
        ],
        if (onTest != null || onLearn != null || onFocus != null) ...[
          const SizedBox(height: AppSpace.sm),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            if (onFocus != null)
              AppButton.secondary(
                  key: const ValueKey('quran.read.focus.on'), label: 'hub_q_focus'.tr, icon: Icons.fullscreen_rounded, size: AppButtonSize.sm, onPressed: onFocus),
            if (onTest != null)
              AppButton.secondary(
                  key: const ValueKey('quran.read.test'), label: 'hub_q_test'.tr, icon: Icons.quiz_outlined, size: AppButtonSize.sm, onPressed: onTest),
            if (onLearn != null)
              AppButton.secondary(
                  key: const ValueKey('quran.read.learn'),
                  label: 'hub_q_notes'.tr,
                  icon: Icons.lightbulb_outline_rounded,
                  size: AppButtonSize.sm,
                  onPressed: onLearn),
          ]),
        ],
      ]),
    );
  }
}

/// The four page colours as round swatches; the picked one wears the area's ring.
class _PaperDots extends StatelessWidget {
  const _PaperDots({required this.value, required this.onChanged});
  final QuranPaper? value;
  final ValueChanged<QuranPaper> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = AppAreaScope.of(context).tone;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (final p in QuranPaper.values)
        Semantics(
          button: true,
          selected: p == value,
          label: 'hub_q_paper_${p.name}'.tr,
          excludeSemantics: true,
          child: InkResponse(
            key: ValueKey('quran.read.paper.${p.name}'),
            onTap: () => onChanged(p),
            radius: AppTouch.min / 2,
            child: SizedBox.square(
              dimension: AppTouch.min,
              child: Center(
                child: Container(
                  width: AppIconSize.lg,
                  height: AppIconSize.lg,
                  decoration: BoxDecoration(
                    color: quranPaperColors(context, p).bg,
                    shape: BoxShape.circle,
                    border: Border.all(color: p == value ? tone.color : c.divider, width: p == value ? AppBorder.strong : AppBorder.line),
                  ),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}

/// The name of a surah that opens inside a page or a juz.
class _SurahPlate extends StatelessWidget {
  const _SurahPlate({required this.surah});

  final QuranSurahInfo surah;

  @override
  Widget build(BuildContext context) {
    final tone = AppAreaScope.of(context).tone;
    final ink = appInkOn(context, tone.ink, tone.tint);
    return Semantics(
      header: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
        decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(quranSurahTitle(surah.name.text), textAlign: TextAlign.center, style: AppType.section(context).copyWith(color: ink)),
          Text(quranSurahFacts(surah), textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: ink)),
        ]),
      ),
    );
  }
}

class _AyahRow extends StatelessWidget {
  const _AyahRow({required this.index, required this.ayah, required this.size, required this.active, required this.playing, this.ink, this.onTap, this.onMeaning});

  final int index;
  final QuranAyah ayah;
  final double size;
  final bool active, playing;

  /// The ink of the page's colour (null = the theme's).
  final Color? ink;
  final VoidCallback? onTap;

  /// Brings the meanings back (null = nothing to bring back): a small button in this ayah's box.
  final VoidCallback? onMeaning;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = AppAreaScope.of(context).tone;
    final a = ayah;
    return Semantics(
      container: true,
      button: onTap != null,
      selected: active,
      label: '${'hub_q_ayah_n'.tr.replaceAll('{n}', '${a.ayah}')}. ${a.text}${a.sajda == null ? '' : '. ${'hub_q_sajda'.tr}'}',
      hint: onTap != null ? translate('v5_path_tap_listen') : null,
      onTap: onTap,
      // the text is in the label; the "show the meaning" button inside the box stays a node of its own
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey('quran.read.ayah.$index'),
          excludeFromSemantics: true,
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.tile),
          child: AnimatedContainer(
            duration: AppMotion.of(context).base,
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
            decoration: BoxDecoration(
              color: active ? tone.tint : tone.tint.withValues(alpha: 0),
              borderRadius: BorderRadius.circular(AppRadius.tile),
              border: Border.all(color: playing ? tone.color : tone.color.withValues(alpha: 0), width: AppBorder.strong),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              ExcludeSemantics(child: AyahText(ayah: quranPathAyah(a), size: size, color: active ? appInkOn(context, c.textDark, tone.tint) : ink)),
              if (a.sajda != null)
                ExcludeSemantics(child: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.xs),
                  child: Center(child: AppStatusBadge(label: 'hub_q_sajda'.tr, tone: AppTone.gold, dense: true)),
                )),
              if (onMeaning != null)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: AppIconButton(
                    key: const ValueKey('quran.read.meaning.show'),
                    icon: Icons.lightbulb_outline_rounded,
                    tooltip: 'hub_q_meaning_show'.tr,
                    onPressed: onMeaning,
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

String _speedText(double v) => '${appDigits(v == v.roundToDouble() ? '${v.round()}' : '$v')}×';

/// Repeat · the ayah before, play / pause, the ayah after · speed.
class _AudioBar extends StatelessWidget {
  const _AudioBar({required this.player, required this.side, required this.wide, required this.busy, required this.by, this.onPlay, this.onNext, this.nextLabel});

  /// The surah (page, juz) after this one, beside the pass count; null = this is the last.
  final VoidCallback? onNext;
  final String? nextLabel;

  /// What a pass repeats: the surah, the page or the juz.
  final QuranReadBy by;

  final PathPlayer player;
  final double side;
  final bool wide, busy;
  final ValueChanged<int>? onPlay;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = player;
    final tone = AppAreaScope.of(context).tone;
    void toggle() => p.playing ? p.pause() : onPlay?.call(p.current ?? 0);
    // media transport: LTR in every language, icons unmirrored (previous on the left, next on the right), D-2861
    final transport = Directionality(
      textDirection: TextDirection.ltr,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        AppIconButton(
            key: const ValueKey('quran.read.ayah.prev'),
            icon: Icons.skip_previous_rounded,
            tooltip: translate('v5_path_prev'),
            onPressed: () => p.step(-1)),
        const SizedBox(width: AppSpace.xs),
        Semantics(
          button: true,
          label: translate(p.playing ? 'v5_path_pause' : 'v5_path_play'),
          excludeSemantics: true,
          onTap: busy ? null : toggle,
          child: Material(
            color: tone.color,
            shape: const CircleBorder(),
            child: InkWell(
              key: const ValueKey('quran.read.play'),
              customBorder: const CircleBorder(),
              onTap: busy ? null : toggle,
              child: SizedBox.square(
                dimension: AppTouch.primary,
                child: busy
                    ? Padding(
                        padding: const EdgeInsets.all(AppSpace.md),
                        child: CircularProgressIndicator(strokeWidth: AppBorder.line, color: c.onHero),
                      )
                    : Icon(p.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: AppIconSize.xl, color: c.onHero),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpace.xs),
        AppIconButton(
            key: const ValueKey('quran.read.ayah.next'),
            icon: Icons.skip_next_rounded,
            tooltip: translate('v5_path_next_ayah'),
            onPressed: () => p.step(1)),
      ]),
    );
    final repeat = PathCyclePill(
      key: const ValueKey('quran.read.repeat'),
      label: translate('v5_path_repeat'),
      value: p.repeat == PathPlayer.loopForever ? '∞' : '${appDigits('${p.repeat}')}×',
      icon: Icons.repeat_rounded,
      active: p.repeat != 1,
      onTap: () => p.setRepeat(PathPlayer.repeats[(PathPlayer.repeats.indexOf(p.repeat) + 1) % PathPlayer.repeats.length]),
    );
    final speed = PathCyclePill(
      key: const ValueKey('quran.read.speed'),
      label: translate('v5_path_speed'),
      value: _speedText(p.speed),
      icon: Icons.speed_rounded,
      active: p.speed != 1,
      onTap: () => p.setSpeed(GameAudio.recitationSpeeds[(GameAudio.recitationSpeeds.indexOf(p.speed) + 1) % GameAudio.recitationSpeeds.length]),
    );
    // read with the reciter: he waits after each ayah for the learner to say it
    final echo = PathCyclePill(
      key: const ValueKey('quran.read.echo'),
      label: 'hub_q_echo'.tr,
      value: (p.waiting ? 'hub_q_echo_turn' : p.echo ? 'hub_q_on' : 'hub_q_off').tr,
      icon: Icons.record_voice_over_outlined,
      active: p.echo,
      onTap: () => p.setEcho(!p.echo),
    );
    final passes = PathCyclePill(
      key: const ValueKey('quran.read.passes'),
      label: switch (by) { QuranReadBy.surah => 'hub_q_passes_surah', QuranReadBy.page => 'hub_q_passes_page', QuranReadBy.juz => 'hub_q_passes_juz' }.tr,
      value: '${appDigits('${p.passes}')}×',
      icon: Icons.replay_rounded,
      active: p.passes != 1,
      onTap: () => p.setPasses(PathPlayer.passChoices[(PathPlayer.passChoices.indexOf(p.passes) + 1) % PathPlayer.passChoices.length]),
    );
    return Container(
      key: const ValueKey('quran.read.audio'),
      decoration: BoxDecoration(color: c.cardBg, border: Border(top: BorderSide(color: c.divider, width: AppBorder.hairline))),
      padding: EdgeInsets.fromLTRB(side, AppSpace.xs, side, AppSpace.xs),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        // the next-surah button sits at the physical right end in every language: first in an RTL row
        Row(children: [
          if (onNext != null && Directionality.of(context) == TextDirection.rtl)
            AppIconButton(key: const ValueKey('quran.read.audio.next'), icon: Icons.queue_play_next_rounded, tooltip: nextLabel ?? 'hub_q_next'.tr, onPressed: onNext),
          Expanded(child: echo),
          SizedBox(width: wide ? AppSpace.lg : AppSpace.xs),
          Expanded(child: passes),
          if (onNext != null && Directionality.of(context) != TextDirection.rtl)
            AppIconButton(key: const ValueKey('quran.read.audio.next'), icon: Icons.queue_play_next_rounded, tooltip: nextLabel ?? 'hub_q_next'.tr, onPressed: onNext),
        ]),
        const SizedBox(height: AppSpace.xs),
        Row(children: [
        Expanded(child: repeat),
        SizedBox(width: wide ? AppSpace.lg : AppSpace.xs),
        transport,
        SizedBox(width: wide ? AppSpace.lg : AppSpace.xs),
        Expanded(child: speed),
      ]),
      ]),
    );
  }
}
