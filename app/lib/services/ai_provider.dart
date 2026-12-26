// Abstract interface for an AI provider.
//
// Implementations may call remote services (e.g., Gemini, OpenAI) or run a
// local model. The core app never assumes a particular provider – it only
// interacts through this interface.
//
// If no provider is configured, a `NoOpAiProvider` is used which returns a
// harmless placeholder response and never transmits user data.

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:meta/meta.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/ai_conversation.dart';
import 'crypto_service.dart';
import 'gemini_ai_provider.dart';
import 'secure_key_store.dart';

/// Abstract AI provider.
abstract class AiProvider {
  /// Returns a response for the given `prompt` and `history`.
  ///
  /// * `prompt` – the latest user input.
  /// * `history` – ordered list of previous messages (oldest first).
  ///
  /// Implementations must never modify the input list.
  Future<String> ask({required String prompt, required List<AiChatMessage> history});
}

/// Configuration effective d'un fournisseur d'IA, sans jamais contenir la clé.
@immutable
class AiProviderSettings {
  /// `'none'` (par défaut) ou `'gemini'`.
  final String provider;
  final String model;

  /// Vrai uniquement si une clé non vide est présente dans le trousseau sécurisé.
  final bool apiKeyConfigured;
  final bool consentGiven;
  final String baseUrl;

  const AiProviderSettings({
    required this.provider,
    required this.model,
    required this.apiKeyConfigured,
    required this.consentGiven,
    required this.baseUrl,
  });

  /// Le mode distant n'est actif que si les trois conditions sont réunies.
  bool get isRemoteEnabled =>
      provider == 'gemini' && consentGiven && apiKeyConfigured;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiProviderSettings &&
          other.provider == provider &&
          other.model == model &&
          other.apiKeyConfigured == apiKeyConfigured &&
          other.consentGiven == consentGiven &&
          other.baseUrl == baseUrl;

  @override
  int get hashCode =>
      Object.hash(provider, model, apiKeyConfigured, consentGiven, baseUrl);
}

/// Stockage de la clé API Gemini dans le trousseau système.
///
/// [SecureStorageKeyStore] utilise l'entrée `kalix_master_key` pour la clé de
/// chiffrement de la base : on ne peut pas y écrire la clé API sans détruire
/// cette dernière. Cette sous-classe réutilise le même mécanisme sécurisé avec
/// une entrée distincte, et court-circuite la migration de clé maître.
class GeminiApiKeyStore extends SecureStorageKeyStore {
  static const String apiKeyEntry = 'kalix_gemini_api_key';

  static const FlutterSecureStorage _apiStorage = FlutterSecureStorage(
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
    lOptions: LinuxOptions.defaultOptions,
  );

  @override
  Future<String?> read() => _apiStorage.read(key: apiKeyEntry);

  @override
  Future<void> write(String keyBase64) =>
      _apiStorage.write(key: apiKeyEntry, value: keyBase64);

  @override
  Future<void> delete() => _apiStorage.delete(key: apiKeyEntry);
}

/// Fabrique du fournisseur courant.
///
/// Par défaut (aucune préférence, aucun consentement, aucune clé), elle renvoie
/// [NoOpAiProvider] : aucun appel réseau n'est effectué. Les réglages sont lus
/// dans [SharedPreferences], la clé uniquement dans le trousseau sécurisé.
class AiProviderFactory {
  AiProviderFactory._();

  static const String prefProvider = 'ai.provider';
  static const String prefModel = 'ai.model';
  static const String prefBaseUrl = 'ai.gemini.base_url';
  static const String prefConsent = 'ai.gemini.consent';

  static SharedPreferences? _preferences;
  static SecretKeyStore? _keyStore;

  /// Injection optionnelle (tests, isolats) des dépendances de stockage.
  static void setDependencies({
    SharedPreferences? preferences,
    SecretKeyStore? keyStore,
  }) {
    if (preferences != null) _preferences = preferences;
    if (keyStore != null) _keyStore = keyStore;
  }

  /// Réinitialise les dépendances injectées (utile entre deux tests).
  static void resetForTesting() {
    _preferences = null;
    _keyStore = null;
  }

  static Future<SharedPreferences> _prefs() async =>
      _preferences ?? await SharedPreferences.getInstance();

