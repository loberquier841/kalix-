// lib/core/event_bus.dart

import 'dart:async';

/// Simple event bus for decoupled communication between modules.
///
/// Events are identified by a string name and can carry an optional payload.
/// Listeners can subscribe to a specific event name and will receive the
/// payload whenever the event is emitted.
class EventBus {
  // Un seul contrôleur par nom : s'abonner en boucle n'en empile pas.
  final Map<String, StreamController<dynamic>> _controllers = {};

  /// Emit an event with the given [name] and optional [payload].
  void emit(String name, [dynamic payload]) {
    final ctrl = _controllers[name];
    if (ctrl != null && !ctrl.isClosed) ctrl.add(payload);
  }

  /// Listen to an event with the given [name]. Returns a broadcast stream.
  Stream<T> on<T>(String name) {
    final controller = _controllers.putIfAbsent(
        name, () => StreamController<dynamic>.broadcast());
    return controller.stream.cast<T>();
  }

  /// Nombre de contrôleurs ouverts (tests).
  int get openChannels => _controllers.length;

  /// Clean up all listeners. Should be called when the application shuts down.
  void dispose() {
    for (final ctrl in _controllers.values) {
      ctrl.close();
    }
    _controllers.clear();
  }
}
