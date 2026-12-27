/// Identité de cet appareil pour la synchronisation. La plateforme n'est
/// qu'une indication d'affichage : aucune règle ne dépend d'elle.
library;

import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/platform_info.dart';

class DeviceIdentity {
  const DeviceIdentity(this.id, this.name, this.platform);

  final String id;
  final String name;
  final String platform;

  Map<String, String> toJson() => {'id': id, 'name': name, 'platform': platform};

  /// Lit une identité reçue du réseau ; null si elle est incomplète.
  static DeviceIdentity? fromJson(Object? json) {
    if (json is! Map) return null;
    String? text(String key) {
      final v = json[key];
      return v is String && v.isNotEmpty && v.length <= 64 ? v : null;
    }

    final id = text('id');
    if (id == null) return null;
    return DeviceIdentity(id, text('name') ?? 'Appareil', text('platform') ?? 'inconnue');
  }

  static const _prefsKey = 'kalix_device_id';

  static Future<DeviceIdentity> current() async {
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString(_prefsKey);
    if (id == null) {
      final random = Random.secure();
      id = base64UrlEncode(List.generate(16, (_) => random.nextInt(256)));
      await prefs.setString(_prefsKey, id);
    }
    final platform = PlatformInfo.name;
    return DeviceIdentity(id, 'Appareil $platform', platform);
  }
}
