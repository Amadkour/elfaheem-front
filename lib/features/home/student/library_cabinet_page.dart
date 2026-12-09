// The cabinet behind the home bookcase's "Show all" (home v2): everything on the shelves, in two groups, my
// courses then my books, each on as many shelves as it takes (StudentShelfWall). It draws what the home already
// holds (no request); "All my books" leads to the store's own library page for the ones the home did not carry.
//
// It opens like a cabinet: two wooden doors close over the page and swing open (libraryCabinetRoute). Under Reduce
// motion the page just appears.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show AppWidthBox;
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'home_sections.dart';

/// The route of [LibraryCabinetPage]: two doors in the case's wood swing open over it.
Route<void> libraryCabinetRoute({required WidgetBuilder builder}) => PageRouteBuilder<void>(
      settings: const RouteSettings(name: '/library/cabinet'),
      transitionDuration: StuHome.cabinetOpen,
      reverseTransitionDuration: StuHome.cabinetClose,
      pageBuilder: (context, _, _) => builder(context),
      transitionsBuilder: (context, animation, _, child) {
        if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
        return _CabinetDoors(animation: animation, child: child);
      },
    );

class _CabinetDoors extends StatelessWidget {
  const _CabinetDoors({required this.animation, required this.child});
  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final wood = context.colors.kit.wood;
    final swing = CurvedAnimation(parent: animation, curve: const Interval(.25, 1, curve: Curves.easeInOutCubic));
    final page = CurvedAnimation(parent: animation, curve: const Interval(0, .3, curve: Curves.easeOut));
    Widget door(bool left) => Expanded(
          child: AnimatedBuilder(
            animation: swing,
            builder: (context, _) {
              final a = swing.value * (math.pi / 2);
              return Transform(
                alignment: left ? Alignment.centerLeft : Alignment.centerRight,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, StuHome.cabinetPerspective)
                  ..rotateY(left ? a : -a),
                child: Opacity(
                  opacity: swing.value > .97 ? 0 : 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: left ? Alignment.centerLeft : Alignment.centerRight,
                        end: left ? Alignment.centerRight : Alignment.centerLeft,
                        colors: [wood.dark, wood.edge, wood.b],
                      ),
                      border: Border.all(color: wood.dark, width: StuHome.cabinetDoorEdge),
                    ),
                    child: Align(
                      alignment: left ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        width: StuHome.cabinetKnob,
                        height: StuHome.cabinetKnob,
                        margin: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
                        decoration: BoxDecoration(color: wood.light, shape: BoxShape.circle, border: Border.all(color: wood.dark)),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
    return Stack(children: [
      FadeTransition(opacity: page, child: child),
      Positioned.fill(
        child: IgnorePointer(
          child: ExcludeSemantics(
            // the doors are the cabinet's, whatever the language: the left one hinges left
            child: Directionality(textDirection: TextDirection.ltr, child: Row(children: [door(true), door(false)])),
          ),
        ),
      ),
    ]);
  }
}

class LibraryCabinetPage extends StatelessWidget {
  const LibraryCabinetPage({super.key, required this.courses, required this.books, this.onAllBooks, this.onAddCourse});

  final List<StudentShelfBook> courses, books;

  /// The store's library page (every book I own); null = no link.
  final VoidCallback? onAllBooks;

  /// Suggested courses; null = no link.
  final VoidCallback? onAddCourse;

  @override
  Widget build(BuildContext context) => BasePage(
        key: const ValueKey('home.library.cabinet'),
        appBar: ScreenAppBar(title: 'sd_h_library'.tr),
        child: LibraryCabinetView(courses: courses, books: books, onAllBooks: onAllBooks, onAddCourse: onAddCourse),
      );
}

/// The page's body, as plain values (what the layout harness tests).
class LibraryCabinetView extends StatelessWidget {
  const LibraryCabinetView({super.key, required this.courses, required this.books, this.onAllBooks, this.onAddCourse});

  final List<StudentShelfBook> courses, books;
  final VoidCallback? onAllBooks, onAddCourse;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget group(String title, List<StudentShelfBook> list, {String? action, VoidCallback? onAction, Key? actionKey}) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              Expanded(
                child: Text('$title (${appDigits('${list.length}')})',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.cardTitle(context).copyWith(color: c.textDark)),
              ),
              if (action != null && onAction != null)
                TextButton(
                  key: actionKey,
                  onPressed: onAction,
                  style: TextButton.styleFrom(minimumSize: const Size(AppTouch.min, AppTouch.min)),
                  child: Text(action, maxLines: 1, style: StuHomeType.link(context).copyWith(color: c.primary)),
                ),
            ]),
            const SizedBox(height: AppSpace.xs),
            if (list.isNotEmpty) StudentShelfWall(books: list),
            const SizedBox(height: AppSpace.lg),
          ],
        );
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpace.md),
      child: AppWidthBox(
        width: AppWidth.content,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          group('hv2_cab_courses'.tr, courses, action: 'hv2_add_course'.tr, onAction: onAddCourse, actionKey: const ValueKey('home.cabinet.add')),
          group('hv2_cab_books'.tr, books, action: 'hv2_cab_all_books'.tr, onAction: onAllBooks, actionKey: const ValueKey('home.cabinet.books')),
        ]),
      ),
    );
  }
}
