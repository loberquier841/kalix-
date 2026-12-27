import '../core/platform_info.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'linux_notify_stub.dart' if (dart.library.io) 'linux_notify_io.dart';

/// Ce que KALIX demande au système sans dépendance tierce : partage d'un
/// fichier et notification locale. Aucun serveur.
class SystemBridge {
  SystemBridge._();

  static const MethodChannel channel = MethodChannel('kalix/systeme');
  static const String _prefKey = 'kalix_device_alerts';

  static bool get canShare =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static bool get _linux =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.linux;

  static bool get canNotify =>
      canShare ||
      _linux ||
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.macOS);

  /// Ouvre le menu de partage avec une copie temporaire du texte.
  /// iPhone, iPad et Mac : texte lu dans une image par Vision, sur l'appareil.
  static bool get canReadImages => PlatformInfo.isIOS || PlatformInfo.isMacOS;

  static Future<String> readImage(Uint8List bytes) async => canReadImages
      ? await channel.invokeMethod<String>('readText', bytes) ?? ''
      : '';

  static Future<bool> shareText(String name, String content) async {
    if (!canShare) return false;
    try {
      return await channel.invokeMethod<bool>(
              'share', {'name': name, 'content': content}) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> alertsEnabled() async =>
      (await SharedPreferences.getInstance()).getBool(_prefKey) ?? false;

  /// Active ou coupe les notifications. Renvoie l'état réellement obtenu : un
  /// refus du système laisse l'option coupée.
  static Future<bool> setAlertsEnabled(bool wanted) async {
    var ok = false;
    if (wanted && _linux) {
      ok = await linuxNotifyAvailable();
    } else if (wanted && canNotify) {
      try {
        ok = await channel.invokeMethod<bool>('askNotifications') ?? false;
      } on PlatformException {
        ok = false;
      } on MissingPluginException {
        ok = false;
      }
    }
    await (await SharedPreferences.getInstance()).setBool(_prefKey, ok);
    return ok;
  }

  /// Affiche des notifications, sans montant : elles peuvent apparaître sur un
  /// écran verrouillé.
  static Future<void> notify(Iterable<String> titles) async {
    if (!canNotify || !await alertsEnabled()) return;
    for (final title in titles.take(3)) {
      if (_linux) {
        await linuxNotify(title);
        continue;
      }
      try {
        await channel.invokeMethod<void>('notify', {'title': title});
      } on PlatformException {
        return;
      } on MissingPluginException {
        return;
      }
    }
  }
}
