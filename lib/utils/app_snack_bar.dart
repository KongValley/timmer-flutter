import 'package:flutter/material.dart';

/// Tracks the currently visible [SnackBar] so Android Back and Desktop Escape
/// can dismiss transient snack bars consistently across the app.
class AppSnackBarController extends ChangeNotifier {
  AppSnackBarController({GlobalKey<ScaffoldMessengerState>? messengerKey})
    : messengerKey = messengerKey ?? GlobalKey<ScaffoldMessengerState>();

  final GlobalKey<ScaffoldMessengerState> messengerKey;

  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _activeFeature;
  bool _hasActive = false;
  bool _disposed = false;

  /// Whether a [SnackBar] managed by this controller is currently visible.
  bool get hasActive => _hasActive;

  void _setHasActive(bool value) {
    if (_hasActive == value || _disposed) return;
    _hasActive = value;
    notifyListeners();
  }

  /// Replaces any existing [SnackBar] with [snackBar] and tracks its lifetime.
  void show(BuildContext context, SnackBar snackBar) {
    final messenger =
        messengerKey.currentState ?? ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    messenger.hideCurrentSnackBar();
    final feature = messenger.showSnackBar(snackBar);
    _activeFeature = feature;
    _setHasActive(true);

    feature.closed.whenComplete(() {
      if (identical(_activeFeature, feature)) {
        _activeFeature = null;
        _setHasActive(false);
      }
    });
  }

  /// Dismisses the active [SnackBar] (and any queued ones) if present.
  bool dismissCurrent() {
    if (!_hasActive && _activeFeature == null) {
      return false;
    }
    _activeFeature = null;
    _setHasActive(false);
    messengerKey.currentState?.clearSnackBars();
    return true;
  }

  @override
  void dispose() {
    _disposed = true;
    _activeFeature = null;
    super.dispose();
  }
}

/// Provides an [AppSnackBarController] down the widget tree.
class AppSnackBarScope extends InheritedNotifier<AppSnackBarController> {
  const AppSnackBarScope({
    super.key,
    required AppSnackBarController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppSnackBarController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AppSnackBarScope>()
        ?.notifier;
  }

  static AppSnackBarController? read(BuildContext context) {
    return context.getInheritedWidgetOfExactType<AppSnackBarScope>()?.notifier;
  }
}

/// Shared entry point for presenting and dismissing app-wide [SnackBar] prompts.
class AppSnackBar {
  const AppSnackBar._();

  static void show(BuildContext context, SnackBar snackBar) {
    final controller = AppSnackBarScope.read(context);
    if (controller != null) {
      controller.show(context, snackBar);
      return;
    }
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(snackBar);
  }

  static bool dismissCurrent(BuildContext context) {
    final controller = AppSnackBarScope.read(context);
    if (controller != null) {
      return controller.dismissCurrent();
    }
    return false;
  }
}
