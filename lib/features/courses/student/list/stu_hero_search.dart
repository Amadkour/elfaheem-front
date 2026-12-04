// lib/features/courses/student/list/stu_hero_search.dart — the white search pill that sits on a student hero
// (Stu1Discover explore, Stu2Teachers list: `.k-in.d1-hsearch`).
//
//   StuHeroSearch(hint:, onChanged:, controller:, debounce:, tag:)
//
// A plain TextField with `TextInputAction.search` and a search icon (what AppKeyboardSupport looks for: Ctrl+K and
// "/" focus it), the kit's field well recoloured: the card colour, a full stadium, the search glyph in the hot ink,
// a clear (x) while it holds text, and an optional small tag on the end ("ثاني ثانوي"). Plain values only.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

class StuHeroSearch extends StatefulWidget {
  const StuHeroSearch({
    super.key,
    this.controller,
    required this.hint,
    required this.onChanged,
    this.debounce = Duration.zero,
    this.tag,
  });

  /// Null: the field keeps its own.
  final TextEditingController? controller;

  /// [onChanged] fires this long after the last keystroke (zero: at once); clearing fires it at once with ''.
  final Duration debounce;

  /// Already translated.
  final String hint;
  final ValueChanged<String> onChanged;

  /// A small tag on the end (the student's grade); null draws none.
  final String? tag;

  @override
  State<StuHeroSearch> createState() => _StuHeroSearchState();
}

class _StuHeroSearchState extends State<StuHeroSearch> {
  TextEditingController? _own;
  Timer? _timer;

  TextEditingController get _ctl => widget.controller ?? (_own ??= TextEditingController());

  @override
  void initState() {
    super.initState();
    _ctl.addListener(_changed);
  }

  @override
  void didUpdateWidget(covariant StuHeroSearch old) {
    super.didUpdateWidget(old);
    final before = old.controller ?? _own;
    if (before != _ctl) {
      before?.removeListener(_changed);
      _ctl.addListener(_changed);
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _typed(String q) {
    _timer?.cancel();
    if (widget.debounce == Duration.zero || q.isEmpty) {
      widget.onChanged(q);
      return;
    }
    _timer = Timer(widget.debounce, () => widget.onChanged(q));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctl.removeListener(_changed);
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final pill = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      borderSide: BorderSide(color: c.cardBg, width: AppBorder.hairline),
    );
    final Widget? end = _ctl.text.isNotEmpty
        ? IconButton(
            tooltip: 'clear'.tr,
            icon: const Icon(Icons.close_rounded, size: AppIconSize.sm),
            onPressed: () {
              _ctl.clear();
              _typed('');
            },
          )
        : widget.tag == null
            ? null
            : Padding(
                padding: const EdgeInsetsDirectional.only(end: AppSpace.sm),
                child: Center(
                  widthFactor: 1,
                  child: AppStatusBadge(label: widget.tag!, tone: AppTone.warning, dense: true),
                ),
              );
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.pill), boxShadow: AppShadow.card(context)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.primary),
        child: TextField(
          controller: _ctl,
          onChanged: _typed,
          textInputAction: TextInputAction.search,
          style: appFieldTextStyle(context),
          decoration: appFieldDecoration(context, hint: widget.hint, icon: Icons.search_rounded, suffix: end).copyWith(
            fillColor: c.cardBg,
            prefixIconColor: k.hot,
            border: pill,
            enabledBorder: pill,
            focusedBorder: pill.copyWith(borderSide: BorderSide(color: k.hot, width: AppBorder.focus)),
            contentPadding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpace.md, vertical: AppSpace.md),
          ),
        ),
      ),
    );
  }
}
