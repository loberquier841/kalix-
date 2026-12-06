import 'package:meta/meta.dart';

/// Information about a remote peer device involved in synchronization.
@immutable
class PeerInfo {
  final String peerId; // e.g. deviceId of the remote device
  final String publicKeyBase64; // Ed25519 public key in base64
  final DateTime addedAt;
  final bool revoked;

  const PeerInfo({
    required this.peerId,
    required this.publicKeyBase64,
    required this.addedAt,
    this.revoked = false,
  });

  Map<String, dynamic> toJson() => {
        'peerId': peerId,
        'publicKeyBase64': publicKeyBase64,
        'addedAt': addedAt.toIso8601String(),
        'revoked': revoked,
      };

  factory PeerInfo.fromJson(Map<String, dynamic> json) => PeerInfo(
        peerId: json['peerId'] as String,
        publicKeyBase64: json['publicKeyBase64'] as String,
        addedAt: DateTime.parse(json['addedAt'] as String),
        revoked: json['revoked'] as bool? ?? false,
      );
}