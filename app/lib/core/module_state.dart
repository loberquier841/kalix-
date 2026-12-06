// lib/core/module_state.dart

/// Represents the lifecycle state of a KALIX module.
///
/// * `unavailable` – the module cannot be used (e.g., missing dependencies or not compiled).
/// * `preparing`   – the module is being initialised (dependencies are being enabled).
/// * `available`   – the module is registered and ready to be enabled.
/// * `enabled`     – the module is active and its services are running.
enum ModuleState { unavailable, preparing, available, enabled }
