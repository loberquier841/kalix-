/// Service de synchronisation locale pair-à-pair pour KALIX (Mac <-> Android).
///
/// Principes :
/// - 100 % local et décentralisé sur le réseau Wi-Fi local ;
/// - Aucun serveur cloud payant n'est nécessaire ;
/// - Appairage sécurisé avec échange d'identifiants d'appareil ;
/// - Stockage des paires d'appareils dans les préférences partagées.
library;

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kalix/services/app_scope.dart';
import 'dart:math';

/// Statut de synchronisation d'un appareil.
enum DeviceSyncStatus {
  paired,
  connected,
  disconnected,
  revoked,
}

/// Identifiant unique d'un appareil.
class DeviceId {
  final String value;
  DeviceId(this.value);
  @override
  String toString() => value;
  @override
  bool operator ==(Object other) =>
      identical(other, this) || other is DeviceId && other.value == value;
  @override
  int get hashCode => value.hashCode;
}

/// Représentation d'un appareil apparié avec état de synchronisation.
@immutable
class PairedDevice {
  final DeviceId deviceId;
  final String deviceName;
  final String platform; // macos, android, windows, linux
  final DateTime pairedAt;
  final DateTime lastSyncAt;
  final DeviceSyncStatus status;

  const PairedDevice({
    required this.deviceId,
    required this.deviceName,
    required this.platform,
    required this.pairedAt,
    required this.lastSyncAt,
    this.status = DeviceSyncStatus.paired,
  });

  Map<String, dynamic> toJson() => {
        'deviceId': deviceId.value,
        'deviceName': deviceName,
        'platform': platform,
        'pairedAt': pairedAt.toIso8601String(),
        'lastSyncAt': lastSyncAt.toIso8601String(),
        'status': status.name,
      };

  factory PairedDevice.fromJson(Map<String, dynamic> json) => PairedDevice(
        deviceId: DeviceId(json['deviceId'] as String),
        deviceName: json['deviceName'] as String,
        platform: json['platform'] as String? ?? 'unknown',
        pairedAt: DateTime.parse(json['pairedAt'] as String),
        lastSyncAt: DateTime.parse(json['lastSyncAt'] as String),
        status: DeviceSyncStatus.values.firstWhere(
          (s) => s.name == json['status'],
          orElse: () => DeviceSyncStatus.paired,
        ),
      );

  @override
  bool operator ==(Object other) =>
      identical(other, this) || other is PairedDevice && other.deviceId.value == deviceId.value;

  @override
  int get hashCode => deviceId.value.hashCode;

  PairedDevice copyWith({
    String? deviceName,
    DateTime? lastSyncAt,
    DeviceSyncStatus? status,
  }) {
    return PairedDevice(
      deviceId: deviceId,
      deviceName: deviceName ?? this.deviceName,
      platform: platform,
      pairedAt: pairedAt,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
      status: status ?? this.status,
    );
  }
}

/// Gère le stockage et le cycle de vie des appareils appariés pour la synchronisation locale.
class LocalSyncService {
  // Singleton
  LocalSyncService._();
  static final LocalSyncService instance = LocalSyncService._();

  static const String _storageKey = 'kalix_paired_devices_';
  static const String _pairingCodeKey = 'kalix_pairing_codes_';
  static const int maxPairingAttempts = 5;

  String _key(String userId) => '$_storageKey$userId';
  String _codeKey(String userId) => '$_pairingCodeKey$userId';

  // ---------- Pairing code management ----------
  /// Generates a 6‑digit numeric pairing code that expires after 5 minutes.
  /// Returns the code string. The code is stored in SharedPreferences for the
  /// current user together with the generation timestamp.
  Future<String> generatePairingCode({String? userId}) async {
    userId ??= AppScope.activeUserId;
    final rng = Random.secure();
    final code = (rng.nextInt(900000) + 100000).toString(); // 100000‑999999
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final prefs = await SharedPreferences.getInstance();
    final map = {'code': code, 'ts': now};
    await prefs.setString(_codeKey(userId), jsonEncode(map));
    return code;
  }

