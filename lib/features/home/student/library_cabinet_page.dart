// The cabinet behind the home bookcase's "Show all" (home v2): everything on the shelves, in two groups, my
// courses then my books in ONE case of as many shelves as they take, never fewer than two (StudentShelfWall). It draws what the home already
// holds (no request); "All my books" leads to the store's own library page for the ones the home did not carry.
//
// It opens like a cabinet: two wooden doors close over the page and swing open (libraryCabinetRoute). The knob that
// opens a tab instead (My courses) plays the same doors over the tab (playCabinetDoors). Under Reduce motion the page
// just appears.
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
import 'shelf_layout.dart';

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

/// The cabinet's two doors over the whole window, closed at once and swinging open, for a knob that switches to a
/// tab (My courses) rather than pushing [LibraryCabinetPage]: call it right before the switch. Nothing under Reduce
/// motion; the doors never take a tap and leave the overlay when they are open.
void playCabinetDoors(BuildContext context) {
  if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late final OverlayEntry entry;
  entry = OverlayEntry(builder: (_) => _DoorsOnce(onDone: () {
        if (entry.mounted) entry.remove();
      }));
  overlay.insert(entry);
}

class _DoorsOnce extends StatefulWidget {
  const _DoorsOnce({required this.onDone});
  final VoidCallback onDone;

  @override
  State<_DoorsOnce> createState() => _DoorsOnceState();
}

class _DoorsOnceState extends State<_DoorsOnce> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: StuHome.cabinetOpen);

  @override
  void initState() {
    super.initState();
    _c.forward().whenCompleteOrCancel(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: _CabinetDoors(animation: _c, child: const SizedBox.expand()),
      );
}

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
  const LibraryCabinetPage({super.key, required this.courses, required this.books, this.onAddCourse});

  final List<StudentShelfBook> courses, books;

  /// Suggested courses; null = no link.
  final VoidCallback? onAddCourse;

  @override
  Widget build(BuildContext context) => BasePage(
        key: const ValueKey('home.library.cabinet'),
        appBar: ScreenAppBar(title: 'sd_h_library'.tr),
        child: LibraryCabinetView(courses: courses, books: books, onAddCourse: onAddCourse),
      );
}

/// The page's body, as plain values (what the layout harness tests).
class LibraryCabinetView extends StatelessWidget {
  const LibraryCabinetView({super.key, required this.courses, required this.books, this.onAddCourse});

  final List<StudentShelfBook> courses, books;
  final VoidCallback? onAddCourse;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget action(String label, VoidCallback? onTap, Key key) => onTap == null
        ? const SizedBox.shrink()
        : TextButton(
            key: key,
            onPressed: onTap,
            style: TextButton.styleFrom(minimumSize: const Size(AppTouch.min, AppTouch.min)),
            child: Text(label, maxLines: 1, style: StuHomeType.link(context).copyWith(color: c.primary)),
          );
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpace.md),
      child: AppWidthBox(
        width: AppWidth.content,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          // what the case holds (every course and every book I own), and the way to add a course
          Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: AppSpace.sm, children: [
            Text('${'hv2_cab_courses'.tr} (${appDigits('${courses.length}')})${AppConfig.lang == 'ar' ? '،' : ','} ${'hv2_cab_books'.tr} (${appDigits('${books.length}')})',
                maxLines: 2, overflow: TextOverflow.ellipsis, style: StuHomeType.cardTitle(context).copyWith(color: c.textDark)),
            action('hv2_add_course'.tr, onAddCourse, const ValueKey('home.cabinet.add')),
          ]),
          const SizedBox(height: AppSpace.xs),
          // ONE case: the courses first, then the books; the band on each spine says which it is
          ValueListenableBuilder<bool>(
            valueListenable: ShelfLayout.instance,
            builder: (context, lying, _) => StudentShelfWall(grand: lying, books: [...courses, ...books]),
          ),
          const SizedBox(height: AppSpace.lg),
        ]),
      ),
    );
  }
}
