import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/platform_info.dart';
import 'app_scope.dart';
import 'database_service.dart';
import 'device_identity.dart';
import 'local_sync_service.dart';
import 'sync_delta.dart';
import 'sync_discovery.dart';
import 'sync_journal.dart';
import 'wifi_transfer_service.dart';

/// Échange chiffré entre deux appareils liés par un code secret.
///
/// Un aller-retour : le client envoie ses données, l'hôte les fusionne et
/// répond avec les siennes. Requête et réponse sont chiffrées en AES-256-GCM
/// avec une clé dérivée du code (80 bits aléatoires, jamais transmis) ; une
/// requête n'est acceptée qu'une fois et dans une fenêtre de 5 minutes.
class SyncChannel {
  static const path = '/kalix-sync';
  static const int maxBytes = 50 * 1024 * 1024;
  static const Duration clockWindow = Duration(minutes: 5);
  static final _aes = AesGcm.with256bits();

  static Future<SecretKey> _key(String code) async {
    final mac = await Hmac.sha256().calculateMac(
      utf8.encode('kalix-linked-sync-v1'),
      secretKey: SecretKey(utf8.encode(code)),
    );
    return SecretKey(mac.bytes);
  }

  static Future<List<int>> seal(String code, Object? message, String aad) async {
    final box = await _aes.encrypt(
      utf8.encode(jsonEncode(message)),
      secretKey: await _key(code),
      aad: utf8.encode(aad),
    );
    return box.concatenation();
  }

  /// Lève une exception si le code est faux ou le message altéré.
  static Future<Object?> open(String code, List<int> bytes, String aad) async {
    final clear = await _aes.decrypt(
      SecretBox.fromConcatenation(bytes,
          nonceLength: _aes.nonceLength, macLength: _aes.macAlgorithm.macLength),
      secretKey: await _key(code),
      aad: utf8.encode(aad),
    );
    return jsonDecode(utf8.decode(clear));
  }

  static Future<List<int>> readCapped(Stream<List<int>> stream) async {
    final bytes = <int>[];
    await for (final chunk in stream.timeout(const Duration(seconds: 30))) {
      bytes.addAll(chunk);
      if (bytes.length > maxBytes) {
        throw const WifiTransferException('Données reçues trop volumineuses.');
      }
    }
    return bytes;
  }
}

typedef SyncSnapshot = Future<Map<String, dynamic>> Function();
typedef SyncApply = Future<int> Function(Map<String, dynamic> data);

/// Bilan d'un aller-retour, pour le journal.
class SyncExchange {
  const SyncExchange({
    required this.peer,
    required this.sent,
    required this.received,
    required this.changed,
    this.conflicts = 0,
    this.peerManifest = const {},
  });

  final DeviceIdentity? peer;
  final Map<String, int> sent;
  final Map<String, int> received;
  final int changed;
  final int conflicts;
  final Map<String, String> peerManifest;
}

Map<String, String>? _manifestOf(Object? raw) =>
    raw is Map ? {for (final e in raw.entries) '${e.key}': '${e.value}'} : null;

class SyncHost {
  final HttpServer _server;
  final String code;
  final SyncSnapshot snapshot;
  final SyncApply apply;
  final void Function(int changed)? onSynced;
  final DeviceIdentity? identity;
  final void Function(SyncExchange exchange)? onExchange;
  final _seen = <String, DateTime>{};

  SyncHost._(this._server, this.code, this.snapshot, this.apply, this.onSynced,
      this.identity, this.onExchange);

  int get port => _server.port;

  static Future<SyncHost> start({
    required String code,
    required SyncSnapshot snapshot,
    required SyncApply apply,
    void Function(int changed)? onSynced,
    DeviceIdentity? identity,
    void Function(SyncExchange exchange)? onExchange,
    int port = LinkedSync.defaultPort,
  }) async {
    final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
    final host = SyncHost._(
        server, code, snapshot, apply, onSynced, identity, onExchange);
    server.listen(host._handle);
    return host;
  }

