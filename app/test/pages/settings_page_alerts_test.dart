import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/pages/settings_page.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/memory_key_store.dart';

void main() {
  testWidgets('couper une alerte depuis les réglages est enregistré',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    useMemoryKeyStore();
    SharedPreferences.setMockInitialValues({});
    AppScope.resetForTest();
    final dir = Directory.systemTemp.createTempSync('kalix_settings_alerts_');
    addTearDown(() => dir.deleteSync(recursive: true));
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => dir.path,
    );
    await tester.runAsync(AppScope.init);

    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
    final label = find.text(NotificationKind.balance.label);
    for (var i = 0; i < 100 && label.evaluate().isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }

    await tester.tap(label);
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump(const Duration(milliseconds: 300));

    expect(await NotificationService.mutedKinds(), {NotificationKind.balance});
  });
}
