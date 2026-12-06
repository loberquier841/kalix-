// test/core/module_registry_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/core/module.dart';
import 'package:kalix/core/module_registry.dart';
import 'package:kalix/core/module_state.dart';
import 'dart:async';

/// Simple mock module that allows controlled async init/dispose behavior.
class MockModule extends KalixModule {
  final List<String> callLog;
  final Future<void> Function()? onInit;
  final Future<void> Function()? onDispose;

  MockModule({
    required String id,
    List<String> dependencies = const [],
    this.callLog = const [],
    this.onInit,
    this.onDispose,
  }) : super(id: id, dependencies: dependencies);

  @override
  Future<void> init() async {
    callLog.add('init:$id');
    if (onInit != null) await onInit!();
  }

  @override
  Future<void> disposeModule() async {
    callLog.add('dispose:$id');
    if (onDispose != null) await onDispose!();
  }
}

void main() {
  late ModuleRegistry registry;
  setUp(() {
    registry = ModuleRegistry();
  });

  test('normal activation and deactivation', () async {
    final log = <String>[];
    final mod = MockModule(id: 'a', callLog: log);
    registry.register(mod);
    await registry.enable('a');
    expect(registry.isEnabled('a'), isTrue);
    expect(registry.state('a'), ModuleState.enabled);
    expect(log, ['init:a']);
    await registry.disable('a');
    expect(registry.isEnabled('a'), isFalse);
    expect(registry.state('a'), ModuleState.available);
    expect(log, ['init:a', 'dispose:a']);
  });

  test('repeated activation is idempotent', () async {
    final log = <String>[];
    final mod = MockModule(id: 'b', callLog: log);
    registry.register(mod);
    await registry.enable('b');
    await registry.enable('b'); // second call should be no‑op
    expect(log, ['init:b']);
    expect(registry.isEnabled('b'), isTrue);
    await registry.disable('b');
    expect(log, ['init:b', 'dispose:b']);
  });

  test('simple dependency chain', () async {
    final log = <String>[];
    final a = MockModule(id: 'a', callLog: log);
    final b = MockModule(id: 'b', dependencies: ['a'], callLog: log);
    registry.register(a);
    registry.register(b);
    await registry.enable('b');
    // a must be initialised before b
    expect(log, ['init:a', 'init:b']);
    expect(registry.isEnabled('a'), isTrue);
    expect(registry.isEnabled('b'), isTrue);
    await registry.disable('b');
    expect(log, ['init:a', 'init:b', 'dispose:b']);
    // a stays enabled because it may be used elsewhere
    expect(registry.isEnabled('a'), isTrue);
  });

  test('shared dependency is initialised only once', () async {
    final log = <String>[];
    final shared = MockModule(id: 'c', callLog: log);
    final a = MockModule(id: 'a', dependencies: ['c'], callLog: log);
    final b = MockModule(id: 'b', dependencies: ['c'], callLog: log);
    registry.register(shared);
    registry.register(a);
    registry.register(b);
    await registry.enable('a');
    await registry.enable('b');
    // shared init should appear only once
    expect(log.where((e) => e == 'init:c').length, 1);
    expect(registry.isEnabled('c'), isTrue);
    expect(registry.isEnabled('a'), isTrue);
    expect(registry.isEnabled('b'), isTrue);
  });

  test('detect direct circular dependency', () async {
    final a = MockModule(id: 'a', dependencies: ['a'], callLog: []);
    registry.register(a);
    expect(() => registry.enable('a'), throwsA(isA<StateError>()));
    expect(registry.isEnabled('a'), isFalse);
  });

  test('detect indirect circular dependency', () async {
    final a = MockModule(id: 'a', dependencies: ['b'], callLog: []);
    final b = MockModule(id: 'b', dependencies: ['c'], callLog: []);
    final c = MockModule(id: 'c', dependencies: ['a'], callLog: []);
    registry.register(a);
    registry.register(b);
    registry.register(c);
    expect(() => registry.enable('a'), throwsA(isA<StateError>()));
    // none should be enabled
    expect(registry.isEnabled('a'), isFalse);
    expect(registry.isEnabled('b'), isFalse);
    expect(registry.isEnabled('c'), isFalse);
  });

  test('missing dependency throws', () async {
    final a = MockModule(id: 'a', dependencies: ['missing'], callLog: []);
    registry.register(a);
    expect(() => registry.enable('a'), throwsA(isA<ArgumentError>()));
  });

  test('initialisation failure rolls back only new modules', () async {
    final log = <String>[];
    final good = MockModule(id: 'good', callLog: log);
    final bad = MockModule(
      id: 'bad',
      dependencies: ['good'],
      callLog: log,
      onInit: () async => throw Exception('init fail'),
    );
    registry.register(good);
    registry.register(bad);
    // good should be enabled, then bad fails and is rolled back, good stays enabled
    await expectLater(registry.enable('bad'), throwsException);
    expect(registry.isEnabled('good'), isTrue);
    expect(registry.isEnabled('bad'), isFalse);
    // logs show init of good, then init of bad, then rollback dispose of bad (no call) and state reset
    expect(log, ['init:good', 'init:bad']);
  });

  test('disposal failure keeps module enabled', () async {
    final log = <String>[];
    final mod = MockModule(
      id: 'x',
      callLog: log,
      onDispose: () async => throw Exception('dispose fail'),
    );
    registry.register(mod);
    await registry.enable('x');
    expect(registry.isEnabled('x'), isTrue);
    // disabling should throw but module remains enabled
    await expectLater(registry.disable('x'), throwsException);
    expect(registry.isEnabled('x'), isTrue);
    // dispose was attempted
    expect(log, ['init:x', 'dispose:x']);
  });

  test('concurrent enables are serialized', () async {
    final log = <String>[];
    final a = MockModule(
      id: 'a',
      callLog: log,
      onInit: () async => await Future.delayed(Duration(milliseconds: 50)),
    );
    final b = MockModule(
      id: 'b',
      callLog: log,
      onInit: () async => await Future.delayed(Duration(milliseconds: 10)),
    );
    registry.register(a);
    registry.register(b);
    // start both enables without awaiting
    final f1 = registry.enable('a');
    final f2 = registry.enable('b');
    await Future.wait([f1, f2]);
    // both should be enabled and init order respects queue (a then b)
    expect(registry.isEnabled('a'), isTrue);
    expect(registry.isEnabled('b'), isTrue);
    // because of queue, a's init runs before b's even though b is faster
    expect(log, ['init:a', 'init:b']);
  });

  test('enable followed by concurrent disable respects order', () async {
    final log = <String>[];
    final mod = MockModule(
      id: 'm',
      callLog: log,
      onInit: () async => await Future.delayed(Duration(milliseconds: 30)),
      onDispose: () async => await Future.delayed(Duration(milliseconds: 10)),
    );
    registry.register(mod);
    final enableF = registry.enable('m');
    // start disable before enable finishes
    final disableF = registry.disable('m');
    await Future.wait([enableF, disableF]);
    // final state should be disabled because disable was queued after enable
    expect(registry.isEnabled('m'), isFalse);
    // log should show init then dispose in that order
    expect(log, ['init:m', 'dispose:m']);
  });

  test('registry notifies listeners on state changes', () async {
    final mod = MockModule(id: 'n', callLog: []);
    registry.register(mod);
    final changes = <ModuleState>[];
    registry.addListener(() {
      changes.add(registry.state('n')!);
    });
    await registry.enable('n');
    await registry.disable('n');
    expect(changes, [ModuleState.preparing, ModuleState.enabled, ModuleState.preparing, ModuleState.available]);
  });
}