  static SecretKeyStore get _store => _keyStore ??= GeminiApiKeyStore();

  /// Écrit les réglages choisis par l'utilisateur.
  ///
  /// Passer [clearApiKey] supprime la clé du trousseau ; sinon une clé non vide
  /// remplace l'ancienne. La clé n'est jamais écrite dans les préférences.
  static Future<void> configure({
    required String provider,
    required String model,
    required String baseUrl,
    required bool consentGiven,
    String? apiKey,
    bool clearApiKey = false,
  }) async {
    final prefs = await _prefs();
    final normalizedProvider = provider == 'gemini' ? 'gemini' : 'none';
    final normalizedModel = model.trim().isEmpty
        ? GeminiAiProvider.defaultModel
        : model.trim();
    final normalizedBaseUrl = baseUrl.trim().isEmpty
        ? GeminiAiProvider.defaultBaseUrl
        : baseUrl.trim();
    final endpointError = GeminiAiProvider.validateBaseUrl(normalizedBaseUrl);
    if (endpointError != null) {
      throw ArgumentError(endpointError);
    }

    await prefs.setString(prefProvider, normalizedProvider);
    await prefs.setString(prefModel, normalizedModel);
    await prefs.setString(prefBaseUrl, normalizedBaseUrl);
    await prefs.setBool(
      prefConsent,
      normalizedProvider == 'gemini' && consentGiven,
    );

    if (clearApiKey) {
      await _store.delete();
    } else {
      final trimmedKey = apiKey?.trim() ?? '';
      if (trimmedKey.isNotEmpty) await _store.write(trimmedKey);
    }
  }

  /// Supprime uniquement la clé API ; le fournisseur repasse en mode local.
  static Future<void> clearApiKey() => _store.delete();

  /// Révoque l'accès distant : clé supprimée, consentement et fournisseur
  /// remis à zéro. Aucun appel réseau ne peut plus être déclenché.
  static Future<void> revoke() async {
    final prefs = await _prefs();
    await _store.delete();
    await prefs.setString(prefProvider, 'none');
    await prefs.setBool(prefConsent, false);
  }

  /// État affiché à l'utilisateur ; la clé n'est représentée que par un booléen.
  static Future<AiProviderSettings> currentSettings() async {
    final prefs = await _prefs();
    String? storedKey;
    try {
      storedKey = await _store.read();
    } catch (_) {
      // Trousseau indisponible : on se comporte comme si aucune clé n'existait.
      storedKey = null;
    }

    return AiProviderSettings(
      provider: prefs.getString(prefProvider) ?? 'none',
      model: prefs.getString(prefModel) ?? GeminiAiProvider.defaultModel,
      apiKeyConfigured: storedKey != null && storedKey.trim().isNotEmpty,
      consentGiven: prefs.getBool(prefConsent) ?? false,
      baseUrl: prefs.getString(prefBaseUrl) ?? GeminiAiProvider.defaultBaseUrl,
    );
  }

  /// Renvoie le fournisseur actif.
  ///
  /// Sans consentement explicite ou sans clé, renvoie systématiquement le
  /// fournisseur local [NoOpAiProvider] : aucune donnée n'est transmise.
  static Future<AiProvider> getProvider({http.Client? client}) async {
    final settings = await currentSettings();
    if (!settings.isRemoteEnabled) {
      return const NoOpAiProvider();
    }

    return GeminiAiProvider(
      client: client ?? http.Client(),
      apiKeyProvider: () async {
        try {
          return (await _store.read())?.trim();
        } catch (_) {
          return null;
        }
      },
      baseUrl: settings.baseUrl,
      model: settings.model,
      systemInstruction:
          'Réponds en français. Ne réclame aucune donnée financière : '
          'seules les informations explicitement écrites dans la conversation '
          'peuvent être utilisées.',
    );
  }
}

/// No‑op provider used when no real AI backend is configured.
/// It returns a clear placeholder response and does not send any data.
@immutable
class NoOpAiProvider implements AiProvider {
  const NoOpAiProvider();

  @override
  Future<String> ask({required String prompt, required List<AiChatMessage> history}) async {
    // Simulate a tiny delay to keep UI responsiveness.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return '🛈 Aucun fournisseur d’IA n’est configuré. Cette requête reste locale et ne fait aucune appel réseau.';
  }
}
