import 'package:kalix/services/local_sync_service.dart';
import 'package:kalix/services/crypto_pairing_service.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/models/peer.dart';

/// Service d'appairage sécurisé avec codes QR pour KALIX.
///
/// Ce service gère le cycle complet d'appairage entre appareils :
/// - Génération d'un code à usage unique (délégué à [LocalSyncService], seul
///   magasin réel du code — éviter d'en avoir un second qui ne communique
///   jamais avec lui, comme c'était le cas avant le correctif du 2026-12-15)
/// - Affichage sous forme de code texte (à convertir en QR code via l'UI)
/// - Vérification du code scanné
/// - Échange de clés cryptographiques (Ed25519, via [CryptoPairingService])
/// - Enregistrement de l'appareil apparié
///
/// Encore sans écran ni transport réseau : aucun appel nulle part dans
/// l'application (`lib/`) ni les tests avant le 2026-12-15. Les 4 bugs
/// corrigés ce jour-là le rendaient de toute façon inutilisable dès le
/// premier appel (voir `docs/KNOWN_ISSUES.md`).
class SecurePairingService {
  SecurePairingService._();
  static final SecurePairingService instance = SecurePairingService._();

  /// Génère un code d'appairage à 6 chiffres qui expire après 5 minutes.
  /// Returns the code string that can be displayed and scanned.
  Future<String> generatePairingCode({String? userId}) async {
    return LocalSyncService.instance.generatePairingCode(userId: userId);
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
    return LocalSyncService.instance.verifyPairingCode(inputCode, userId: userId);
  }

  /// Crée un nouvel appareil apparié suite à un appairage réussi.
  /// Cette méthode doit être appelée des deux côtés après vérification du
  /// code, avec la vraie clé publique Ed25519 de l'appareil distant (obtenue
  /// hors bande, par ex. via le QR code lui-même) : il n'y a pas d'appairage
  /// sécurisé sans échange réel de clé.
  Future<void> completePairing({
    required String peerDeviceId,
    required String peerDeviceName,
    required String peerPlatform,
    required String peerPublicKeyBase64,
    required String pairingCode,
    String? userId,
  }) async {
    final effectiveUserId = userId ?? AppScope.activeUserId;

    // Enregistrer l'appareil dans CryptoPairingService : c'est lui qui
    // consomme le code d'appairage (un seul magasin, une seule vérification).
    // Le code doit être vérifié pour le même utilisateur que celui qui l'a
    // généré, sans quoi `registerPeer` le rejette comme invalide.
    await CryptoPairingService.instance.registerPeer(
      peerId: peerDeviceId,
      peerPublicKeyBase64: peerPublicKeyBase64,
      pairingCode: pairingCode,
      userId: effectiveUserId,
    );

    // Enregistrer également dans LocalSyncService (métadonnées d'affichage).
    await LocalSyncService.instance.pairDevice(
      deviceId: peerDeviceId,
      deviceName: peerDeviceName,
      platform: peerPlatform,
      userId: effectiveUserId,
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
}
