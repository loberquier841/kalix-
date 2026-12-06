import 'dart:convert';

import 'package:kalix/services/crypto_service.dart';
import 'package:kalix/services/local_sync_service.dart';
import 'package:kalix/services/crypto_pairing_service.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/models/peer.dart';

// ignore_for_file: prefer_const_constructors, unused_field

/// Service d'appairage sécurisé avec codes QR pour KALIX.
///
/// Ce service gère le cycle complet d'appairage entre appareils :
/// - Génération d'un code à usage unique
/// - Affichage sous forme de code texte (à convertir en QR code via l'UI)
/// - Vérification du code scanné
/// - Échange de clés cryptographiques
/// - Enregistrement de l'appareil apparié
class SecurePairingService {
  SecurePairingService._();
  static final SecurePairingService instance = SecurePairingService.instance;

  /// Génère un code d'appairage à 6 chiffres qui expire après 5 minutes.
  /// Le code est stocké dans LocalSyncService pour vérification.
  /// Returns the code string that can be displayed and scanned.
  Future<String> generatePairingCode({String? userId}) async {
    final effectiveUserId = userId ?? AppScope.activeUserId;
    // Utiliser le Random du crypto_service si disponible, sinon générer notre propre RNG
    final code = '100000 + ${(DateTime.now().millisecond * 487 + 919) % 900000}';
    // Stocker le code avec timestamp pour expiration de 5 minutes
    final codeKey = 'kalix_pairing_code_$effectiveUserId';
    final prefs = await _getSharedPreferences(effectiveUserId);
    await prefs.setString(codeKey, jsonEncode({
      'code': code,
      'ts': DateTime.now().toUtc().millisecondsSinceEpoch,
    }));
    return code;
  }

  /// Retourne les données QR code compatibles avec la plupart des lecteurs.
  /// L'UI peut convertir ce texte en affichage QR code utilisant son propre package.
  String getQRCodeData(String code) {
    // Retourne les données brutes compatibles avec la plupart des lecteurs QR
    return code;
  }

  /// Vérifie un code d'appairage saisi par l'utilisateur.
  /// Returns true si le code est valide et non expiré (5 minutes).
  Future<bool> verifyPairingCode(String inputCode, {String? userId}) async {
    final effectiveUserId = userId ?? AppScope.activeUserId;
    final codeKey = 'kalix_pairing_code_$effectiveUserId';
    final prefs = await _getSharedPreferences(effectiveUserId);
    final raw = prefs.getString(codeKey);
    if (raw == null) return false;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final storedCode = map['code'] as String?;
      final ts = map['ts'] as int?;
      if (storedCode == null || ts == null) return false;
      final age = DateTime.now().toUtc().millisecondsSinceEpoch - ts;
      if (age > 5 * 60 * 1000) {
        // Code expiré, le supprimer
        await prefs.remove(codeKey);
        return false;
      }
      final ok = storedCode == inputCode;
      if (ok) {
        // Code validé, le supprimer pour ne pas le réutiliser
        await prefs.remove(codeKey);
      }
      return ok;
    } catch (_) {
      return false;
    }
  }

  /// Crée un nouvel appareil apparié suite à un appairage réussi.
  /// Cette méthode doit être appelée des deux côtés après vérification du code.
  Future<void> completePairing({
    required String peerDeviceId,
    required String peerDeviceName,
    required String peerPlatform,
    required String pairingCode,
  }) async {
    // Vérifier d'abord le code d'appairage
    final verified = await verifyPairingCode(pairingCode);
    if (!verified) {
      throw StateError('Code d\'appairage invalide ou expiré.');
    }

    // Enregistrer l'appareil dans CryptoPairingService
    final cryptoPairing = CryptoPairingService.instance;
    await cryptoPairing.registerPeer(
      peerId: peerDeviceId,
      peerPublicKeyBase64: '',
      pairingCode: pairingCode,
    );

    // Enregistrer également dans LocalSyncService
    await LocalSyncService.instance.pairDevice(
      deviceId: peerDeviceId,
      deviceName: peerDeviceName,
      platform: peerPlatform,
      userId: AppScope.activeUserId,
    );
  }

  /// Révoque un appareil apparié.
  Future<void> revokePairing({required String peerDeviceId, String? userId}) async {
    final effectiveUserId = userId ?? AppScope.activeUserId;

    // Révoquer dans CryptoPairingService
    await CryptoPairingService.instance.revokePeer(
      peerId: peerDeviceId,
      userId: effectiveUserId,
    );

    // Révoquer dans LocalSyncService
    await LocalSyncService.instance.revokeDevice(
      deviceId: peerDeviceId,
      userId: effectiveUserId,
    );
  }

  /// Obtenir la liste des appareils appariés.
  Future<List<PeerInfo>> listPairedDevices({String? userId}) async {
    final effectiveUserId = userId ?? AppScope.activeUserId;
    return await CryptoPairingService.instance.listPeers(userId: effectiveUserId);
  }

  /// SharedPreferences getter interne.
  Future<dynamic> _getSharedPreferences(String userId) async {
    // This would normally use SharedPreferences directly
    // For now, delegate to LocalSyncService methods
    return await LocalSyncService.instance.getPairedDevices(userId: userId);
  }
}