  Future<void> stop() => _server.close(force: true);

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    try {
      final remote = request.connectionInfo?.remoteAddress;
      if (remote == null ||
          !WifiTransfer.isPrivateAddress(remote) ||
          request.method != 'POST' ||
          request.uri.path != SyncChannel.path) {
        response.statusCode = HttpStatus.forbidden;
        return;
      }
      final Object? message;
      try {
        message = await SyncChannel.open(
            code, await SyncChannel.readCapped(request), 'request');
      } catch (_) {
        response.statusCode = HttpStatus.forbidden;
        return;
      }
      if (message is! Map<String, dynamic>) {
        response.statusCode = HttpStatus.badRequest;
        return;
      }
      final nonce = '${message['nonce']}';
      final sentAt = DateTime.tryParse('${message['sentAt']}');
      final now = DateTime.now().toUtc();
      _seen.removeWhere(
          (_, at) => now.difference(at) > SyncChannel.clockWindow * 2);
      if (sentAt == null ||
          now.difference(sentAt).abs() > SyncChannel.clockWindow ||
          _seen.containsKey(nonce)) {
        response.statusCode = HttpStatus.conflict;
        return;
      }
      _seen[nonce] = now;
      final received = message['data'] as Map<String, dynamic>;
      final changed = await apply(received);
      final full = await snapshot();
      final reply = SyncDelta.filter(full, _manifestOf(message['have']));
      response.add(await SyncChannel.seal(
          code,
          {
            'data': reply,
            'manifest': SyncDelta.manifest(full),
            'device': identity?.toJson(),
          },
          'response:$nonce'));
      onSynced?.call(changed);
      onExchange?.call(SyncExchange(
        peer: DeviceIdentity.fromJson(message['device']),
        sent: SyncDelta.counts(reply),
        received: SyncDelta.counts(received),
        changed: changed,
      ));
    } catch (_) {
      response.statusCode = HttpStatus.internalServerError;
    } finally {
      await response.close();
    }
  }
}

class SyncClient {
  /// Envoie les données locales à l'hôte, fusionne sa réponse et renvoie le
  /// nombre d'éléments modifiés localement.
  static Future<int> syncOnce({
    required String address,
    required String code,
    required SyncSnapshot snapshot,
    required SyncApply apply,
    Map<String, String>? known,
    DeviceIdentity? identity,
    void Function(SyncExchange exchange)? onExchange,
  }) async {
    final uri = Uri.tryParse('http://${address.trim()}${SyncChannel.path}');
    final host = uri == null ? null : InternetAddress.tryParse(uri.host);
    if (uri == null ||
        host == null ||
        !uri.hasPort ||
        !WifiTransfer.isPrivateAddress(host)) {
      throw const WifiTransferException(
          'Adresse invalide. Recopie celle affichée sur l’autre appareil.');
    }
    final random = Random.secure();
    final nonce = base64UrlEncode(List.generate(16, (_) => random.nextInt(256)));
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8)
      ..findProxy = (_) => 'DIRECT';
    try {
      final full = await snapshot();
      final outgoing = SyncDelta.filter(full, known);
      final request = await client.postUrl(uri);
      request.followRedirects = false;
      request.add(await SyncChannel.seal(
        code,
        {
          'nonce': nonce,
          'sentAt': DateTime.now().toUtc().toIso8601String(),
          'data': outgoing,
          'have': SyncDelta.manifest(full),
          'device': identity?.toJson(),
        },
        'request',
      ));
      final response =
          await request.close().timeout(const Duration(seconds: 60));
      switch (response.statusCode) {
        case HttpStatus.ok:
          break;
        case HttpStatus.forbidden:
          throw const WifiTransferException('Code refusé par l’autre appareil.');
        case HttpStatus.conflict:
          throw const WifiTransferException(
              'Les horloges des deux appareils ne sont pas à la même heure.');
        default:
          throw const WifiTransferException(
              'L’autre appareil n’a pas pu synchroniser.');
      }
      final Object? message;
      try {
        message = await SyncChannel.open(
            code, await SyncChannel.readCapped(response), 'response:$nonce');
      } on WifiTransferException {
        rethrow;
      } catch (_) {
        throw const WifiTransferException('Réponse illisible, rien n’a été modifié.');
      }
      final reply = message as Map<String, dynamic>;
      final received = reply['data'] as Map<String, dynamic>;
      final conflicts = SyncDelta.conflicts(
        local: SyncDelta.manifest(full),
        incoming: SyncDelta.manifest(received),
        agreed: known,
      );
      final changed = await apply(received);
      onExchange?.call(SyncExchange(
        peer: DeviceIdentity.fromJson(reply['device']),
        sent: SyncDelta.counts(outgoing),
        received: SyncDelta.counts(received),
        changed: changed,
        conflicts: conflicts,
        peerManifest: _manifestOf(reply['manifest']) ?? const {},
      ));
      return changed;
    } on SocketException {
      throw const WifiTransferException(
          'Autre appareil introuvable. Il doit être sur le même Wi-Fi, avec KALIX ouvert.');
    } on TimeoutException {
      throw const WifiTransferException('L’autre appareil ne répond pas.');
    } on HttpException {
      throw const WifiTransferException('La connexion a été coupée.');
    } finally {
      client.close(force: true);
    }
  }
}

