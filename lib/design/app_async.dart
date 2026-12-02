// lib/design/app_async.dart
//
// Loading from the first press (D-1937). Every control that starts a request shows that it is working from the
// frame after the tap until the answer arrives, and ignores further taps meanwhile (no duplicate requests):
//
//   AppButton.primary(label: 'save'.tr, onPressed: () async => await api.save())   a returned Future = busy by itself
//   AppAsyncTap(onTap: () async => await api.join(id), builder: (busy, run) => FilledButton(
//       onPressed: run, child: busy ? const AppBusySpinner() : Text('join'.tr)))     for a raw widget
//   class _S extends State<X> with AppAsyncGuardMixin { … onTap: () => runGuarded(save) … guardBusy … }
//
// A callback that returns nothing (a plain VoidCallback) runs as before and never shows busy. Errors are not
// swallowed: busy clears first, then the error goes on to the caller (a returned Future fails with it; a tap's
// unawaited Future reports it to the zone exactly like an `async` VoidCallback did before).
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../config/app_config.dart';
import 'app_tokens.dart';

/// A tap handler that may be async: a returned Future makes the control busy until it completes.
typedef AppAsyncCallback = FutureOr<void> Function();

/// Runs one async action at a time and says whether it is running. [onChange] is called when [busy] flips (a
/// State passes `() => setState(() {})`); after [dispose] it is never called again.
class AppAsyncGuard {
  AppAsyncGuard({this.onChange});

  final VoidCallback? onChange;
  bool _busy = false;
  bool _disposed = false;

  bool get busy => _busy;

  /// Calls [action] unless one is already running (then nothing happens and null is returned). A Future result
  /// makes [busy] true at once and false when it completes; its error is rethrown after busy is cleared. A sync
  /// result (or a sync throw) leaves [busy] untouched.
  Future<void>? run(AppAsyncCallback? action) {
    if (action == null || _busy || _disposed) return null;
    final result = action();
    if (result is! Future) return null;
    _set(true);
    return result.whenComplete(() => _set(false));
  }

  /// Like [run] for a tap: the Future is not awaited (an error still reaches the zone, as before).
  void tap(AppAsyncCallback? action) {
    final f = run(action);
    if (f != null) unawaited(f);
  }

  void _set(bool v) {
    if (_busy == v) return;
    _busy = v;
    if (!_disposed) onChange?.call();
  }

  void dispose() => _disposed = true;
}

/// [AppAsyncGuard] for a State: `runGuarded(fn)` from a tap, `guardBusy` in build.
mixin AppAsyncGuardMixin<T extends StatefulWidget> on State<T> {
  late final AppAsyncGuard _guard = AppAsyncGuard(onChange: () {
    if (mounted) setState(() {});
  });

  bool get guardBusy => _guard.busy;

  /// Runs [action] unless one is running; busy shows from the next frame. See [AppAsyncGuard.run].
  Future<void>? runGuarded(AppAsyncCallback? action) => _guard.run(action);

  @override
  void dispose() {
    _guard.dispose();
    super.dispose();
  }
}

/// Gives a raw widget the guard: [builder] gets `busy` and `run` (null when [onTap] is null; a tap while busy is
/// ignored). Draw [AppBusySpinner] (or keep the widget's own size and fade its content) while busy.
class AppAsyncTap extends StatefulWidget {
  const AppAsyncTap({super.key, required this.onTap, required this.builder, this.busy = false});

  final AppAsyncCallback? onTap;
  final Widget Function(bool busy, VoidCallback? run) builder;

  /// A busy state the caller holds itself; ORed with the guard's.
  final bool busy;

  @override
  State<AppAsyncTap> createState() => _AppAsyncTapState();
}

class _AppAsyncTapState extends State<AppAsyncTap> with AppAsyncGuardMixin {
  void _run() {
    if (widget.busy) return;
    final f = runGuarded(widget.onTap);
    if (f != null) unawaited(f);
  }

  @override
  Widget build(BuildContext context) => widget.builder(guardBusy || widget.busy, widget.onTap == null ? null : _run);
}

/// The kit's small busy ring: [size] square (default the md icon), [color] default the current icon colour. Under
/// Reduce motion it stands still (a quarter arc), so nothing loops.
class AppBusySpinner extends StatelessWidget {
  const AppBusySpinner({super.key, this.size = AppIconSize.md, this.color, this.strokeWidth = 2.2});

  final double size;
  final Color? color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    // Still under Reduce motion, and while a dialog or page covers this one: a handler that awaits a confirm
    // dialog keeps its control locked, but nothing spins behind the dialog (and the frame pipeline stays idle).
    final still = AppMotion.of(context).off || !(ModalRoute.of(context)?.isCurrent ?? true);
    return SizedBox(
      width: size,
      height: size,
      child: CircularProgressIndicator(
        value: still ? 0.25 : null,
        strokeWidth: strokeWidth,
        color: color ?? IconTheme.of(context).color,
      ),
    );
  }
}

/// The screen reader's word for a busy control ("Loading...").
String appBusyText() => translate('loading_label');
