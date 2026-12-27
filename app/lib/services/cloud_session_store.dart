/// Rester connecté d'un lancement à l'autre, comme les autres applications de
/// budget. La session est chiffrée avec la clé qui protège déjà la base locale ;
/// « Se déconnecter » l'efface, et le serveur la fait expirer après 30 jours.
library;

import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'crypto_service.dart';
import 'kalix_cloud_service.dart';

class CloudSessionStore {
  static const _key = 'kalix_cloud_session';

  static Future<void> save(CloudSession? session) async {
    final prefs = await SharedPreferences.getInstance();
    if (session == null) {
      await prefs.remove(_key);
      return;
    }
    final clear = jsonEncode({
      'email': session.email,
      'token': session.token,
      'sessionId': session.sessionId,
      'key': base64.encode(await session.dataKey.extractBytes()),
    });
    await prefs.setString(_key,
        base64.encode(await CryptoService.encryptBytes(utf8.encode(clear))));
  }

  static Future<void> restore(KalixCloudService cloud) async {
    if (cloud.session != null) return;
    try {
      final stored = (await SharedPreferences.getInstance()).getString(_key);
      if (stored == null) return;
      final j = jsonDecode(utf8.decode(
              await CryptoService.decryptBytes(base64.decode(stored))))
          as Map<String, dynamic>;
      cloud.session = CloudSession(
          j['email'] as String,
          j['token'] as String,
          j['sessionId'] as String,
          SecretKey(base64.decode(j['key'] as String)));
    } catch (_) {
      // Illisible (autre appareil, clé changée) : on se reconnecte.
    }
  }
}
