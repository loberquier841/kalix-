import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kalix/models/ai_conversation.dart';
import 'package:kalix/services/ai_provider.dart';
import 'package:kalix/services/ollama_ai_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('la question ne part que vers 127.0.0.1, avec le résumé', () async {
    late http.Request sent;
    final provider = OllamaAiProvider(
      model: 'gemma4:12b',
      context: 'Dépenses : 42,00 €',
      client: MockClient((request) async {
        sent = request;
        return http.Response.bytes(
            utf8.encode(jsonEncode({'message': {'content': 'Tu as dépensé 42 €.'}})), 200);
      }),
    );
    final answer = await provider.ask(prompt: 'Combien ?', history: [
      AiChatMessage(role: 'user', content: 'Combien ?', timestamp: 0),
    ]);
    expect(answer, 'Tu as dépensé 42 €.');
    expect(sent.url.host, '127.0.0.1');
    expect(sent.followRedirects, isFalse);
    final messages = (jsonDecode(sent.body) as Map)['messages'] as List;
    expect(messages, hasLength(2));
    expect(messages.first['content'], contains('42,00 €'));
  });

  test('une erreur du serveur devient un message lisible', () async {
    final provider = OllamaAiProvider(
      model: 'absent',
      client: MockClient((_) async => http.Response('nope', 404)),
    );
    expect(provider.ask(prompt: 'x', history: const []),
        throwsA(isA<OllamaException>()));
  });

  test('choisir Ollama ne donne aucun accès distant', () async {
    SharedPreferences.setMockInitialValues(
        {'ai.provider': 'ollama', 'ai.gemini.consent': true});
    AiProviderFactory.resetForTesting();
    const settings = AiProviderSettings(
      provider: 'ollama',
      model: 'gemma4:12b',
      apiKeyConfigured: true,
      consentGiven: true,
      baseUrl: '',
    );
    expect(settings.isRemoteEnabled, isFalse);
  });
}
