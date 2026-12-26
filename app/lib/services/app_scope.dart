import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Représente un profil local sur l'appareil.
class LocalProfile {
  const LocalProfile({
    required this.id,
    required this.name,
    required this.createdAt,
    this.avatar = 'person',
  });

  /// Clé d'icône (voir [profileAvatars] dans la page Profil).
  final String avatar;

  final String id;
  final String name;
  final String createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'createdAt': createdAt,
        'avatar': avatar,
      };

  factory LocalProfile.fromJson(Map<String, dynamic> json) => LocalProfile(
        id: json['id'] as String,
        name: json['name'] as String? ?? 'Profil',
        createdAt: json['createdAt'] as String? ?? '',
        avatar: json['avatar'] as String? ?? 'person',
      );
}

/// Périmètre utilisateur actif (local-first, multi-profils isolés par userId).
///
/// L'architecture DB/services isole toutes les données par `userId`.
/// Aucune donnée n'est partagée entre scopes : tout accès passe par ce scope.
class AppScope {
  const AppScope._();

  static const String defaultUserId = 'primary';
  static const String _profilesKey = 'kalix_local_profiles_v1';
  static const String _activeProfileKey = 'kalix_active_profile_v1';

  static final ValueNotifier<String> activeUserNotifier =
      ValueNotifier<String>(defaultUserId);

  /// Identifiant local du profil actif. Ne jamais deviner/partager entre profils.
  static String get activeUserId => activeUserNotifier.value;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final profiles = await getProfiles();
    final savedActive = prefs.getString(_activeProfileKey);
    if (savedActive != null && profiles.any((p) => p.id == savedActive)) {
      activeUserNotifier.value = savedActive;
    } else {
      activeUserNotifier.value = defaultUserId;
    }
  }

  static Future<List<LocalProfile>> getProfiles() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_profilesKey);
    final List<LocalProfile> list = [];
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            list.add(LocalProfile.fromJson(item));
          }
        }
      } catch (_) {}
    }
    if (!list.any((p) => p.id == defaultUserId)) {
      list.insert(
        0,
        LocalProfile(
          id: defaultUserId,
          name: 'Profil principal',
          createdAt: DateTime.now().toIso8601String(),
        ),
      );
      await _saveProfiles(list);
    }
    return list;
  }

  static Future<void> _saveProfiles(List<LocalProfile> profiles) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _profilesKey,
      jsonEncode(profiles.map((p) => p.toJson()).toList()),
    );
  }

  static Future<LocalProfile> createProfile(String name,
      {String avatar = 'person'}) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Le nom du profil ne peut pas être vide.');
    }
    final profiles = await getProfiles();
    final id = 'profile_${DateTime.now().microsecondsSinceEpoch}';
    final profile = LocalProfile(
      id: id,
      name: trimmed,
      createdAt: DateTime.now().toIso8601String(),
      avatar: avatar,
    );
    profiles.add(profile);
    await _saveProfiles(profiles);
    return profile;
  }

  static Future<void> setAvatar(String userId, String avatar) async {
    final profiles = await getProfiles();
    await _saveProfiles([
      for (final p in profiles)
        p.id == userId
            ? LocalProfile(
                id: p.id,
                name: p.name,
                createdAt: p.createdAt,
                avatar: avatar)
            : p,
    ]);
  }

  /// Retire un profil de la liste. Les données doivent être purgées avant :
  /// voir `ProfileDeletionService`, seul appelant prévu.
  static Future<void> removeProfileEntry(String userId) async {
    if (userId == defaultUserId) {
      throw ArgumentError('Le profil principal ne peut pas être supprimé.');
    }
    final profiles = await getProfiles();
    if (activeUserId == userId) await switchProfile(defaultUserId);
    await _saveProfiles(profiles.where((p) => p.id != userId).toList());
  }

  static Future<void> switchProfile(String userId) async {
    final profiles = await getProfiles();
    if (!profiles.any((p) => p.id == userId)) {
      throw ArgumentError('Profil introuvable : $userId');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_activeProfileKey, userId);
    activeUserNotifier.value = userId;
  }

  @visibleForTesting
  static void resetForTest() {
    activeUserNotifier.value = defaultUserId;
  }
}