/// Réglages de la liaison, conservés dans le trousseau du système.
abstract class SyncSettingsStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> delete();
}

class SecureSyncSettingsStore implements SyncSettingsStore {
  static const _entry = 'kalix_linked_sync';
  static const _storage = FlutterSecureStorage(
    // Trousseau de session macOS : le trousseau « data protection » (défaut)
    // exige une app signée avec une équipe Apple et échoue sinon (-34018).
    mOptions: MacOsOptions(
      usesDataProtectionKeychain: false,
      accessibility: KeychainAccessibility.first_unlock_this_device,
      synchronizable: false,
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
      synchronizable: false,
    ),
  );

  @override
  Future<String?> read() => _storage.read(key: _entry);

  @override
  Future<void> write(String value) => _storage.write(key: _entry, value: value);

  @override
  Future<void> delete() => _storage.delete(key: _entry);
}

/// Synchronisation automatique, active seulement quand KALIX est ouvert et
/// déverrouillé. L'appareil « hôte » écoute ; l'appareil « lié » le contacte à
/// l'ouverture puis toutes les deux minutes.
class LinkedSync {
  LinkedSync._();

  static final LinkedSync instance = LinkedSync._();

  static const int defaultPort = 47653;
  static const Duration interval = Duration(minutes: 2);

  SyncSettingsStore store = SecureSyncSettingsStore();

  /// Incrémenté quand des données reçues ont modifié la base locale.
  final ValueNotifier<int> revision = ValueNotifier(0);

  /// Dernier état lisible par la personne.
  final ValueNotifier<String?> status = ValueNotifier(null);

  SyncHost? _host;
  RawDatagramSocket? _responder;
  Timer? _timer;
  bool _active = false;
  bool _running = false;
  Future<void> _queue = Future.value();

  Future<Map<String, String>?> config() async {
    try {
      final raw = await store.read();
      if (raw == null) return null;
      return Map<String, String>.from(jsonDecode(raw) as Map);
    } catch (_) {
      // Trousseau illisible : aucune synchronisation plutôt qu'un repli.
      return null;
    }
  }

  Future<void> enableHost() async {
    await store.write(jsonEncode({
      'role': 'host',
      'code': WifiTransfer.generateCode(),
      'userId': AppScope.activeUserId,
    }));
    await _restart();
  }

  Future<void> link({required String address, required String code}) async {
    final clean = WifiTransfer.normalizeCode(code);
    final userId = AppScope.activeUserId;
    // Rien n'est enregistré tant qu'une première synchronisation n'a pas réussi.
    await _forgetPeer(userId);
    final changed = await _syncClient(address.trim(), clean, userId);
    await store.write(jsonEncode({
      'role': 'client',
      'code': clean,
      'address': address.trim(),
      'userId': userId,
    }));
    _report(changed);
    await _restart();
  }

  Future<void> unlink() async {
    await _forgetPeer(AppScope.activeUserId);
    await store.delete();
    status.value = null;
    await _restart();
  }

  /// À appeler quand l'application devient utilisable ou cesse de l'être
  /// (verrouillage, arrière-plan).
  void setActive(bool active) {
    if (PlatformInfo.isWeb || active == _active) return;
    _active = active;
    _restart();
  }

