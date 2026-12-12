// Audit tests for CryptoPairingService
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kalix/services/local_sync_service.dart';
import 'package:kalix/services/crypto_pairing_service.dart';
import 'package:kalix/services/crypto_service.dart';
import 'package:cryptography/cryptography.dart';
import 'dart:convert';

class _InMemoryKeyStore implements SecretKeyStore {
  String? _key;
  @override
  Future<String?> read() async => _key;
  @override
  Future<void> write(String keyBase64) async => _key = keyBase64;
  @override
  Future<void> delete() async => _key = null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const userX = 'audit_user_x';
  const userY = 'audit_user_y';
  late _InMemoryKeyStore keyStore;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    keyStore = _InMemoryKeyStore();
    CryptoService.debugSetKey(null);
    CryptoService.useKeyStore(keyStore);
  });

  test('private key is stored encrypted and not in plain text', () async {
    final service = CryptoPairingService.instance;
    // generate key pair
    final pub = await service.getPublicKey(userId: userX);
    expect(pub, isNotEmpty);
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString('kalix_device_private_key$userX');
    expect(stored, isNotNull);
    // L'enregistrement complet (JSON contenant la clé privée) est chiffré par
    // CryptoService : rien de la clé ne doit apparaître en clair.
    expect(stored!.startsWith('tena1:'), isTrue);
    expect(stored.contains('privateKey'), isFalse);
    expect(stored.contains(pub), isFalse);
    // Une fois déchiffré, l'enregistrement contient bien la clé privée.
    final json = jsonDecode(await CryptoService.decrypt(stored))
        as Map<String, dynamic>;
    expect(json.containsKey('privateKey'), isTrue);
    expect((json['privateKey'] as String), isNotEmpty);
  });

  test('isolation of peers per userId', () async {
    final pairing = CryptoPairingService.instance;
    final sync = LocalSyncService.instance;
    final codeX = await sync.generatePairingCode(userId: userX);
    final codeY = await sync.generatePairingCode(userId: userY);
    final algo = Ed25519();
    final remoteKey = await algo.newKeyPair();
    final remotePub = await remoteKey.extractPublicKey();
    final remoteBase64 = base64Encode((remotePub as SimplePublicKey).bytes);
    // Register for userX
    await pairing.registerPeer(
        peerId: 'devX',
        peerPublicKeyBase64: remoteBase64,
        pairingCode: codeX,
        userId: userX);
    // Register for userY
    await pairing.registerPeer(
        peerId: 'devY',
        peerPublicKeyBase64: remoteBase64,
        pairingCode: codeY,
        userId: userY);
    final peersX = await pairing.listPeers(userId: userX);
    final peersY = await pairing.listPeers(userId: userY);
    expect(peersX.length, 1);
    expect(peersY.length, 1);
    expect(peersX.first.peerId, 'devX');
    expect(peersY.first.peerId, 'devY');
  });

  test('malformed public key is rejected', () async {
    final pairing = CryptoPairingService.instance;
    final sync = LocalSyncService.instance;
    final code = await sync.generatePairingCode(userId: userX);
    const malformed = 'not_base64!!!';
    expect(
        () async => await pairing.registerPeer(
            peerId: 'bad',
            peerPublicKeyBase64: malformed,
            pairingCode: code,
            userId: userX),
        throwsA(isA<FormatException>()));
  });

  test('pairing code is single-use and prevents replay', () async {
    final pairing = CryptoPairingService.instance;
    final sync = LocalSyncService.instance;
    final code = await sync.generatePairingCode(userId: userX);
    final algo = Ed25519();
    final kp = await algo.newKeyPair();
    final pub = await kp.extractPublicKey();
    final pubBase64 = base64Encode((pub as SimplePublicKey).bytes);
    // first registration succeeds
    await pairing.registerPeer(
        peerId: 'replay',
        peerPublicKeyBase64: pubBase64,
        pairingCode: code,
        userId: userX);
    // second attempt with same code should fail
    expect(
        () async => await pairing.registerPeer(
            peerId: 'replay2',
            peerPublicKeyBase64: pubBase64,
            pairingCode: code,
            userId: userX),
        throwsA(isA<StateError>()));
  });

  test('persistence of key across simulated app restart', () async {
    final serviceA = CryptoPairingService.instance;
    final pubA = await serviceA.getPublicKey(userId: userX);
    // reset cached master key to simulate restart
    CryptoService.debugSetKey(null);
    final serviceB = CryptoPairingService.instance;
    final pubB = await serviceB.getPublicKey(userId: userX);
    expect(pubA, equals(pubB));
  });
}
