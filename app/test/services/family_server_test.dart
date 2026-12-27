// De bout en bout contre le serveur d'essai :
//   node deploy/web-worker/test/serve.mjs 8799
//   KALIX_TEST_SERVER=http://localhost:8799 flutter test test/services/family_server_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/family_service.dart';
import 'package:kalix/services/kalix_cloud_service.dart';

void main() {
  final server = Platform.environment['KALIX_TEST_SERVER'];

  test('clé enveloppée lisible par son seul destinataire', () async {
    final x = X25519();
    final ana = await x.newKeyPair(), bo = await x.newKeyPair();
    final group = SecretKey(List.filled(32, 7));
    final wrapped = await FamilyService.wrap(
        group, _b64((await ana.extractPublicKey()).bytes));
    expect(await (await FamilyService.unwrap(wrapped, ana)).extractBytes(),
        List.filled(32, 7));
    await expectLater(
        FamilyService.unwrap(wrapped, bo), throwsA(isA<CloudException>()));
  });

  test('partage égal entre adultes, au centime', () {
    final month = DateTime(2026, 12);
    final data = FamilyData('Maison', expenses: [
      FamilyExpense('1', 'Courses', 1001, 'a', month),
      FamilyExpense('2', 'Vieux', 500, 'b', DateTime(2026, 11)),
    ]);
    final balances = data.balances(month, ['a', 'b']);
    expect(balances, {'a': 500, 'b': -500});
    expect(balances.values.fold(0, (a, b) => a + b), 0);
  });

  test('deux puis trois personnes, plafond, rôle lecture et retrait',
      () async {
    Future<FamilyService> person(String name) async {
      final cloud =
          KalixCloudService(baseUrl: server!, iterations: 200000);
      final email =
          '$name${DateTime.now().microsecondsSinceEpoch}@exemple.fr';
      await cloud.register(email, 'motdepasse-essai-42');
      return FamilyService(cloud);
    }

    final ana = await person('ana'), kid = await person('kid');
    final view = await person('view');
    final id = await ana.create('Maison');
    await kid.join(await ana.invite(id, 'enfant'));
    await view.join(await ana.invite(id, 'lecteur'));
    expect((await kid.load()).single.data, isNull);

    // L'administrateur n'a rien à faire : la preuve du code suffit.
    var group = (await ana.sync()).single;
    expect(group.members.every((m) => m.ready), isTrue);
    final kidId = (await kid.load()).single.me;
    await ana.update(id, (d) => d.caps[kidId] = 2000);
    await kid.addExpense(id, 'Cinéma', 900, DateTime.now());
    await expectLater(kid.addExpense(id, 'Jeu', 6000, DateTime.now()),
        throwsA(isA<CloudException>()));
    await expectLater(view.addExpense(id, 'x', 1, DateTime.now()),
        throwsA(isA<CloudException>()));
    expect((await view.load()).single.data!.expenses.single.label, 'Cinéma');

    final oldKey = (await kid.load()).single.key!;
    await ana.remove(id, kidId);
    expect(await kid.load(), isEmpty);
    group = (await view.load()).single;
    expect(group.data!.expenses.single.cents, 900);
    expect(await group.key!.extractBytes(),
        isNot(await oldKey.extractBytes()));
    await ana.dissolve(id);
    expect(await view.load(), isEmpty);
  }, skip: server == null ? 'serveur d’essai non lancé' : false);
}

String _b64(List<int> bytes) => base64.encode(bytes);
