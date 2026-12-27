import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kalix/services/system_bridge.dart';
import 'package:kalix/services/update_check.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  test('comparaison de versions', () {
    expect(UpdateCheck.isNewer('v1.0.1', '1.0.0+1'), isTrue);
    expect(UpdateCheck.isNewer('v1.0.0', '1.0.0+1'), isFalse);
    expect(UpdateCheck.isNewer('0.9', '1.0.0'), isFalse);
  });

  test('messages de la recherche de mise à jour', () async {
    Future<String> answer(int code, String body) => UpdateCheck.run('1.0.0',
        client: MockClient((_) async => http.Response(body, code)));
    expect(await answer(404, ''), 'Aucune version n’est encore publiée.');
    expect(await answer(200, '{"tag_name":"v2.0.0"}'),
        'La version 2.0.0 est disponible.');
    expect(await answer(200, '{"tag_name":"v1.0.0"}'), 'KALIX est à jour.');
    expect(await answer(200, 'pas du json'), contains('impossible'));
  });

  test('notifications : rien sans accord, refus respecté', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    SharedPreferences.setMockInitialValues({});
    final calls = <String>[];
    var allow = false;
    binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemBridge.channel, (call) async {
      calls.add(call.method);
      return call.method == 'askNotifications' ? allow : null;
    });

    await SystemBridge.notify(['Budget dépassé']);
    expect(calls, isEmpty);
    expect(await SystemBridge.setAlertsEnabled(true), isFalse);
    await SystemBridge.notify(['Budget dépassé']);
    expect(calls, ['askNotifications']);
    allow = true;
    expect(await SystemBridge.setAlertsEnabled(true), isTrue);
    await SystemBridge.notify(['Budget dépassé']);
    expect(calls.last, 'notify');
    debugDefaultTargetPlatformOverride = null;
  });
}
