// lib/core/module.dart

import 'package:flutter/foundation.dart';

/// Abstract base class for a KALIX module.
///
/// A module can be enabled/disabled at runtime, declares its dependencies
/// on other modules and provides an initialization / disposal lifecycle.
/// Implementations should be lightweight and must not depend on UI code.
abstract class KalixModule with ChangeNotifier {
  /// Unique identifier of the module (e.g. "finance", "ai", "calendar").
  final String id;

  /// List of module ids this module depends on. The engine will ensure that
  /// all dependencies are enabled before this module is initialized.
  final List<String> dependencies;

  /// Whether the module is currently active.
  bool _enabled = false;
  bool get enabled => _enabled;

  KalixModule({
    required this.id,
    this.dependencies = const [],
  });

  /// Called when the engine activates the module. Implement any heavy work
  /// (service initialization, DB migration, etc.) here. Should be idempotent.
  @protected
  Future<void> init();

  /// Called when the engine deactivates the module. Release resources.
  @protected
  Future<void> disposeModule();

  /// Public method used by the engine to change the enabled flag.
  Future<void> setEnabled(bool value) async {
    if (_enabled == value) return;
    if (value) {
      // Activate: ensure init succeeds before marking as enabled.
      try {
        await init();
        _enabled = true;
        notifyListeners();
      } catch (e) {
        // Init failed – keep disabled and rethrow for caller handling.
        _enabled = false;
        notifyListeners();
        rethrow;
      }
    } else {
      // Deactivate: attempt dispose, but keep enabled flag until successful.
      try {
        await disposeModule();
        _enabled = false;
        notifyListeners();
      } catch (e) {
        // Dispose failed – preserve current enabled state, notify for visibility.
        notifyListeners();
        rethrow;
      }
    }
  }
}
