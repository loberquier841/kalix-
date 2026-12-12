import 'package:flutter_test/flutter_test.dart';
import '../helpers/memory_key_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kalix/services/local_sync_service.dart';
import 'package:kalix/services/crypto_pairing_service.dart';
import 'package:cryptography/cryptography.dart';
import 'dart:convert';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const testUser = 'test_user2';

  setUp(() {
    useMemoryKeyStore();
    SharedPreferences.setMockInitialValues({});
  });

  group('CryptoPairingService', () {
    test('generate key pair and retrieve public key', () async {
      final service = CryptoPairingService.instance;
      final publicKey = await service.getPublicKey(userId: testUser);
      expect(publicKey, isNotEmpty);
    });

    test('register peer with valid pairing code', () async {
      final pairingService = CryptoPairingService.instance;
      final sync = LocalSyncService.instance;
      // Generate code
      final code = await sync.generatePairingCode(userId: testUser);

      // Simulate remote peer key generation
      final Ed25519 algo = Ed25519();
      final remoteKeyPair = await algo.newKeyPair();
      final remotePub = await remoteKeyPair.extractPublicKey();
      final remotePubBase64 = base64Encode(remotePub.bytes);

      // Register peer
      await pairingService.registerPeer(
        peerId: 'remote_device_1',
        peerPublicKeyBase64: remotePubBase64,
        pairingCode: code,
        userId: testUser,
      );

      final peers = await pairingService.listPeers(userId: testUser);
      expect(peers.length, 1);
      expect(peers.first.peerId, 'remote_device_1');
    });

    test('register peer fails with invalid code', () async {
      final pairingService = CryptoPairingService.instance;
      final sync = LocalSyncService.instance;
      // Generate a valid code but do not use it
      await sync.generatePairingCode(userId: testUser);

      final Ed25519 algo = Ed25519();
      final remoteKeyPair = await algo.newKeyPair();
      final remotePub = await remoteKeyPair.extractPublicKey();
      final remotePubBase64 = base64Encode(remotePub.bytes);

      expect(
        () async => await pairingService.registerPeer(
          peerId: 'remote_device_2',
          peerPublicKeyBase64: remotePubBase64,
          pairingCode: '000000', // wrong code
          userId: testUser,
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('revoke peer', () async {
      final pairingService = CryptoPairingService.instance;
      final sync = LocalSyncService.instance;
      final code = await sync.generatePairingCode(userId: testUser);

      final Ed25519 algo = Ed25519();
      final remoteKeyPair = await algo.newKeyPair();
      final remotePub = await remoteKeyPair.extractPublicKey();
      final remotePubBase64 = base64Encode(remotePub.bytes);

      await pairingService.registerPeer(
        peerId: 'remote_device_3',
        peerPublicKeyBase64: remotePubBase64,
        pairingCode: code,
        userId: testUser,
      );

      await pairingService.revokePeer(peerId: 'remote_device_3', userId: testUser);
      final peers = await pairingService.listPeers(userId: testUser);
      expect(peers.first.revoked, isTrue);
    });
  });
}
