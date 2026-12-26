import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/crypto_service.dart';
import 'package:kalix/services/legacy_key_migration.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/memory_key_store.dart';

class _RefusingStore extends MemoryKeyStore {
  @override
  Future<void> write(String keyBase64) async =>
      throw StateError('-34018 A required entitlement is not present');
}

class _ForgetfulStore extends MemoryKeyStore {
  @override
  Future<void> write(String keyBase64) async {}
}

void main() {
  const oldKey = 'MDEyMzQ1Njc4OWFiY2RlZjAxMjM0NTY3ODlhYmNkZWY=';
  Future<String?> inPrefs() async => (await SharedPreferences.getInstance())
      .getString(PreferencesKeyStore.keyName);

  setUp(() => SharedPreferences.setMockInitialValues(
      {PreferencesKeyStore.keyName: oldKey}));
  tearDown(CryptoService.invalidate);

  test('des données chiffrées avec l’ancienne clé restent lisibles', () async {
    CryptoService.useKeyStore(MemoryKeyStore()..value = oldKey);
    final stored = await CryptoService.encrypt('Courses');

    final keychain = MemoryKeyStore();
    CryptoService.useKeyStore(LegacyKeyMigratingStore(keychain));
    expect(await CryptoService.decrypt(stored), 'Courses');
    expect(keychain.value, oldKey);
    expect(await inPrefs(), isNull);
  });

  test('trousseau en panne : erreur, et la clé n’est pas perdue', () async {
    await expectLater(
        LegacyKeyMigratingStore(_RefusingStore()).read(), throwsStateError);
    expect(await inPrefs(), oldKey);
  });

  test('écriture non confirmée : la clé n’est pas effacée', () async {
    await expectLater(LegacyKeyMigratingStore(_ForgetfulStore()).read(),
        throwsA(isA<CryptoException>()));
    expect(await inPrefs(), oldKey);
  });

  test('une clé déjà dans le trousseau n’est jamais remplacée', () async {
    final keychain = MemoryKeyStore()..value = 'autre';
    expect(await LegacyKeyMigratingStore(keychain).read(), 'autre');
    expect(keychain.value, 'autre');
    expect(await inPrefs(), oldKey);
  });

  test('installation neuve : aucune clé', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await LegacyKeyMigratingStore(MemoryKeyStore()).read(), isNull);
  });
}
