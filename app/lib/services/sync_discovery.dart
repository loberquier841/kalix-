/// Retrouve l'appareil principal quand son adresse a changé, par diffusion UDP
/// sur le réseau local. Seul un appareil qui connaît le code de liaison répond
/// et est cru : le code n'est jamais transmis.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'wifi_transfer_service.dart';

class SyncDiscovery {
  SyncDiscovery._();

  static const int port = 47654;
  static const _magic = 'KALIXD1';

  static String _mac(String code, String text) => Hmac(sha256, utf8.encode(code))
      .convert(utf8.encode('$_magic|$text'))
      .toString();

  /// Côté principal : répond aux questions valides avec le port de synchro.
  static Future<RawDatagramSocket> respond({
    required String code,
    required int syncPort,
    int listenPort = port,
  }) async {
    final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, listenPort);
    socket.listen((event) {
      if (event != RawSocketEvent.read) return;
      final datagram = socket.receive();
      if (datagram == null || !WifiTransfer.isPrivateAddress(datagram.address)) return;
      final parts = utf8.decode(datagram.data, allowMalformed: true).split('|');
      if (parts.length != 3 || parts[0] != _magic || parts[2] != _mac(code, 'q|${parts[1]}')) {
        return;
      }
      final answer = '$_magic|$syncPort|${_mac(code, 'r|${parts[1]}|$syncPort')}';
      socket.send(utf8.encode(answer), datagram.address, datagram.port);
    });
    return socket;
  }

  /// Côté lié : « adresse:port » du principal, ou null après [timeout].
  static Future<String?> find(
    String code, {
    InternetAddress? target,
    int targetPort = port,
    Duration timeout = const Duration(seconds: 3),
  }) async {
    RawDatagramSocket? socket;
    try {
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      socket.broadcastEnabled = true;
      final random = Random.secure();
      final nonce = base64UrlEncode(List.generate(16, (_) => random.nextInt(256)));
      final found = Completer<String?>();
      socket.listen((event) {
        if (event != RawSocketEvent.read) return;
        final datagram = socket!.receive();
        if (datagram == null || found.isCompleted) return;
        final parts = utf8.decode(datagram.data, allowMalformed: true).split('|');
        if (parts.length == 3 &&
            parts[0] == _magic &&
            parts[2] == _mac(code, 'r|$nonce|${parts[1]}') &&
            WifiTransfer.isPrivateAddress(datagram.address)) {
          found.complete('${datagram.address.address}:${parts[1]}');
        }
      });
      socket.send(utf8.encode('$_magic|$nonce|${_mac(code, 'q|$nonce')}'),
          target ?? InternetAddress('255.255.255.255'), targetPort);
      return await found.future.timeout(timeout, onTimeout: () => null);
    } on SocketException {
      return null;
    } finally {
      socket?.close();
    }
  }
}
