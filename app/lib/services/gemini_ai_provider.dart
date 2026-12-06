import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException;

import 'package:http/http.dart' as http;

import '../models/ai_conversation.dart';
import 'ai_provider.dart';

/// Erreur typée renvoyée par [GeminiAiProvider].
///
/// Les messages sont nettoyés avant d'atteindre cette exception : la clé API
/// n'est jamais journalisée ni incluse dans [message] ou [toString].
class GeminiException implements Exception {
  static const String codeMissingKey = 'missing_key';
  static const String codeKeyInvalid = 'key_invalid';
  static const String codeKeyRevoked = 'key_revoked';
  static const String codeQuotaExceeded = 'quota_exceeded';
  static const String codeServerError = 'server_error';
  static const String codeHttpStatus = 'http_status';
  static const String codeTimeout = 'timeout';
  static const String codeEmptyResponse = 'empty_response';
  static const String codeInvalidResponse = 'invalid_response';
  static const String codeStatus = 'status';
  static const String codeInsecureEndpoint = 'insecure_endpoint';

  final String code;
  final String message;

  const GeminiException(this.code, this.message);

  @override
  String toString() => 'GeminiException($code): $message';
}

/// fournisseur Gemini basé sur l'API Interactions (GA).
///
/// Aucune donnée financière n'est ajoutée automatiquement : seul le message
/// explicite et l'historique fournis par l'appelant sont envoyés. `store:false`
/// demande à Google de ne pas conserver la conversation.
class GeminiAiProvider implements AiProvider {
  static const String defaultBaseUrl = 'https://generativelanguage.googleapis.com';
  static const String defaultModel = 'gemini-3.8-flash';
  static const Duration defaultTimeout = Duration(seconds: 20);
  static const int defaultMaxOutputTokens = 1024;

  final http.Client _client;
  final Future<String?> Function() _apiKeyProvider;

  final String baseUrl;
  final String model;
  final Duration timeout;
  final String? systemInstruction;
  final int maxOutputTokens;

  GeminiAiProvider({
    required this._client,
    required this._apiKeyProvider,
    this.baseUrl = defaultBaseUrl,
    this.model = defaultModel,
    this.timeout = defaultTimeout,
    this.systemInstruction,
    this.maxOutputTokens = defaultMaxOutputTokens,
  }) {
    final error = validateBaseUrl(baseUrl);
    if (error != null) {
      throw const GeminiException(
        GeminiException.codeInsecureEndpoint,
        'URL Gemini non sécurisée.',
      );
    }
  }

