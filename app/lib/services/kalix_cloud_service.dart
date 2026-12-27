/// Compte KALIX (web) — chiffrement de bout en bout.
///
/// Le mot de passe ne quitte jamais l'appareil. On en dérive (PBKDF2-SHA256 puis HKDF) :
///  - `authKey`  : envoyée au serveur, qui la re-hache (il ne connaît pas le mot de passe) ;
///  - `encKey`   : chiffre la clé de données (AES-GCM), qui reste inconnue du serveur.
/// La clé de données chiffre la sauvegarde envoyée au compte. Une clé de secours (aléatoire, affichée
/// une seule fois) permet de retrouver la clé de données si le mot de passe est perdu.
/// Si le mot de passe ET la clé de secours sont perdus, les données du compte sont irrécupérables (assumé, DEC-031).
///
/// Session en mémoire uniquement : rien de secret n'est écrit sur le disque ; après un rechargement, on se reconnecte.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:http/http.dart' as http;

class CloudException implements Exception {
  final String code;
  final String message;
  const CloudException(this.code, this.message);
  @override
  String toString() => message;
}

/// Écriture refusée car une version plus récente existe sur le compte.
class CloudConflict implements Exception {
  final int serverVersion;
  const CloudConflict(this.serverVersion);
}

enum CloudStatus { ready, notInstalled, noDatabase, noTables, offline }

String cloudStatusHelp(CloudStatus s) => switch (s) {
      CloudStatus.ready => '',
      CloudStatus.notInstalled => 'Les comptes KALIX ne sont pas encore disponibles.',
      CloudStatus.noDatabase => 'Base des comptes non liée. Dans Cloudflare : Paramètres › Fonctions › Liaisons D1 › variable DB.',
      CloudStatus.noTables => 'Base vide. Dans Cloudflare › D1 › Console : colle SCHEMA_A_COLLER.sql.',
      CloudStatus.offline => 'Serveur injoignable. Vérifie la connexion.',
    };

class CloudSession {
  final String email;
  final String token;
  final String sessionId;
  final SecretKey dataKey;
  const CloudSession(this.email, this.token, this.sessionId, this.dataKey);
}

class CloudDevice {
  final String id;
  final String label;
  final DateTime lastSeen;
  final bool current;
  const CloudDevice(this.id, this.label, this.lastSeen, this.current);
}

class CloudProfile {
  final bool verified;
  final bool admin;
  final bool premium;

  /// Le serveur sait-il envoyer des e-mails ?
  final bool mail;
  /// Réinitialisation du mot de passe par e-mail : proposée et activée ?
  final bool escrowAvailable;
  final bool escrow;
  const CloudProfile(
      {this.escrowAvailable = false,
      this.escrow = false,
      this.verified = false,
      this.admin = false,
      this.premium = false,
      this.mail = false});
}

class CloudFeedback {
  final String tag;
  final String text;
  final int count;
  const CloudFeedback(this.tag, this.text, this.count);
}

class KalixCloudService {
  KalixCloudService({required this.baseUrl, http.Client? client, this.iterations = 600000})
      : _http = client ?? http.Client();

  final String baseUrl;
  final int iterations;
  final http.Client _http;
  CloudSession? _session;
  CloudSession? get session => _session;
  set session(CloudSession? value) {
    _session = value;
    onSession?.call(value);
  }

  /// Prévenu à chaque connexion et déconnexion.
  void Function(CloudSession?)? onSession;

  /// Le serveur propose-t-il l'oubli par e-mail ? Connu après [status].
  bool emailResetOffered = false;

  static final _aes = AesGcm.with256bits();
  static final _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
  static final _rng = Random.secure();

  // ───────── primitives de chiffrement (publiques pour les tests) ─────────
  static Uint8List randomBytes(int n) => Uint8List.fromList(List<int>.generate(n, (_) => _rng.nextInt(256)));

  /// Bornes acceptées pour le nombre d'itérations renvoyé par `/api/kdf`
  /// (mêmes valeurs que `deploy/web-worker/src/api.js`). Sans ce plancher, un
  /// serveur malveillant ou compromis pourrait renvoyer `iter: 1` et casser
  /// le chiffrement de bout en bout en rendant le mot de passe cassable hors
  /// ligne à grande vitesse (trouvé en revue de sécurité, 2026-12-12).
  static const int _minIterations = 200000;
  static const int _maxIterations = 5000000;

