/// Détection de plateforme compatible web.
///
/// `dart:io` `Platform` lève une exception dans un navigateur ; ce module le
/// remplace. Sur natif, il délègue à `Platform` (comportement inchangé). Sur le
/// web, **aucune** plateforme native n'est vraie : un navigateur sur Mac n'est
/// pas « macOS natif » (pas de canal de plateforme, pas de SQLite FFI, pas de
/// trousseau système).
library;

import 'platform_info_io.dart'
    if (dart.library.js_interop) 'platform_info_web.dart' as impl;

class PlatformInfo {
  const PlatformInfo._();

  static bool get isWeb => impl.isWeb;
  static bool get isMacOS => impl.isMacOS;
  static bool get isWindows => impl.isWindows;
  static bool get isLinux => impl.isLinux;
  static bool get isAndroid => impl.isAndroid;
  static bool get isIOS => impl.isIOS;

  /// Ordinateur natif (SQLite FFI, fichiers du système).
  static bool get isDesktopNative => isMacOS || isWindows || isLinux;

  /// Nom lisible pour les rapports de diagnostic.
  static String get name => impl.name;
}
