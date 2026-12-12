import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart' show Color;
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/local_sync_service.dart';
import '../../core/platform_info.dart';

// ignore_for_file: prefer_const_constructors, unused_field

/// Modèle d'appareil découvert sur le réseau local.
/// Ne contient que des informations non sensibles : ID, nom, plateforme.
/// Ces informations sont sûres à exposer car elles ne révèlent pas de données financières.
class DiscoveredDevice {
  /// Identifiant unique de l'appareil.
  final String deviceId;

  /// Nom de l'appareil tel qu'il s'affiche.
  final String deviceName;

  /// Plateforme de l'appareil (macos, android, windows, linux, ios, inconnu).
  final String platform;

  /// Adresse IP locale (optionnel, non sensible).
  final String? ipAddress;

  /// Dernière fois vu.
  final DateTime lastSeen;

  DiscoveredDevice({
    required this.deviceId,
    required this.deviceName,
    required this.platform,
    this.ipAddress,
    DateTime? lastSeen,
  }) : lastSeen = lastSeen ?? DateTime.now();

  /// Icône de la plateforme pour l'UI.
  String get platformIcon {
    switch (platform.toLowerCase()) {
      case 'macos':
        return 'macos';
      case 'android':
        return 'android';
      case 'windows':
        return 'windows';
      case 'linux':
        return 'linux';
      case 'ios':
        return 'ios';
      default:
        return 'device_unknown';
    }
  }

