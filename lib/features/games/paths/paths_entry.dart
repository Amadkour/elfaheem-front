// lib/features/games/paths/paths_entry.dart — the way into the learning paths from the Games home (v5 G7).
//
// The small, eager half: the two cards and the route. The pages themselves (quran_path_page.dart and the stages
// behind it) are a `deferred` library, fetched on the web the first time a learner opens a path.
//
//   PathEntryCards      "Quran path" (prominent) and "Nahw path"; the Games home draws them while `games.paths` is on
//   openLearningPaths   pushes the map on the Quran or the Nahw tab
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'quran_path_page.dart' deferred as pages;

Future<void> openLearningPaths(BuildContext context, {String kind = 'quran'}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/games/paths'),
      builder: (_) => DeferredPage(
        id: 'games.paths',
        load: pages.loadLibrary,
        builder: (_) => pages.LearningPathsPage(initialKind: kind),
      ),
    ));

class PathEntryCards extends StatelessWidget {
  const PathEntryCards({super.key, this.onQuran, this.onNahw});

  /// Null hides the card.
  final VoidCallback? onQuran, onNahw;

  @override
  Widget build(BuildContext context) {
    final quran = onQuran == null
        ? null
        : AppActionCard(
            key: const ValueKey('games.v5.path.quran'),
            icon: Icons.menu_book_rounded,
            title: translate('v5_path_card_quran'),
            subtitle: translate('v5_path_card_quran_hint'),
            onTap: onQuran,
          );
    final nahw = onNahw == null
        ? null
        : AppActionCard(
            key: const ValueKey('games.v5.path.nahw'),
            icon: Icons.spellcheck_rounded,
            title: translate('v5_path_card_nahw'),
            subtitle: translate('v5_path_card_nahw_hint'),
            onTap: onNahw,
          );
    if (quran == null && nahw == null) return const SizedBox.shrink();
    if (quran == null || nahw == null) return quran ?? nahw!;
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth >= 720
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: quran),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: nahw),
            ])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              quran,
              const SizedBox(height: AppSpace.xs),
              nahw,
            ]),
    );
  }
}
