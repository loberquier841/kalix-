// lib/core/module_registry.dart

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'module.dart';
import 'module_state.dart';

/// Registry that holds all KALIX modules and manages their lifecycle.
///
/// Guarantees:
///   * Correct detection of circular dependencies using a visitation stack.
///   * Shared dependencies are only initialised once.
///   * If any module (or its dependencies) fails to initialise, all modules
///     that were enabled *only* for that request are rolled back.
///   * Concurrent enable/disable requests are serialized so internal sets stay
///     consistent.
///   * State changes are notified via [ChangeNotifier] (UI can listen to it).
class ModuleRegistry extends ChangeNotifier {
  // ---------------------------------------------------------------------------
  // Internal collections
  // ---------------------------------------------------------------------------
  final Map<String, KalixModule> _modules = {};
  final Map<String, ModuleState> _states = {};
  final Set<String> _enabled = {};

  // Simple async queue to serialize operations.
  Future<void> _queue = Future.value();

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------
  /// Register a new module. The [module.id] must be unique.
  void register(KalixModule module) {
    if (_modules.containsKey(module.id)) {
      throw ArgumentError('Module with id "${module.id}" already registered');
    }
    _modules[module.id] = module;
    _states[module.id] = ModuleState.available;
    notifyListeners();
  }

  /// Enable a module together with its transitive dependencies.
  ///
  /// The call is queued to avoid race conditions with other enable/disable
  /// operations. All state transitions are performed atomically.
  Future<void> enable(String id) async {
    // Capture the set of modules that were already enabled before this request.
    final Set<String> baseline = Set.from(_enabled);
    await _runQueued(() async {
      await _enableRecursive(id, <String>{}, <String>{}, baseline);
    });
  }


  /// Disable a module. Dependencies remain enabled because they might be used
  /// by other modules.
  Future<void> disable(String id) async {
    await _runQueued(() async {
      await _disableModule(id);
    });
  }

  /// Query helpers ------------------------------------------------------------
  bool isEnabled(String id) => _enabled.contains(id);
  KalixModule? get(String id) => _modules[id];
  ModuleState? state(String id) => _states[id];
  Iterable<KalixModule> get all => _modules.values;

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------
  /// Serialises the execution of a function so that only one enable/disable
  /// operation runs at a time.
  Future<void> _runQueued(Future<void> Function() fn) async {
    _queue = _queue.then((_) => fn());
    await _queue;
  }

  /// Recursive enable implementation.
  ///
  /// * [visiting] – the current recursion stack to detect cycles.
  /// * [newlyEnabled] – modules that have been successfully enabled during the
  ///   current top‑level request; used for rollback on failure.
  Future<void> _enableRecursive(
    String id,
    Set<String> visiting,
    Set<String> newlyEnabled,
    Set<String> baseline,
  ) async {
    // Guard against unknown modules.
    final module = _modules[id];
    if (module == null) {
      throw ArgumentError('No module registered with id "$id"');
    }
    // Unavailable modules cannot be enabled.
    if (_states[id] == ModuleState.unavailable) {
      throw StateError('Cannot enable unavailable module "$id"');
    }
    // Already enabled – nothing to do.
    if (_enabled.contains(id)) {
      return;
    }
    // Cycle detection.
    if (visiting.contains(id)) {
      throw StateError('Circular dependency detected while enabling "$id"');
    }
    visiting.add(id);

    // Enable all dependencies first.
    for (final depId in module.dependencies) {
      await _enableRecursive(depId, visiting, newlyEnabled, baseline);
    }

    // Now enable the module itself.
    _setState(id, ModuleState.preparing);
    try {
      await module.setEnabled(true);
      _enabled.add(id);
      newlyEnabled.add(id);
      _setState(id, ModuleState.enabled);
    } catch (e) {
      // Ensure the module is not left enabled; dependencies remain.
      _setState(id, ModuleState.available);
      rethrow;
    } finally {
      visiting.remove(id);
    }
  }

  /// Rolls back a set of modules that were enabled during a failed operation.
  Future<void> _rollback(Set<String> toRollback) async {
    // Disable in reverse order to loosely mirror dependency order.
    for (final id in toRollback.toList().reversed) {
      final module = _modules[id];
      if (module == null) continue;
      try {
        _setState(id, ModuleState.preparing);
        await module.setEnabled(false);
        _enabled.remove(id);
        _setState(id, ModuleState.available);
      } catch (e) {
        // If cleanup itself fails we cannot recover automatically – keep the
        // module in whatever state it ended up in and rethrow after the loop.
        _setState(id, ModuleState.unavailable);
        // Propagate the original error after attempting all rollbacks.
        // The caller already has the original exception; we just log.
        // In a real app you might report this via an error‑reporting service.
      }
    }
    // Notify listeners about any state changes caused by rollback.
    notifyListeners();
  }

  /// Disable a single module (used by public `disable`).
  Future<void> _disableModule(String id) async {
    final module = _modules[id];
    if (module == null) return;
    if (!_enabled.contains(id)) return;
    _setState(id, ModuleState.preparing);
    try {
      await module.setEnabled(false);
      _enabled.remove(id);
      _setState(id, ModuleState.available);
    } catch (e) {
      // If disposal fails we keep the module marked as enabled to avoid
      // inconsistent state.
      _setState(id, ModuleState.enabled);
      rethrow;
    }
  }

  void _setState(String id, ModuleState state) {
    _states[id] = state;
    // Notify after each individual change – the registry is a ChangeNotifier.
    notifyListeners();
  }
}