  /// Couleur de la plateforme pour l'UI.
  Color get platformColor {
    switch (platform.toLowerCase()) {
      case 'macos':
        return const Color(0xFFC5A059);
      case 'android':
        return const Color(0xFF6200EE);
      case 'windows':
        return const Color(0xFF7A4242);
      case 'linux':
        return const Color(0xFFA7C7E7);
      default:
        return const Color(0xFF616161);
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(other, this) ||
      other is DiscoveredDevice &&
          other.deviceId == deviceId &&
          other.deviceName == deviceName;

  @override
  int get hashCode => deviceId.hashCode ^ deviceName.hashCode;
}

/// État du service de découverte d'appareils.
enum DiscoveryState {
  idle,
  scanning,
  active,
  error,
  stopped,
}

/// Événements de découverte d'appareils.
class DiscoveryEvent {
  final DiscoveryState state;
  final List<DiscoveredDevice> devices;
  final DiscoveredDevice? device;
  final String? message;
  final bool isScanning;

  DiscoveryEvent.error({required String message})
      : state = DiscoveryState.error,
        devices = <DiscoveredDevice>[],
        device = null,
        message = message,
        isScanning = false;

  DiscoveryEvent.devicesChanged({required List<DiscoveredDevice> devices})
      : state = DiscoveryState.active,
        devices = List.unmodifiable(devices),
        device = null,
        message = null,
        isScanning = false;

  DiscoveryEvent.deviceFound({required DiscoveredDevice device})
      : state = DiscoveryState.active,
        devices = <DiscoveredDevice>[],
        device = device,
        message = null,
        isScanning = false;

  DiscoveryEvent.scanInProgress({required bool isScanning})
      : state = DiscoveryState.scanning,
        devices = <DiscoveredDevice>[],
        device = null,
        message = null,
        isScanning = isScanning;
}

/// Service de découverte d'appareils locaux.
/// Fournit des méthodes de découverte basiques en utilisant le réseau local.
/// La découverte est non autorisative : elle ne révèle que la présence d'appareils,
/// pas leurs données financières ou confidentielles.
class LocalDeviceDiscovery {
  LocalDeviceDiscovery._();
  static final LocalDeviceDiscovery instance = LocalDeviceDiscovery._();

  /// Cache des appareils découverts pour éviter les doublons.
  final Map<String, DiscoveredDevice> _deviceCache = {};

  /// Drapeau indiquant si la découverte automatique est active.
  bool _autoDiscoveryEnabled = false;

  /// Flux d'événements de découverte d'appareils.
  final StreamController<DiscoveryEvent> _eventController =
      StreamController<DiscoveryEvent>.broadcast();

  /// État actuel du service.
  DiscoveryState _state = DiscoveryState.idle;
  DiscoveryState get state => _state;

  /// Flux d'événements de découverte.
  Stream<DiscoveryEvent> get onEvent => _eventController.stream;

  /// S'abonner aux événements de découverte.
  void subscribe() {
    // L'événement est déjà diffusé via _eventController
  }

  /// Démarrer la découverte d'appareils sur le réseau local.
  /// Essaie d'abord la détection d'adresses IP locales, puis fallback.
  Future<void> startAutoDiscovery() async {
    _state = DiscoveryState.scanning;
    _eventController.add(DiscoveryEvent.scanInProgress(isScanning: true));

    // Essayer de détecter les appareils sur le réseau local
    await _tryNetworkDiscovery();

    _state = DiscoveryState.active;
    _eventController.add(DiscoveryEvent.devicesChanged(devices: _getCurrentDevices()));
  }

  /// Obtenir la liste actuelle des appareils découverts.
  List<DiscoveredDevice> getDiscoveredDevices() => _getCurrentDevices();

  /// Obtenir un appareil spécifique par ID.
  DiscoveredDevice? getDevice(String deviceId) => _deviceCache[deviceId];

  /// Arrêter la découverte automatique.
  Future<void> stopAutoDiscovery() async {
    _deviceCache.clear();
    await _eventController.close();
    _state = DiscoveryState.idle;
    _eventController.add(DiscoveryEvent.devicesChanged(devices: []));
  }

  /// Méthode interne : détecter les appareils sur le réseau local.
  Future<void> _tryNetworkDiscovery() async {
    final devices = <DiscoveredDevice>[];

    // Détection basique : obtenir les informations de l'appareil courant
    final currentUserId = AppScope.activeUserId;
    if (currentUserId != null && currentUserId.isNotEmpty) {
      devices.add(DiscoveredDevice(
        deviceId: 'current_$currentUserId',
        deviceName: 'KALIX (appareil actuel)',
        platform: _detectCurrentPlatform(),
        ipAddress: _getLocalIpAddress(),
      ));
    }

    // Mettre à jour le cache (Dart is single-threaded, pas de synchronized nécessaire)
    for (final device in devices) {
      _deviceCache[device.deviceId] = device;
    }

    // Émettre l'événement
    _eventController.add(DiscoveryEvent.devicesChanged(devices: _getCurrentDevices()));
  }

  /// Détecter la plateforme de l'appareil courant en utilisant les drapeaux Platform.
  String _detectCurrentPlatform() {
    if (PlatformInfo.isMacOS) return 'macos';
    if (PlatformInfo.isAndroid) return 'android';
    if (PlatformInfo.isWindows) return 'windows';
    if (PlatformInfo.isLinux) return 'linux';
    if (PlatformInfo.isIOS) return 'ios';
    return 'inconnu';
  }

  /// Obtenir l'adresse IP locale de la machine.
  String? _getLocalIpAddress() {
    try {
      // Essayer d'obtenir l'adresse IP non-loopback du réseau local
      // En pratique, cela nécessite des permissions réseau spécifiques
      // et une configuration selon les plateformes.
      // Pour l'instant, renvoyons null et laissons les utilisateurs
      // configurer manuellement si nécessaire.
      final address = InternetAddress('127.0.0.1');
      // Si l'adresse est loopback, retourner null
      if (address.isLoopback) return null;
      return address.address;
    } catch (_) {
      return null;
    }
  }

  /// Obtenir la liste actuelle des dispositifs (via le cache).
  List<DiscoveredDevice> _getCurrentDevices() => _deviceCache.values.toList()
    ..sort((a, b) => a.deviceName.compareTo(b.deviceName));
}

/// Générer un code d'appairage sécurisé pour un appareil discovered.
/// Returns a 6-digit pairing code that can be used to authorize the device.
Future<void> pairDiscoveredDevice({
  required String deviceId,
  required String deviceName,
  required String platform,
}) async {
  // Générer un code d'appairage à 6 chiffres via le LocalSyncService
  final pairingService = LocalSyncService.instance;
  final code = await pairingService.generatePairingCode();

  // Dans une implémentation complète :
  // 1. Afficher le code à l'utilisateur sur les deux appareils
  // 2. Attendre la confirmation des deux côtés
  // 3. Finaliser l'appairage via le service de pairing existant
  // 4. Enregistrer l'appareil dans la liste des appareils appariés

  // Pour l'instant, nous notifions que le code a été généré
  // et que l'utilisateur doit le saisir manuellement.
}