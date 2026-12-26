import 'dart:io';

import '../core/platform_info.dart';

/// Détection, au mieux, d'un appareil rooté (Android) ou jailbreaké (iOS).
///
/// Un appareil modifié peut neutraliser plusieurs protections (trousseau,
/// isolation des applications). On ne peut jamais le détecter de façon sûre —
/// un root bien caché passe inaperçu — donc ceci sert à **avertir**, jamais à
/// bloquer : aucune donnée n'est refusée sur cette seule base.
class DeviceIntegrityService {
  const DeviceIntegrityService._();

  /// Injection pour les tests (évite de toucher au vrai disque).
  static bool Function(String path)? pathExistsOverride;

  static const List<String> androidRootIndicators = [
    '/system/bin/su',
    '/system/xbin/su',
    '/sbin/su',
    '/system/app/Superuser.apk',
    '/data/adb/magisk',
    '/data/adb/modules',
  ];

  static const List<String> iosJailbreakIndicators = [
    '/Applications/Cydia.app',
    '/Library/MobileSubstrate/MobileSubstrate.dylib',
    '/usr/sbin/sshd',
    '/bin/bash',
    '/private/var/lib/apt/',
  ];

  static bool _exists(String path) {
    final override = pathExistsOverride;
    if (override != null) return override(path);
    try {
      return File(path).existsSync() || Directory(path).existsSync();
    } catch (_) {
      return false;
    }
  }

  /// Vrai si au moins un indicateur de la liste est présent.
  static bool hasAnyIndicator(List<String> indicators) =>
      indicators.any(_exists);

  /// Vrai si l'appareil montre des signes de root/jailbreak. Faux ailleurs
  /// (desktop, web) et en cas de doute.
  static bool isCompromised() {
    if (PlatformInfo.isAndroid) return hasAnyIndicator(androidRootIndicators);
    if (PlatformInfo.isIOS) return hasAnyIndicator(iosJailbreakIndicators);
    return false;
  }
}
