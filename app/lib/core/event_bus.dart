// lib/core/event_bus.dart

import 'dart:async';

/// Simple event bus for decoupled communication between modules.
///
/// Events are identified by a string name and can carry an optional payload.
/// Listeners can subscribe to a specific event name and will receive the
/// payload whenever the event is emitted.
class EventBus {
  final Map<String, List<StreamController<dynamic>>> _controllers = {};

  /// Emit an event with the given [name] and optional [payload].
  void emit(String name, [dynamic payload]) {
    final listeners = _controllers[name];
    if (listeners == null) return;
    for (final ctrl in listeners) {
      if (!ctrl.isClosed) {
        ctrl.add(payload);
      }
    }
  }

  /// Listen to an event with the given [name]. Returns a broadcast stream.
  Stream<T> on<T>(String name) {
    final controller = StreamController<T>.broadcast();
    _controllers.putIfAbsent(name, () => []).add(controller);
    return controller.stream;
  }

  /// Clean up all listeners. Should be called when the application shuts down.
  void dispose() {
    for (final list in _controllers.values) {
      for (final ctrl in list) {
        ctrl.close();
      }
    }
    _controllers.clear();
  }
}
