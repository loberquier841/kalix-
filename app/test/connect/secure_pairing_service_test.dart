import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/connect/pairing/secure_pairing_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

import '../helpers/memory_key_store.dart';

/// `SecurePairingService` n'avait jamais été appelé nulle part (ni `lib/`, ni
/// `test/`) avant le 2026-12-15 : il était inutilisable dès le premier appel.
/// `instance` était un champ statique qui se référençait lui-même
/// (`SecurePairingService.instance = SecurePairingService.instance`), ce qui
/// provoque un débordement de pile à la première lecture ; le code
/// d'appairage était une concaténation de texte ("100000 + 435201" au lieu
/// d'un vrai nombre) stocké dans un magasin que `CryptoPairingService` ne
/// consultait jamais ; et `completePairing` enregistrait toujours une clé
/// publique vide, que `registerPeer` rejette pourtant (32 octets attendus).
/// Corrigé en déléguant entièrement le code d'appairage à `LocalSyncService`
/// (magasin unique) et en exigeant la vraie clé publique de l'appareil
/// distant. Toujours sans écran ni transport réseau : ce test vérifie
/// seulement que le service ne plante plus et fait ce qu'il annonce.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const testUser = 'test_secure_pairing_user';

  setUp(() {
    useMemoryKeyStore();
    SharedPreferences.setMockInitialValues({});
  });

  test('l\'instance singleton ne provoque plus de débordement de pile', () {
    expect(() => SecurePairingService.instance, returnsNormally);
    expect(SecurePairingService.instance, same(SecurePairingService.instance));
  });

  test('génère un vrai code numérique à 6 chiffres (pas du texte concaténé)', () async {
    final code = await SecurePairingService.instance
        .generatePairingCode(userId: testUser);
    expect(int.tryParse(code), isNotNull);
    expect(code.length, 6);
  });

  test('complète un appairage de bout en bout avec une vraie clé Ed25519', () async {
    final pairing = SecurePairingService.instance;
    final code = await pairing.generatePairingCode(userId: testUser);

    final algo = Ed25519();
    final remoteKeyPair = await algo.newKeyPair();
    final remotePublicKey = await remoteKeyPair.extractPublicKey();
    final remotePublicKeyBase64 = base64Encode(remotePublicKey.bytes);

    await pairing.completePairing(
      peerDeviceId: 'remote_device_e2e',
      peerDeviceName: 'MacBook de test',
      peerPlatform: 'macos',
      peerPublicKeyBase64: remotePublicKeyBase64,
      pairingCode: code,
      userId: testUser,
    );

    final devices = await pairing.listPairedDevices(userId: testUser);
    expect(devices.map((d) => d.peerId), contains('remote_device_e2e'));

    await pairing.revokePairing(peerDeviceId: 'remote_device_e2e', userId: testUser);
    final afterRevoke = await pairing.listPairedDevices(userId: testUser);
    expect(afterRevoke.firstWhere((d) => d.peerId == 'remote_device_e2e').revoked, isTrue);
  });

  test('refuse un code d\'appairage invalide ou expiré', () async {
    final pairing = SecurePairingService.instance;
    final algo = Ed25519();
    final remoteKeyPair = await algo.newKeyPair();
    final remotePublicKey = await remoteKeyPair.extractPublicKey();

    expect(
      () => pairing.completePairing(
        peerDeviceId: 'remote_device_bad_code',
        peerDeviceName: 'Appareil inconnu',
        peerPlatform: 'android',
        peerPublicKeyBase64: base64Encode(remotePublicKey.bytes),
        pairingCode: '000000',
        userId: testUser,
      ),
      throwsStateError,
    );
  });
}
