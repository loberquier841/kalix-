/// Parcours complet contre le vrai code du serveur, lancé en local avec Node.
/// Ignoré si Node n'est pas installé.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/kalix_cloud_service.dart';

void main() {
  final script = File('../deploy/web-worker/test/serve.mjs');
  Process? server;
  final mails = <String>[];
  var ready = false;

  setUpAll(() async {
    if (!script.existsSync()) return;
    try {
      final free = await ServerSocket.bind('127.0.0.1', 0);
      final port = free.port;
      await free.close();
      server = await Process.start('node', [script.path, '$port']);
      final lines = server!.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .asBroadcastStream();
      lines.listen((l) {
        if (l.startsWith('MAIL ')) mails.add(l);
      });
      await lines
          .firstWhere((l) => l == 'prêt')
          .timeout(const Duration(seconds: 15));
      ready = true;
      _url = 'http://127.0.0.1:$port';
    } on ProcessException {
      // Node absent.
    }
  });

  tearDownAll(() => server?.kill());

  test('compte, vérification, créateur, avis, synchro, suppression', () async {
    if (!ready) {
      markTestSkipped('Node absent');
      return;
    }
    KalixCloudService client() =>
        KalixCloudService(baseUrl: _url, iterations: 200000);

    final admin = client();
    expect(await admin.status(), CloudStatus.ready);
    final recovery =
        await admin.register('claude@kalix.test', 'mot de passe essai 1');
    expect((await admin.me()).admin, isFalse);
    await admin.sendVerificationCode();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final code = RegExp(r'\d{6}').firstMatch(mails.single)!.group(0)!;
    await admin.verifyEmail(code);
    final me = await admin.me();
    expect(me.verified, isTrue);
    expect(me.admin, isTrue);

    await client().sendFeedback('idee', 'Ajouter les cartes');
    expect((await admin.adminFeedback()).single.text, 'Ajouter les cartes');
    expect((await admin.adminStats())['comptes'], 1);

    expect(await admin.push('{"essai":true}', 0), 1);
    final other = client();
    await other.login('claude@kalix.test', 'mot de passe essai 1');
    expect((await other.pull()).$2, '{"essai":true}');
    expect((await admin.devices()).length, 2);
    await expectLater(other.push('{}', 0), throwsA(isA<CloudConflict>()));

    await client().recover(
        'claude@kalix.test', recovery, 'un autre mot de passe 2');
    final again = client();
    await again.login('claude@kalix.test', 'un autre mot de passe 2');
    expect((await again.pull()).$2, '{"essai":true}');

    // Oubli par e-mail : refusé tant qu'il n'est pas activé, puis fonctionnel.
    final before = mails.length;
    await client().requestEmailReset('claude@kalix.test');
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(mails.length, before);
    await again.setEmailReset(true);
    expect((await again.me()).escrow, isTrue);
    await client().requestEmailReset('claude@kalix.test');
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final resetCode =
        RegExp(r'code : (\d{6})').firstMatch(mails.last)!.group(1)!;
    await client().finishEmailReset(
        'claude@kalix.test', resetCode, 'troisieme mot de passe 3');
    await again.login('claude@kalix.test', 'troisieme mot de passe 3');
    expect((await again.pull()).$2, '{"essai":true}');

    await again.deleteAccount('troisieme mot de passe 3');
    await expectLater(
        client().login('claude@kalix.test', 'troisieme mot de passe 3'),
        throwsA(isA<CloudException>()));
  }, timeout: const Timeout(Duration(minutes: 3)));
}

String _url = '';
