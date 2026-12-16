import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../models/backup_models.dart';
import 'app_scope.dart';
import 'backup_service.dart';

class WifiTransferException implements Exception {
  final String message;

  const WifiTransferException(this.message);

  @override
  String toString() => message;
}

/// Transfert ponctuel des données d'un appareil à l'autre sur le réseau local.
///
/// Ce qui circule est une sauvegarde portable, chiffrée avec un code aléatoire
/// de 80 bits affiché par l'émetteur et saisi sur le récepteur : le code ne
/// passe jamais sur le réseau. L'envoi s'arrête après un seul téléchargement,
/// après [maxFailures] requêtes refusées, ou à expiration.
class WifiTransferSender {
  static const int maxFailures = 5;

  final HttpServer _server;
  final String code;
  final _done = Completer<bool>();
  Timer? _timer;
  int _failures = 0;
  bool _served = false;

  WifiTransferSender._(this._server, this.code);

  int get port => _server.port;

  /// `true` si les données ont été téléchargées, `false` sinon.
  Future<bool> get done => _done.future;

  static Future<WifiTransferSender> start({
    String? userId,
    Duration timeout = const Duration(minutes: 5),
  }) async {
    final code = WifiTransfer.generateCode();
    final payload = await BackupService.createBackupJson(
      encrypt: true,
      encryptionMode: BackupEncryptionMode.portablePassphrase,
      passphrase: code,
      userId: userId ?? AppScope.activeUserId,
    );
    final server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    final sender = WifiTransferSender._(server, code);
    sender._timer = Timer(timeout, () => sender.stop());
    server.listen((request) => sender._handle(request, payload));
    return sender;
  }

  Future<void> _handle(HttpRequest request, String payload) async {
    final remote = request.connectionInfo?.remoteAddress;
    if (remote == null || !WifiTransfer.isPrivateAddress(remote)) {
      request.response.statusCode = HttpStatus.forbidden;
      await request.response.close();
      return;
    }
    final authorized = !_served &&
        request.method == 'GET' &&
        request.uri.path == WifiTransfer.path &&
        request.headers.value(WifiTransfer.authHeader) ==
            WifiTransfer.authToken(code);
    if (!authorized) {
      request.response.statusCode = HttpStatus.forbidden;
      await request.response.close();
      if (++_failures >= maxFailures) await stop();
      return;
    }
    _served = true;
    request.response.headers.contentType = ContentType.json;
    request.response.write(payload);
    await request.response.close();
    if (!_done.isCompleted) _done.complete(true);
    _timer?.cancel();
    await _server.close();
  }

  Future<void> stop() async {
    _timer?.cancel();
    if (!_done.isCompleted) _done.complete(false);
    await _server.close(force: true);
  }
}

class WifiTransfer {
  static const path = '/kalix-transfer';
  static const authHeader = 'x-kalix-auth';
  static const int _maxBytes = 100 * 1024 * 1024;
  static const _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

  static String generateCode() {
    final random = Random.secure();
    return List.generate(16, (_) => _alphabet[random.nextInt(32)]).join();
  }

  /// Tolère espaces, tirets, minuscules et les confusions O/0, I/L/1.
  static String normalizeCode(String input) => input
      .toUpperCase()
      .replaceAll(RegExp(r'[\s-]'), '')
      .replaceAll('O', '0')
      .replaceAll(RegExp('[IL]'), '1');

  static String displayCode(String code) => [
        for (var i = 0; i < code.length; i += 4)
          code.substring(i, min(i + 4, code.length)),
      ].join('-');

  static String authToken(String code) => Hmac(sha256, utf8.encode(code))
      .convert(utf8.encode('kalix-transfer-auth-v1'))
      .toString();

  static bool isPrivateAddress(InternetAddress address) {
    if (address.isLoopback) return true;
    final b = address.rawAddress;
    if (b.length != 4) return false;
    return b[0] == 10 ||
        (b[0] == 172 && b[1] >= 16 && b[1] <= 31) ||
        (b[0] == 192 && b[1] == 168) ||
        (b[0] == 169 && b[1] == 254);
  }

  static Future<List<String>> localAddresses() async {
    final interfaces =
        await NetworkInterface.list(type: InternetAddressType.IPv4);
    return [
      for (final interface in interfaces)
        for (final address in interface.addresses)
          if (isPrivateAddress(address)) address.address,
    ];
  }

  /// Télécharge puis restaure les données de l'émetteur dans le profil actif.
  /// Les éléments déjà présents sur cet appareil ne sont pas écrasés.
  static Future<BackupRestoreResult> receive({
    required String address,
    required String code,
    String? userId,
  }) async {
    final uri = Uri.tryParse('http://${address.trim()}$path');
    final host = uri == null ? null : InternetAddress.tryParse(uri.host);
    if (uri == null || host == null || !uri.hasPort || !isPrivateAddress(host)) {
      throw const WifiTransferException(
          'Adresse invalide. Recopie celle affichée sur l’autre appareil, par exemple 192.168.1.20:51234.');
    }
    final cleanCode = normalizeCode(code);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10)
      ..findProxy = (_) => 'DIRECT';
    final String json;
    try {
      final request = await client.getUrl(uri);
      request.followRedirects = false;
      request.headers.set(authHeader, authToken(cleanCode));
      final response =
          await request.close().timeout(const Duration(seconds: 30));
      if (response.statusCode != HttpStatus.ok) {
        throw const WifiTransferException(
            'Code refusé, ou envoi déjà terminé sur l’autre appareil.');
      }
      final bytes = <int>[];
      await for (final chunk
          in response.timeout(const Duration(seconds: 30))) {
        bytes.addAll(chunk);
        if (bytes.length > _maxBytes) {
          throw const WifiTransferException('Données reçues trop volumineuses.');
        }
      }
      json = utf8.decode(bytes);
    } on SocketException {
      throw const WifiTransferException(
          'Autre appareil introuvable. Vérifie que les deux sont sur le même Wi-Fi.');
    } on TimeoutException {
      throw const WifiTransferException('L’autre appareil ne répond pas.');
    } on HttpException {
      throw const WifiTransferException('La connexion a été coupée.');
    } finally {
      client.close(force: true);
    }
    return BackupService.restoreFromJsonDetailed(
      json,
      passphrase: cleanCode,
      userId: userId ?? AppScope.activeUserId,
    );
  }
}
