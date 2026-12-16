import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/ai_conversation.dart';
import 'ai_provider.dart';

class OllamaException implements Exception {
  final String message;
  const OllamaException(this.message);

  @override
  String toString() => message;
}

/// Modèle de langage exécuté par Ollama sur cet ordinateur.
///
/// L'adresse est figée sur la boucle locale : ni réglage ni donnée ne peut
/// faire partir les questions ou les chiffres vers une autre machine.
class OllamaAiProvider implements AiProvider {
  static final Uri base = Uri.parse('http://127.0.0.1:11434');

  final http.Client client;
  final String model;

  /// Résumé chiffré calculé par KALIX, donné au modèle comme seule source.
  final String context;

  OllamaAiProvider({required this.client, required this.model, this.context = ''});

  /// Modèles déjà présents sur la machine. Liste vide si Ollama est absent.
  static Future<List<String>> installedModels({http.Client? client}) async {
    final c = client ?? http.Client();
    try {
      final response = await c
          .get(base.resolve('/api/tags'))
          .timeout(const Duration(seconds: 3));
      if (response.statusCode != 200) return const [];
      final models = (jsonDecode(response.body) as Map)['models'] as List? ?? [];
      return [for (final m in models) '${(m as Map)['name']}'];
    } catch (_) {
      return const [];
    } finally {
      if (client == null) c.close();
    }
  }

  @override
  Future<String> ask({
    required String prompt,
    required List<AiChatMessage> history,
  }) async {
    // L'historique contient déjà la dernière question : ne pas la doubler.
    final past = [...history];
    if (past.isNotEmpty && past.last.role == 'user' && past.last.content == prompt) {
      past.removeLast();
    }
    final recent = past.length > 12 ? past.sublist(past.length - 12) : past;
    final request = http.Request('POST', base.resolve('/api/chat'))
      ..followRedirects = false
      ..headers['content-type'] = 'application/json'
      ..body = jsonEncode({
        'model': model,
        'stream': false,
        'think': false,
        'messages': [
          {
            'role': 'system',
            'content': 'Tu es l’assistant de KALIX, une application de budget. '
                'Réponds en français, simplement et brièvement. N’invente '
                'jamais de montant : utilise uniquement les chiffres ci-dessous '
                'et dis-le quand une information manque. Pas de conseil '
                'd’investissement.\n$context',
          },
          for (final m in recent)
            {'role': m.role == 'user' ? 'user' : 'assistant', 'content': m.content},
          {'role': 'user', 'content': prompt},
        ],
      });
    final http.Response response;
    try {
      response = await http.Response.fromStream(
              await client.send(request).timeout(const Duration(minutes: 3)))
          .timeout(const Duration(minutes: 3));
    } on TimeoutException {
      throw const OllamaException('Le modèle met trop de temps à répondre.');
    } on http.ClientException {
      throw const OllamaException(
          'Ollama ne répond pas. Ouvre l’application Ollama sur ce Mac puis réessaie.');
    }
    if (response.statusCode != 200) {
      throw const OllamaException(
          'Ollama a refusé la demande. Vérifie que le modèle choisi est installé.');
    }
    final body = jsonDecode(utf8.decode(response.bodyBytes)) as Map;
    final text = '${(body['message'] as Map?)?['content'] ?? ''}'.trim();
    if (text.isEmpty) throw const OllamaException('Le modèle n’a rien répondu.');
    return text;
  }
}