  /// N'autorise que HTTPS, sauf un proxy local explicite en development.
  ///
  /// Une clé API et des messages ne doivent jamais transiter en clair sur un
  /// réseau non fiable, y compris lorsque l'URL est configurable par l'utilisateur.
  static String? validateBaseUrl(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return 'L’URL de base Gemini est obligatoire.';
    }
    Uri uri;
    try {
      uri = Uri.parse(raw.trim());
    } catch (_) {
      return 'URL Gemini invalide.';
    }
    if (uri.scheme == 'https' && uri.host.isNotEmpty) return null;
    final host = uri.host.toLowerCase();
    final isLoopback = host == 'localhost' || host == '127.0.0.1' || host == '::1';
    if (uri.scheme == 'http' && isLoopback) return null;
    return 'Utilisez une URL HTTPS pour Gemini (HTTP uniquement sur localhost).';
  }

  Uri get _endpoint {
    final normalized = baseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    return Uri.parse('$normalized/v1/interactions');
  }

  @override
  Future<String> ask({
    required String prompt,
    required List<AiChatMessage> history,
  }) async {
    // La clé est relue à chaque appel : un changement dans le trousseau est
    // immédiatement pris en compte, sans recréer le fournisseur.
    final key = (await _apiKeyProvider())?.trim();
    if (key == null || key.isEmpty) {
      throw const GeminiException(
        GeminiException.codeMissingKey,
        'Aucune clé API Gemini n’est configurée.',
      );
    }

    final body = <String, dynamic>{
      'model': model,
      'input': _buildInput(prompt: prompt, history: history),
      if (systemInstruction != null && systemInstruction!.trim().isNotEmpty)
        'system_instruction': systemInstruction,
      'generation_config': <String, dynamic>{'max_output_tokens': maxOutputTokens},
      'store': false,
    };

    late final http.Response response;
    try {
      response = await _client
          .post(
            _endpoint,
            headers: <String, String>{
              'x-goog-api-key': key,
              'Content-Type': 'application/json; charset=utf-8',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const GeminiException(
        GeminiException.codeTimeout,
        'Gemini n’a pas répondu dans le délai imparti.',
      );
    } on SocketException {
      throw const GeminiException(
        GeminiException.codeTimeout,
        'Connexion à Gemini impossible (réseau indisponible).',
      );
    } catch (error) {
      throw GeminiException(
        GeminiException.codeHttpStatus,
        'Appel Gemini impossible : ${_redact(error.toString(), key)}',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwHttpError(response: response, key: key);
    }

    return _extractText(responseBody: response.body, key: key);
  }

  /// Construit la liste des étapes au format Interactions.
  ///
  /// Le dernier message de l'historique est comparé au prompt pour éviter
  /// d'envoyer deux fois la même saisie.
  List<Map<String, dynamic>> _buildInput({
    required String prompt,
    required List<AiChatMessage> history,
  }) {
    final steps = <Map<String, dynamic>>[
      for (final message in history)
        _step(role: message.role, text: message.content),
    ];

    final last = history.isEmpty ? null : history.last;
    if (last == null || last.role != 'user' || last.content != prompt) {
      steps.add(_step(role: 'user', text: prompt));
    }
    return steps;
  }

  Map<String, dynamic> _step({required String role, required String text}) {
    return <String, dynamic>{
      'type': role == 'assistant' ? 'model_output' : 'user_input',
      'content': <Map<String, String>>[
        <String, String>{'type': 'text', 'text': text},
      ],
    };
  }

  Never _throwHttpError({required http.Response response, required String key}) {
    final statusCode = response.statusCode;
    final code = switch (statusCode) {
      401 => GeminiException.codeKeyInvalid,
      403 => GeminiException.codeKeyRevoked,
      429 => GeminiException.codeQuotaExceeded,
      >= 500 => GeminiException.codeServerError,
      _ => GeminiException.codeHttpStatus,
    };
    final detail = _errorMessage(_decode(response.body), key) ??
        _defaultHttpMessage(code, statusCode);
    throw GeminiException(code, detail);
  }

  String _extractText({required String responseBody, required String key}) {
    final decoded = _decode(responseBody);
    if (decoded == null) {
      throw const GeminiException(
        GeminiException.codeInvalidResponse,
        'Réponse Gemini illisible (JSON invalide).',
      );
    }

    final status = decoded['status'];
    if (status is String && status.isNotEmpty && status.toLowerCase() != 'completed') {
      final detail = _errorMessage(decoded, key) ??
          _redact('Statut Gemini inattendu : $status', key);
      throw GeminiException(GeminiException.codeStatus, detail);
    }

    final steps = decoded['steps'];
    if (steps is! List) {
      throw const GeminiException(
        GeminiException.codeInvalidResponse,
        'Réponse Gemini sans liste d’étapes.',
      );
    }

    final buffer = StringBuffer();
    for (final step in steps) {
      if (step is! Map || step['type'] != 'model_output') continue;

      final content = step['content'];
      if (content is! List) {
        throw const GeminiException(
          GeminiException.codeInvalidResponse,
          'Étape Gemini sans contenu exploitable.',
        );
      }
      for (final part in content) {
        if (part is! Map || part['type'] != 'text') continue;
        final text = part['text'];
        if (text is! String) {
          throw const GeminiException(
            GeminiException.codeInvalidResponse,
            'Contenu textuel Gemini invalide.',
          );
        }
        buffer.writeln(text);
      }
    }

    final text = buffer.toString().trim();
    if (text.isEmpty) {
      throw const GeminiException(
        GeminiException.codeEmptyResponse,
        'Gemini n’a renvoyé aucun texte.',
      );
    }
    return text;
  }

  Map<String, dynamic>? _decode(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  String? _errorMessage(Map<String, dynamic>? decoded, String key) {
    if (decoded == null) return null;

    final error = decoded['error'];
    if (error is Map && error['message'] is String) {
      final message = (error['message'] as String).trim();
      if (message.isNotEmpty) return _redact(message, key);
    }
    final topLevel = decoded['message'];
    if (topLevel is String && topLevel.trim().isNotEmpty) {
      return _redact(topLevel.trim(), key);
    }
    return null;
  }

  String _defaultHttpMessage(String code, int statusCode) {
    return switch (code) {
      GeminiException.codeKeyInvalid => 'Clé API Gemini invalide (HTTP $statusCode).',
      GeminiException.codeKeyRevoked => 'Clé API Gemini révoquée ou sans accès (HTTP $statusCode).',
      GeminiException.codeQuotaExceeded => 'Quota Gemini dépassé (HTTP $statusCode).',
      GeminiException.codeServerError => 'Serveur Gemini indisponible (HTTP $statusCode).',
      _ => 'Gemini a refusé la requête (HTTP $statusCode).',
    };
  }

  /// Supprime la clé (et ses longs préfixes) de tout texte destiné à l'utilisateur.
  String _redact(String value, String key) {
    const mask = '[CLÉ MASQUÉE]';
    var result = value.replaceAll(key, mask);
    if (key.length >= 8) {
      for (var length = key.length - 1; length >= 8; length--) {
        result = result.replaceAll(key.substring(0, length), mask);
      }
    }
    return result;
  }
}