  Future<void> _restart() {
    return _queue = _queue.then((_) async {
      _timer?.cancel();
      _timer = null;
      await _host?.stop();
      _host = null;
      _responder?.close();
      _responder = null;
      if (!_active) return;
      final cfg = await config();
      if (cfg == null || cfg['userId'] != AppScope.activeUserId) return;
      final userId = cfg['userId']!;
      if (cfg['role'] == 'host') {
        try {
          _host = await SyncHost.start(
            code: cfg['code']!,
            snapshot: () => DatabaseService.instance.syncSnapshot(userId: userId),
            apply: (data) =>
                DatabaseService.instance.applySyncSnapshot(data, userId: userId),
            onSynced: _report,
            identity: await DeviceIdentity.current(),
            onExchange: (exchange) => unawaited(_record(exchange, userId)),
          );
          status.value = 'En attente de l’autre appareil.';
          try {
            _responder = await SyncDiscovery.respond(
                code: cfg['code']!, syncPort: _host!.port);
          } on SocketException {
            // La découverte est un confort : la synchro marche sans elle.
          }
        } on SocketException {
          status.value = 'Impossible d’écouter sur le réseau (port occupé).';
        }
      } else if (cfg['role'] == 'client') {
        unawaited(syncNow());
        _timer = Timer.periodic(interval, (_) => syncNow());
      }
    }).catchError((Object _) {
      status.value = 'La synchronisation n’a pas pu démarrer.';
    });
  }

  Future<void> syncNow() async {
    if (_running) return;
    final cfg = await config();
    if (cfg == null || cfg['role'] != 'client') return;
    _running = true;
    try {
      _report(await _syncClient(cfg['address']!, cfg['code']!, cfg['userId']!));
    } on WifiTransferException catch (e) {
      status.value = e.message;
      await _followHost(cfg);
    } catch (_) {
      status.value = 'La synchronisation a échoué.';
    } finally {
      _running = false;
    }
  }

  /// Le principal a peut-être changé d'adresse : on le cherche, et la nouvelle
  /// adresse n'est gardée que si une synchro y réussit.
  Future<void> _followHost(Map<String, String> cfg) async {
    final found = await SyncDiscovery.find(cfg['code']!);
    if (found == null || found == cfg['address']) return;
    try {
      _report(await _syncClient(found, cfg['code']!, cfg['userId']!));
      await store.write(jsonEncode({...cfg, 'address': found}));
    } catch (_) {
      // L'erreur d'origine reste affichée.
    }
  }

  static String _manifestKey(String userId) => 'kalix_sync_manifest_$userId';

  Future<void> _forgetPeer(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_manifestKey(userId));
  }

  Future<void> _record(SyncExchange exchange, String userId) async {
    final peer = exchange.peer;
    await SyncJournal.add(
      SyncJournalEntry(
        at: DateTime.now(),
        deviceName: peer?.name ?? 'Appareil inconnu',
        platform: peer?.platform ?? 'inconnue',
        sent: exchange.sent,
        received: exchange.received,
        changed: exchange.changed,
        conflicts: exchange.conflicts,
      ),
      userId: userId,
    );
    if (peer == null) return;
    final paired = await LocalSyncService.instance.getPairedDevices(userId: userId);
    if (paired.any((d) => d.deviceId.value == peer.id)) {
      await LocalSyncService.instance.updateLastSync(deviceId: peer.id, userId: userId);
      return;
    }
    await LocalSyncService.instance.pairDevice(
      deviceId: peer.id,
      deviceName: peer.name,
      platform: peer.platform,
      userId: userId,
    );
  }

  Future<int> _syncClient(String address, String code, String userId) async {
    final prefs = await SharedPreferences.getInstance();
    Map<String, String>? known;
    try {
      final raw = prefs.getString(_manifestKey(userId));
      if (raw != null) known = _manifestOf(jsonDecode(raw));
    } catch (_) {
      known = null; // cache illisible : envoi complet
    }
    SyncExchange? done;
    final changed = await SyncClient.syncOnce(
      address: address,
      code: code,
      known: known,
      identity: await DeviceIdentity.current(),
      onExchange: (exchange) => done = exchange,
      snapshot: () => DatabaseService.instance.syncSnapshot(userId: userId),
      apply: (data) =>
          DatabaseService.instance.applySyncSnapshot(data, userId: userId),
    );
    final exchange = done;
    if (exchange != null) {
      await prefs.setString(_manifestKey(userId), jsonEncode(exchange.peerManifest));
      await _record(exchange, userId);
      _conflicts = exchange.conflicts;
    }
    return changed;
  }

  int _conflicts = 0;

  void _report(int changed) {
    final now = DateTime.now();
    status.value = 'Synchronisé à ${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}.';
    if (_conflicts > 0) {
      status.value = '${status.value} Modifié des deux côtés : $_conflicts. '
          'La version la plus récente a été gardée.';
      _conflicts = 0;
    }
    if (changed > 0) revision.value++;
  }
}