  /// Validates a pairing code. Returns true if the code matches the stored one
  /// and is not older than 5 minutes. The stored code is cleared on success,
  /// on expiry, and after [maxPairingAttempts] wrong inputs.
  Future<bool> verifyPairingCode(String inputCode, {String? userId}) async {
    userId ??= AppScope.activeUserId;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_codeKey(userId));
    if (raw == null) return false;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final storedCode = map['code'] as String?;
      final ts = map['ts'] as int?;
      if (storedCode == null || ts == null) return false;
      final age = DateTime.now().toUtc().millisecondsSinceEpoch - ts;
      if (age > 5 * 60 * 1000) {
        await prefs.remove(_codeKey(userId));
        return false;
      }
      if (storedCode == inputCode) {
        await prefs.remove(_codeKey(userId));
        return true;
      }
      final failures = (map['failures'] as int? ?? 0) + 1;
      if (failures >= maxPairingAttempts) {
        await prefs.remove(_codeKey(userId));
      } else {
        await prefs.setString(
            _codeKey(userId), jsonEncode({...map, 'failures': failures}));
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  // ---------- Existing methods ----------
  /// Retourne la liste des appareils appariés pour l'utilisateur courant.
  Future<List<PairedDevice>> getPairedDevices({String? userId}) async {
    userId ??= AppScope.activeUserId;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key(userId)) ?? [];
    final list = <PairedDevice>[];
    for (final str in raw) {
      try {
        list.add(PairedDevice.fromJson(jsonDecode(str) as Map<String, dynamic>));
      } catch (_) {}
    }
    return list;
  }

  /// Appareille un nouvel appareil avec un code à 6 chiffres (expirant après 5 min).
  /// L'appairage doit être confirmé manuellement des deux côtés.
  Future<void> pairDevice({
    required String deviceId,
    required String deviceName,
    required String platform,
    required String userId,
  }) async {
    final device = PairedDevice(
      deviceId: DeviceId(deviceId),
      deviceName: deviceName,
      platform: platform,
      pairedAt: DateTime.now(),
      lastSyncAt: DateTime.now(),
    );

    final list = await getPairedDevices(userId: userId);
    list.removeWhere((d) => d.deviceId.value == deviceId);
    list.add(device);
    await _persistDevices(list, userId: userId);
  }

  /// Révoque un appareil apparié, le marquant comme désactivé.
  Future<void> revokeDevice({required String deviceId, required String userId}) async {
    final list = await getPairedDevices(userId: userId);
    final index = list.indexWhere((d) => d.deviceId.value == deviceId);
    if (index >= 0) {
      final updated = list[index].copyWith(status: DeviceSyncStatus.revoked);
      list[index] = updated;
      await _persistDevices(list, userId: userId);
    }
  }

  /// Retire définitivement un appareil de la liste.
  Future<void> removeDevice({required String deviceId, required String userId}) async {
    final list = await getPairedDevices(userId: userId);
    list.removeWhere((d) => d.deviceId.value == deviceId);
    await _persistDevices(list, userId: userId);
  }

  /// Met à jour la date de dernière synchronisation pour un appareil apparié.
  Future<void> updateLastSync({required String deviceId, required String userId}) async {
    final list = await getPairedDevices(userId: userId);
    final index = list.indexWhere((d) => d.deviceId.value == deviceId);
    if (index >= 0) {
      final updated = list[index].copyWith(lastSyncAt: DateTime.now());
      list[index] = updated;
      await _persistDevices(list, userId: userId);
    }
  }

  /// Convertit une liste d'appareils en chaîne de caractères pour stockage SharedPreferences.
  Future<void> _persistDevices(List<PairedDevice> list, {required String userId}) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = list.map((d) => jsonEncode(d.toJson())).toList();
    await prefs.setStringList(_key(userId), raw);
  }
}