  /// Valide et borne le nombre d'itérations reçu du serveur avant toute
  /// dérivation de clé : ne jamais faire confiance au serveur pour ce paramètre.
  static int _safeIterations(Object? raw) {
    final value = raw is num ? raw.toInt() : -1;
    if (value < _minIterations || value > _maxIterations) {
      throw const CloudException(
        'UNSAFE_KDF',
        'Paramètres de chiffrement invalides reçus du serveur. Connexion refusée par sécurité.',
      );
    }
    return value;
  }

  static Future<SecretKey> _pbkdf2(String password, List<int> salt, int iter) =>
      Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: iter, bits: 256).deriveKeyFromPassword(password: password, nonce: salt);

  static Future<SecretKey> _sub(SecretKey master, String info) =>
      _hkdf.deriveKey(secretKey: master, nonce: const <int>[], info: utf8.encode(info));

  static Future<String> _b64Key(SecretKey k) async => base64.encode(await k.extractBytes());

  /// (authKey en base64, encKey) dérivés d'un mot de passe.
  static Future<(String, SecretKey)> deriveFromPassword(String password, List<int> salt, int iter) async {
    final master = await _pbkdf2(password, salt, iter);
    return (await _b64Key(await _sub(master, 'kalix-auth-v1')), await _sub(master, 'kalix-enc-v1'));
  }

  static Future<(String, SecretKey)> deriveFromRecovery(Uint8List recovery) async {
    final master = SecretKey(recovery);
    return (await _b64Key(await _sub(master, 'kalix-rec-auth-v1')), await _sub(master, 'kalix-rec-enc-v1'));
  }

  /// nonce(12) + chiffré + étiquette(16), en base64.
  static Future<String> seal(SecretKey key, List<int> clear) async {
    final box = await _aes.encrypt(clear, secretKey: key);
    return base64.encode(box.concatenation());
  }

  static Future<List<int>> open(SecretKey key, String b64) async {
    try {
      final box = SecretBox.fromConcatenation(base64.decode(b64), nonceLength: 12, macLength: 16);
      return await _aes.decrypt(box, secretKey: key);
    } catch (_) {
      throw const CloudException('DECRYPT_FAILED', 'Déchiffrement impossible : mot de passe ou clé de secours incorrect, ou données altérées.');
    }
  }

  // ───────── clé de secours lisible (base32, groupes de 4) ─────────
  static const _b32 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
  static String formatRecoveryKey(Uint8List bytes) {
    var bits = 0, val = 0;
    final out = StringBuffer();
    for (final b in bytes) {
      val = ((val << 8) | b) & 0xFFFFFF;
      bits += 8;
      while (bits >= 5) {
        out.write(_b32[(val >> (bits - 5)) & 31]);
        bits -= 5;
      }
    }
    if (bits > 0) out.write(_b32[(val << (5 - bits)) & 31]);
    final s = out.toString();
    return [for (var i = 0; i < s.length; i += 4) s.substring(i, min(i + 4, s.length))].join('-');
  }

  static Uint8List parseRecoveryKey(String text) {
    final s = text.toUpperCase().replaceAll(RegExp(r'[^A-Z2-7]'), '');
    var bits = 0, val = 0;
    final out = <int>[];
    for (final c in s.split('')) {
      val = ((val << 5) | _b32.indexOf(c)) & 0xFFFFFF;
      bits += 5;
      if (bits >= 8) {
        out.add((val >> (bits - 8)) & 255);
        bits -= 8;
      }
    }
    if (out.length != 32) throw const CloudException('RECOVERY_KEY_INVALID', 'Clé de secours invalide (52 caractères attendus).');
    return Uint8List.fromList(out);
  }

  // ───────── réseau ─────────
  Future<Map<String, dynamic>> _call(String method, String path, {Map<String, dynamic>? body, bool authed = false}) async {
    final req = http.Request(method, Uri.parse('$baseUrl$path'));
    req.headers['content-type'] = 'application/json';
    if (authed) {
      final s = session;
      if (s == null) throw const CloudException('NOT_LOGGED_IN', 'Non connecté.');
      req.headers['authorization'] = 'Bearer ${s.token}';
    }
    if (body != null) req.body = jsonEncode(body);
    final http.Response res;
    try {
      res = await http.Response.fromStream(await _http.send(req).timeout(const Duration(seconds: 30)));
    } catch (_) {
      throw const CloudException('NETWORK', 'Serveur injoignable. Tes données locales ne sont pas affectées.');
    }
    Map<String, dynamic> j;
    try {
      j = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      throw CloudException(res.statusCode == 404 ? 'NOT_INSTALLED' : 'BAD_RESPONSE',
          res.statusCode == 404 ? 'Les comptes KALIX ne sont pas encore disponibles.' : 'Réponse inattendue du serveur (${res.statusCode}).');
    }
    if (res.statusCode == 409 && j['error'] == 'conflit') throw CloudConflict((j['version'] as num?)?.toInt() ?? 0);
    if (res.statusCode == 404) throw const CloudException('NOT_INSTALLED', 'Les comptes KALIX ne sont pas encore disponibles.');
    if (res.statusCode >= 400) throw CloudException(j['error']?.toString() ?? 'ERROR', _explain(res.statusCode, j['error']?.toString()));
    return j;
  }

  static String _explain(int status, String? code) {
    switch (code) {
      case 'identifiants_invalides': return 'E-mail ou mot de passe (ou clé de secours) incorrect.';
      case 'trop_de_tentatives': return 'Trop de tentatives. Réessaie dans 15 minutes.';
      case 'age_requis': return 'Il faut avoir 16 ans ou plus.';
      case 'compte_existant': return 'Un compte existe déjà avec cet e-mail.';
      case 'compte_indisponible': return 'Le service de comptes n’est pas activé sur ce serveur.';
      case 'email_invalide': return 'Adresse e-mail invalide.';
      case 'trop_gros': return 'Données trop volumineuses (limite ≈ 1,5 Mo chiffrés).';
      case 'non_connecte': return 'Session expirée : reconnecte-toi.';
      case 'mail_indisponible': return 'L’envoi d’e-mails n’est pas activé sur ce serveur.';
      case 'mail_echec': return 'L’e-mail n’est pas parti. Réessaie plus tard.';
      case 'code_invalide': return 'Code incorrect.';
      case 'code_expire': return 'Code expiré : demande-en un nouveau.';
      case 'interdit': return 'Réservé au compte créateur.';
      case 'reinit_indisponible': return 'La réinitialisation par e-mail n’est pas activée sur ce serveur.';
      case 'adresse_non_verifiee': return 'Vérifie d’abord ton adresse e-mail.';
    }
    return 'Erreur du serveur ($status${code == null ? '' : ' : $code'}).';
  }

  String _label() => 'Navigateur web';

  /// Vérifie d'avance que le serveur sait gérer les comptes.
  Future<CloudStatus> status() async {
    try {
      final res = await _http.get(Uri.parse('$baseUrl/api/status')).timeout(const Duration(seconds: 15));
      final j = jsonDecode(res.body);
      if (res.statusCode != 200 || j is! Map || j['comptes'] != true) return CloudStatus.notInstalled;
      if (j['base'] != true) return CloudStatus.noDatabase;
      if (j['tables'] != true) return CloudStatus.noTables;
      emailResetOffered = j['reinit'] == true;
      return CloudStatus.ready;
    } on FormatException {
      return CloudStatus.notInstalled; // page HTML (404 d'un hébergement statique) : pas d'API
    } catch (_) {
      return CloudStatus.offline;
    }
  }

  // ───────── comptes ─────────
  /// Crée le compte et renvoie la clé de secours (à afficher une seule fois).
  /// Règle du mot de passe d'un compte : 10 caractères, une majuscule, une
  /// minuscule et un chiffre. La connexion ne la revérifie pas.
  static void checkPassword(String p) {
    if (p.length < 10 ||
        !p.contains(RegExp(r'\p{Lu}', unicode: true)) ||
        !p.contains(RegExp(r'\p{Ll}', unicode: true)) ||
        !p.contains(RegExp(r'[0-9]'))) {
      throw const CloudException('WEAK',
          'Mot de passe : 10 caractères minimum, avec une majuscule, une minuscule et un chiffre.');
    }
  }

  Future<String> register(String email, String password) async {
    checkPassword(password);
    final salt = randomBytes(16);
    final (authKey, encKey) = await deriveFromPassword(password, salt, iterations);
    final dataKey = SecretKey(randomBytes(32));
    final dataBytes = await dataKey.extractBytes();
    final recovery = randomBytes(32);
    final (recAuth, recEnc) = await deriveFromRecovery(recovery);
    final r = await _call('POST', '/api/register', body: {
      'email': email.trim(), 'salt': base64.encode(salt), 'iter': iterations, 'authKey': authKey,
      'wrappedKey': await seal(encKey, dataBytes), 'recoveryAuth': recAuth,
      'wrappedKeyRecovery': await seal(recEnc, dataBytes), 'label': _label(),
      // L'écran de création exige la case « 16 ans ou plus ».
      'age16': true,
    });
    session = CloudSession(email.trim().toLowerCase(), r['token'] as String, r['sessionId'] as String, dataKey);
    return formatRecoveryKey(recovery);
  }

  Future<void> login(String email, String password) async {
    final e = email.trim().toLowerCase();
    final kdf = await _call('POST', '/api/kdf', body: {'email': e});
    final (authKey, encKey) = await deriveFromPassword(password, base64.decode(base64.normalize(kdf['salt'] as String)), _safeIterations(kdf['iter']));
    final r = await _call('POST', '/api/login', body: {'email': e, 'authKey': authKey, 'label': _label()});
    final dataKey = SecretKey(await open(encKey, r['wrappedKey'] as String));
    session = CloudSession(e, r['token'] as String, r['sessionId'] as String, dataKey);
  }

  Future<void> logout() async {
    try {
      await _call('POST', '/api/logout', body: {}, authed: true);
    } catch (_) {/* la session locale est supprimée dans tous les cas */}
    session = null;
  }

  /// Mot de passe perdu : nouveau mot de passe via la clé de secours. Les autres appareils sont déconnectés.
  Future<void> recover(String email, String recoveryKeyText, String newPassword) async {
    checkPassword(newPassword);
    final e = email.trim().toLowerCase();
    final recovery = parseRecoveryKey(recoveryKeyText);
    final (recAuth, recEnc) = await deriveFromRecovery(recovery);
    final start = await _call('POST', '/api/recover/start', body: {'email': e, 'recoveryAuth': recAuth});
    final dataBytes = await open(recEnc, start['wrappedKeyRecovery'] as String);
    final salt = randomBytes(16);
    final (newAuth, newEnc) = await deriveFromPassword(newPassword, salt, iterations);
    await _call('POST', '/api/recover/finish', body: {
      'email': e, 'recoveryAuth': recAuth, 'newAuthKey': newAuth, 'newWrappedKey': await seal(newEnc, dataBytes),
      'newSalt': base64.encode(salt), 'newIter': iterations,
    });
  }

  Future<void> deleteAccount(String password) async {
    final s = session;
    if (s == null) throw const CloudException('NOT_LOGGED_IN', 'Non connecté.');
    final kdf = await _call('POST', '/api/kdf', body: {'email': s.email});
    final (authKey, _) = await deriveFromPassword(password, base64.decode(base64.normalize(kdf['salt'] as String)), _safeIterations(kdf['iter']));
    await _call('DELETE', '/api/account', body: {'authKey': authKey}, authed: true);
    session = null;
  }

  Future<CloudProfile> me() async {
    final j = await _call('GET', '/api/me', authed: true);
    return CloudProfile(
      verified: j['verified'] == 1,
      admin: j['role'] == 'admin',
      premium: j['premium'] == 1,
      mail: j['mail'] == true,
      escrowAvailable: j['escrowAvailable'] == true,
      escrow: j['escrow'] == true,
    );
  }

  /// Confie au serveur une copie protégée de la clé de données. C'est un
  /// affaiblissement choisi : qui contrôle la boîte mail peut alors entrer.
  Future<void> setEmailReset(bool enabled) async {
    final s = session;
    if (s == null) throw const CloudException('NOT_LOGGED_IN', 'Non connecté.');
    if (!enabled) {
      await _call('DELETE', '/api/escrow', body: {}, authed: true);
      return;
    }
    await _call('PUT', '/api/escrow',
        body: {'dataKey': base64.encode(await s.dataKey.extractBytes())},
        authed: true);
  }

  Future<void> requestEmailReset(String email) => _call(
      'POST', '/api/reset/start',
      body: {'email': email.trim().toLowerCase()});

  Future<void> finishEmailReset(
      String email, String code, String newPassword) async {
    checkPassword(newPassword);
    final e = email.trim().toLowerCase();
    final opened = await _call('POST', '/api/reset/open',
        body: {'email': e, 'code': code.trim()});
    final dataBytes = base64.decode(opened['dataKey'] as String);
    final salt = randomBytes(16);
    final (newAuth, newEnc) =
        await deriveFromPassword(newPassword, salt, iterations);
    await _call('POST', '/api/reset/finish', body: {
      'email': e,
      'code': code.trim(),
      'newAuthKey': newAuth,
      'newWrappedKey': await seal(newEnc, dataBytes),
      'newSalt': base64.encode(salt),
      'newIter': iterations,
    });
  }

  Future<void> sendVerificationCode() =>
      _call('POST', '/api/email/send-code', body: {}, authed: true);

  Future<void> verifyEmail(String code) =>
      _call('POST', '/api/email/verify', body: {'code': code.trim()}, authed: true);

  /// Avis anonyme : ni session ni adresse, seulement l'étiquette et le texte.
  Future<void> sendFeedback(String tag, String text) =>
      _call('POST', '/api/feedback', body: {'tag': tag, 'text': text.trim()});

  Future<Map<String, int>> adminStats() async {
    final j = await _call('GET', '/api/admin/stats', authed: true);
    return {for (final e in j.entries) e.key: (e.value as num).toInt()};
  }

  Future<List<CloudFeedback>> adminFeedback() async {
    final j = await _call('GET', '/api/admin/feedback', authed: true);
    return [
      for (final x in (j['items'] as List).cast<Map<String, dynamic>>())
        CloudFeedback(x['tag'] as String, x['text'] as String, (x['count'] as num).toInt())
    ];
  }

  Future<void> setPremium(String email, bool premium) => _call(
      'PUT', '/api/admin/premium',
      body: {'email': email.trim(), 'premium': premium}, authed: true);

  Future<List<CloudDevice>> devices() async {
    final j = await _call('GET', '/api/sessions', authed: true);
    return [
      for (final x in (j['sessions'] as List).cast<Map<String, dynamic>>())
        CloudDevice(x['id'] as String, (x['label'] as String?)?.isNotEmpty == true ? x['label'] as String : 'Appareil',
            DateTime.fromMillisecondsSinceEpoch((x['last_seen'] as num).toInt()), x['id'] == j['current'])
    ];
  }

  Future<void> revokeDevice(String id) => _call('DELETE', '/api/sessions/${Uri.encodeComponent(id)}', body: {}, authed: true);

  // ───────── sauvegarde synchronisée (blob chiffré, versionné) ─────────
  /// Version distante + texte clair (null si le compte n'a encore rien).
  Future<(int, String?)> pull() async {
    final s = session!;
    final j = await _call('GET', '/api/sync', authed: true);
    final blob = j['blob'] as String?;
    return ((j['version'] as num).toInt(), blob == null ? null : utf8.decode(await open(s.dataKey, blob)));
  }

  /// Envoie [clearJson] chiffré. Lève [CloudConflict] si [baseVersion] n'est plus la version du serveur.
  Future<int> push(String clearJson, int baseVersion) async {
    final s = session!;
    final j = await _call('PUT', '/api/sync', body: {'baseVersion': baseVersion, 'blob': await seal(s.dataKey, utf8.encode(clearJson))}, authed: true);
    return (j['version'] as num).toInt();
  }

  Future<int> remoteVersion() async => ((await _call('GET', '/api/sync', authed: true))['version'] as num).toInt();
}
