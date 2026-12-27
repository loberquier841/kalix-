import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/kalix_cloud_service.dart';

/// Les essais « serveur » ne tournent que si KALIX_CLOUD_TEST_URL pointe vers
/// `node deploy/web-worker/test/serve.mjs` (vraie API + SQLite). Sinon : ignorés.
void main() {
  test('clé de secours : aller-retour lisible (52 caractères)', () {
    final raw = KalixCloudService.randomBytes(32);
    final txt = KalixCloudService.formatRecoveryKey(raw);
    expect(txt.replaceAll('-', '').length, 52);
    expect(KalixCloudService.parseRecoveryKey(txt.toLowerCase().replaceAll('-', ' ')), raw);
    expect(() => KalixCloudService.parseRecoveryKey('ABCD-EFGH'), throwsA(isA<CloudException>()));
  });

  test('chiffrement : aller-retour, mauvaise clé et altération refusées', () async {
    final salt = KalixCloudService.randomBytes(16);
    final (auth1, enc1) = await KalixCloudService.deriveFromPassword('motdepasse-solide', salt, 1000);
    final (auth2, enc2) = await KalixCloudService.deriveFromPassword('motdepasse-solide', salt, 1000);
    final (auth3, enc3) = await KalixCloudService.deriveFromPassword('autre-mot-de-passe', salt, 1000);
    expect(auth1, auth2);
    expect(auth1, isNot(auth3));
    final sealed = await KalixCloudService.seal(enc1, utf8.encode('{"a":1}'));
    expect(utf8.decode(await KalixCloudService.open(enc2, sealed)), '{"a":1}');
    await expectLater(KalixCloudService.open(enc3, sealed), throwsA(isA<CloudException>()));
    final bytes = base64.decode(sealed)..[20] ^= 1;
    await expectLater(KalixCloudService.open(enc1, base64.encode(bytes)), throwsA(isA<CloudException>()));
    expect(utf8.decode(base64.decode(sealed), allowMalformed: true).contains('"a":1'), isFalse);
  });

  final url = Platform.environment['KALIX_CLOUD_TEST_URL'];
  test('compte complet contre la vraie API', () async {
    KalixCloudService svc() => KalixCloudService(baseUrl: url!, iterations: 200000);
    final a = svc(), b = svc();
    final email = 'essai${DateTime.now().millisecondsSinceEpoch}@exemple.fr';
    final recovery = await a.register(email, 'Premier-mot-de-passe-1');
    expect(recovery.replaceAll('-', '').length, 52);
    await expectLater(svc().register(email, 'Premier-mot-de-passe-1'), throwsA(isA<CloudException>()));
    expect(await a.push('{"transactions":[1,2,3]}', 0), 1);
    await b.login(email, 'Premier-mot-de-passe-1');
    final (v, txt) = await b.pull();
    expect((v, txt), (1, '{"transactions":[1,2,3]}'));
    await expectLater(b.push('{"x":1}', 0), throwsA(isA<CloudConflict>()));
    expect(await b.push('{"x":2}', 1), 2);
    expect((await a.devices()).length, 2);
    await expectLater(svc().login(email, 'mauvais-mot-de-passe'), throwsA(isA<CloudException>()));
    // mot de passe perdu → clé de secours
    final c = svc();
    await c.recover(email, recovery, 'nouveau-mot-de-passe');
    await expectLater(a.devices(), throwsA(isA<CloudException>())); // sessions révoquées
    await c.login(email, 'nouveau-mot-de-passe');
    expect((await c.pull()).$2, '{"x":2}'); // données intactes
    await expectLater(c.deleteAccount('mauvais-mot-de-passe'), throwsA(isA<CloudException>()));
    await c.deleteAccount('nouveau-mot-de-passe');
    await expectLater(svc().login(email, 'nouveau-mot-de-passe'), throwsA(isA<CloudException>()));
  }, skip: url == null ? 'KALIX_CLOUD_TEST_URL non défini' : false, timeout: const Timeout(Duration(minutes: 8)));
}
