import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kalix/models/ai_conversation.dart';
import 'package:kalix/services/gemini_ai_provider.dart';

void main() {
  const testKey = 'test-api-key-0123456789';
  const endpoint = 'https://generativelanguage.googleapis.com/v1/interactions';

  Map<String, dynamic> successBody({String text = 'Réponse Gemini'}) {
    return <String, dynamic>{
      'id': 'interaction-1',
      'object': 'interaction',
      'status': 'completed',
      'steps': <dynamic>[
        <String, dynamic>{
          'type': 'model_output',
          'content': <dynamic>[
            <String, dynamic>{'type': 'text', 'text': text},
          ],
        },
      ],
      'usage': <String, dynamic>{'total_tokens': 12},
    };
  }

  http.Response jsonResponse(Object body, {int status = 200}) {
    return http.Response(
      jsonEncode(body),
      status,
      headers: <String, String>{'content-type': 'application/json'},
    );
  }

  Future<GeminiException> captureError(Future<void> Function() action) async {
    try {
      await action();
    } on GeminiException catch (error) {
      return error;
    }
    fail('Une GeminiException était attendue.');
  }

  void expectNoKey(Object error) {
    final message = error.toString();
    expect(message, isNot(contains(testKey)));
    expect(message, isNot(contains(testKey.substring(0, 8))));
  }

  group('validation du point d’accès Gemini', () {
    test('accepte HTTPS et le HTTP local explicite', () {
      expect(
        GeminiAiProvider.validateBaseUrl('https://generativelanguage.googleapis.com'),
        isNull,
      );
      expect(
        GeminiAiProvider.validateBaseUrl('http://127.0.0.1:8080/v1'),
        isNull,
      );
    });

    test('refuse HTTP public et les URL invalides', () {
      expect(
        GeminiAiProvider.validateBaseUrl('http://api.example.com'),
        isNotNull,
      );
      expect(GeminiAiProvider.validateBaseUrl(''), isNotNull);
      expect(GeminiAiProvider.validateBaseUrl('not a url'), isNotNull);
    });

    test('le constructeur refuse une URL non sécurisée avant tout appel réseau', () {
      final client = MockClient((_) async => jsonResponse(successBody()));
      expect(
        () => GeminiAiProvider(
          client: client,
          apiKeyProvider: () async => testKey,
          baseUrl: 'http://api.example.com',
        ),
        throwsA(
          isA<GeminiException>().having(
            (error) => error.code,
            'code',
            GeminiException.codeInsecureEndpoint,
          ),
        ),
      );
    });
  });

  test('valid response maps history, headers and store:false', () async {
    http.Request? captured;
    final client = MockClient((request) async {
      captured = request;
      return jsonResponse(successBody());
    });
    final provider = GeminiAiProvider(
      client: client,
      apiKeyProvider: () async => testKey,
    );

    final answer = await provider.ask(
      prompt: 'Dernière question',
      history: <AiChatMessage>[
        const AiChatMessage(role: 'user', content: 'Bonjour', timestamp: 1),
        const AiChatMessage(role: 'assistant', content: 'Bonsoir', timestamp: 2),
        const AiChatMessage(
          role: 'user',
          content: 'Question intermédiaire',
          timestamp: 3,
        ),
      ],
    );

    expect(answer, 'Réponse Gemini');
    expect(captured, isNotNull);
    expect(captured!.method, 'POST');
    expect(captured!.url, Uri.parse(endpoint));
    expect(captured!.headers['x-goog-api-key'], testKey);
    expect(captured!.headers['Content-Type'], contains('application/json'));

    final body = jsonDecode(captured!.body) as Map<String, dynamic>;
    expect(body['model'], GeminiAiProvider.defaultModel);
    expect(body['store'], isFalse);
    expect(body['generation_config'], <String, dynamic>{'max_output_tokens': 1024});
    final steps = body['input'] as List<dynamic>;
    expect(steps, hasLength(4));
    expect(
      steps.map((step) => (step as Map<String, dynamic>)['type']).toList(),
      <String>['user_input', 'model_output', 'user_input', 'user_input'],
    );
    expect(
      (steps.first as Map<String, dynamic>)['content'][0]['text'],
      'Bonjour',
    );
    expect(
      (steps.last as Map<String, dynamic>)['content'][0]['text'],
      'Dernière question',
    );
  });

  test('prompt already present as last user message is not duplicated', () async {
    Map<String, dynamic>? sent;
    final client = MockClient((request) async {
      sent = jsonDecode(request.body) as Map<String, dynamic>;
      return jsonResponse(successBody());
    });
    final provider = GeminiAiProvider(
      client: client,
      apiKeyProvider: () async => testKey,
    );

    await provider.ask(
      prompt: 'Déjà envoyé',
      history: <AiChatMessage>[
        const AiChatMessage(role: 'user', content: 'Déjà envoyé', timestamp: 1),
      ],
    );

    expect((sent!['input'] as List<dynamic>), hasLength(1));
    expect(sent!['store'], isFalse);
  });

  test('system instruction and custom model are sent when provided', () async {
    Map<String, dynamic>? sent;
    final client = MockClient((request) async {
      sent = jsonDecode(request.body) as Map<String, dynamic>;
      return jsonResponse(successBody());
    });
    final provider = GeminiAiProvider(
      client: client,
      apiKeyProvider: () async => testKey,
      model: 'gemini-4-hydrogen',
      systemInstruction: 'Réponds en français.',
      maxOutputTokens: 256,
    );

    await provider.ask(prompt: 'Bonjour', history: const <AiChatMessage>[]);

    expect(sent!['model'], 'gemini-4-hydrogen');
    expect(sent!['system_instruction'], 'Réponds en français.');
    expect(sent!['generation_config'], <String, dynamic>{'max_output_tokens': 256});
    expect(sent!['store'], isFalse);
  });

  test('API key is re-read on each call', () async {
    final usedKeys = <String?>[];
    final client = MockClient((request) async {
      usedKeys.add(request.headers['x-goog-api-key']);
      return jsonResponse(successBody());
    });
    var currentKey = 'first-key-12345678';
    final provider = GeminiAiProvider(
      client: client,
      apiKeyProvider: () async => currentKey,
    );

    await provider.ask(prompt: 'un', history: const <AiChatMessage>[]);
    currentKey = 'second-key-87654321';
    await provider.ask(prompt: 'deux', history: const <AiChatMessage>[]);

    expect(usedKeys, <String?>['first-key-12345678', 'second-key-87654321']);
  });

  test('missing key fails before any network call', () async {
    final client = MockClient((request) async {
      fail('Aucun appel réseau ne doit être fait sans clé.');
    });
    final provider = GeminiAiProvider(
      client: client,
      apiKeyProvider: () async => null,
    );

    final error = await captureError(() => provider.ask(
          prompt: 'test',
          history: const <AiChatMessage>[],
        ));
    expect(error.code, GeminiException.codeMissingKey);
  });

  test('empty key fails before any network call', () async {
    final client = MockClient((request) async {
      fail('Aucun appel réseau ne doit être fait avec une clé vide.');
    });
    final provider = GeminiAiProvider(
      client: client,
      apiKeyProvider: () async => '   ',
    );

    final error = await captureError(() => provider.ask(
          prompt: 'test',
          history: const <AiChatMessage>[],
        ));
    expect(error.code, GeminiException.codeMissingKey);
  });

  test('invalid JSON raises invalid_response', () async {
    final client = MockClient(
      (request) async => http.Response('not json', 200),
    );
    final provider = GeminiAiProvider(
      client: client,
      apiKeyProvider: () async => testKey,
    );

    final error = await captureError(() => provider.ask(
          prompt: 'test',
          history: const <AiChatMessage>[],
        ));
    expect(error.code, GeminiException.codeInvalidResponse);
  });

  test('missing model_output steps raise empty_response', () async {
    final client = MockClient((request) async {
      final body = successBody();
      body['steps'] = <dynamic>[];
      return jsonResponse(body);
    });
    final provider = GeminiAiProvider(
      client: client,
      apiKeyProvider: () async => testKey,
    );

    final error = await captureError(() => provider.ask(
          prompt: 'test',
          history: const <AiChatMessage>[],
        ));
    expect(error.code, GeminiException.codeEmptyResponse);
  });

  test('non-completed status raises status', () async {
    final client = MockClient((request) async {
      return jsonResponse(<String, dynamic>{
        'status': 'failed',
        'error': <String, dynamic>{'message': 'Génération interrompue'},
        'steps': <dynamic>[],
      });
    });
    final provider = GeminiAiProvider(
      client: client,
      apiKeyProvider: () async => testKey,
    );

    final error = await captureError(() => provider.ask(
          prompt: 'test',
          history: const <AiChatMessage>[],
        ));
    expect(error.code, GeminiException.codeStatus);
  });

  test('401 maps to key_invalid and redacts the key', () async {
    final client = MockClient((request) async {
      return jsonResponse(<String, dynamic>{
        'error': <String, dynamic>{
          'code': 401,
          'status': 'UNAUTHENTICATED',
          'message': 'Clé invalide : $testKey',
        },
      }, status: 401);
    });
    final provider = GeminiAiProvider(
      client: client,
      apiKeyProvider: () async => testKey,
    );

    final error = await captureError(() => provider.ask(
          prompt: 'test',
          history: const <AiChatMessage>[],
        ));
    expect(error.code, GeminiException.codeKeyInvalid);
    expectNoKey(error);
  });

  test('403 maps to key_revoked and redacts the key', () async {
    final client = MockClient((request) async {
      return jsonResponse(<String, dynamic>{
        'error': <String, dynamic>{
          'code': 403,
          'message': 'Accès refusé pour $testKey',
        },
      }, status: 403);
    });
    final provider = GeminiAiProvider(
      client: client,
      apiKeyProvider: () async => testKey,
    );

    final error = await captureError(() => provider.ask(
          prompt: 'test',
          history: const <AiChatMessage>[],
        ));
    expect(error.code, GeminiException.codeKeyRevoked);
    expectNoKey(error);
  });

  test('429 maps to quota_exceeded', () async {
    final client = MockClient((request) async {
      return jsonResponse(<String, dynamic>{
        'error': <String, dynamic>{
          'code': 429,
          'message': 'Resource exhausted',
          'status': 'RESOURCE_EXHAUSTED',
        },
      }, status: 429);
    });
    final provider = GeminiAiProvider(
      client: client,
      apiKeyProvider: () async => testKey,
    );

    final error = await captureError(() => provider.ask(
          prompt: 'test',
          history: const <AiChatMessage>[],
        ));
    expect(error.code, GeminiException.codeQuotaExceeded);
    expect(error.message, contains('Resource exhausted'));
  });

  test('500 maps to server_error', () async {
    final client = MockClient((request) async {
      return jsonResponse(<String, dynamic>{
        'error': <String, dynamic>{'code': 500, 'message': 'Internal error'},
      }, status: 500);
    });
    final provider = GeminiAiProvider(
      client: client,
      apiKeyProvider: () async => testKey,
    );

    final error = await captureError(() => provider.ask(
          prompt: 'test',
          history: const <AiChatMessage>[],
        ));
    expect(error.code, GeminiException.codeServerError);
  });

  test('TimeoutException maps to timeout', () async {
    final client = MockClient((request) async {
      throw TimeoutException('trop lent');
    });
    final provider = GeminiAiProvider(
      client: client,
      apiKeyProvider: () async => testKey,
    );

    final error = await captureError(() => provider.ask(
          prompt: 'test',
          history: const <AiChatMessage>[],
        ));
    expect(error.code, GeminiException.codeTimeout);
  });

  test('SocketException maps to timeout', () async {
    final client = MockClient((request) async {
      throw SocketException('réseau indisponible');
    });
    final provider = GeminiAiProvider(
      client: client,
      apiKeyProvider: () async => testKey,
    );

    final error = await captureError(() => provider.ask(
          prompt: 'test',
          history: const <AiChatMessage>[],
        ));
    expect(error.code, GeminiException.codeTimeout);
  });
}
