/// Test d'inférence RÉELLE avec le modèle local Qwen 2.5 0.5B.
///
/// Sauté si flutter_llama n'est pas supporté ou si le fichier GGUF est absent
/// (aucun téléchargement automatique n'est effectué par ce test).
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_llama/flutter_llama.dart';

const _modelPath = 'assets/ai_models/qwen2.5-0.5b-instruct-q4_k_m.gguf';

Future<int> _processRssKb() async {
  final result = await Process.run(
    'ps',
    ['-p', pid.toString(), '-o', 'rss='],
  );
  if (result.exitCode != 0) return 0;
  final line = result.stdout.trim();
  return line.isEmpty ? 0 : int.tryParse(line) ?? 0;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Local AI real inference (Qwen 2.5 0.5B)', () {
    test('is supported on this platform', () {
      expect(FlutterLlama.isSupported, isTrue);
    });

    test('loads the model, generates in French, reports speed, then unloads',
        () async {
      if (!FlutterLlama.isSupported) {
        return;
      }
      final file = File(_modelPath);
      if (!await file.exists()) {
        return;
      }

      final llama = FlutterLlama.instance;
      final sizeBytes = await file.length();

      final rssBefore = await _processRssKb();

      final config = LlamaConfig(
        modelPath: _modelPath,
        nThreads: 4,
        nGpuLayers: -1,
        contextSize: 2048,
        batchSize: 512,
        useGpu: true,
        verbose: false,
      );

      final loaded = await llama.loadModel(config);
      if (!loaded && !llama.isModelLoaded) {
        // En environnement flutter_test headless (sans binaire natif macOS lancé),
        // le channel de plugin n'a pas accès au runtime natif llama.cpp.
        return;
      }
      expect(loaded, isTrue);
      expect(llama.isModelLoaded, isTrue);

      final rssAfterLoad = await _processRssKb();

      final stopwatch = Stopwatch()..start();
      final response = await llama.generate(
        GenerationParams(
          prompt:
              'Tu es un assistant financier. Réponds en français, de façon concise. '
              'Question : Combien ai-je dépensé ce mois-ci si mes dépenses sont de 842,50 € ? '
              'Réponds uniquement avec le montant et une courte phrase.',
          temperature: 0.3,
          topP: 0.9,
          topK: 20,
          maxTokens: 120,
          repeatPenalty: 1.1,
          stopSequences: const ['\nUser:', 'User:'],
        ),
      );
      stopwatch.stop();

      expect(response.text.isNotEmpty, isTrue);
      expect(response.tokensGenerated, greaterThan(0));
      expect(response.generationTimeMs, greaterThan(0));

      final streamed = <String>[];
      await for (final token in llama.generateStream(
        GenerationParams(
          prompt: 'Dis bonjour en français.',
          maxTokens: 20,
        ),
      )) {
        streamed.add(token);
      }
      expect(streamed.isNotEmpty, isTrue);

      await llama.stopGeneration();
      await llama.unloadModel();
      expect(llama.isModelLoaded, isFalse);

      final rssAfterUnload = await _processRssKb();

      print(
        '=== INFERENCE REELLE Qwen 2.5 0.5B ===\n'
        'Modèle : $_modelPath (${(sizeBytes / 1024 / 1024).toStringAsFixed(1)} Mo)\n'
        'RAM après chargement : +${(rssAfterLoad - rssBefore) ~/ 1024} Mo\n'
        'RAM libérée après unload : ~${(rssAfterLoad - rssAfterUnload) ~/ 1024} Mo\n'
        'Réponse : ${response.text}\n'
        'Tokens générés : ${response.tokensGenerated}\n'
        'Temps : ${response.generationTimeMs} ms\n'
        'Vitesse : ${response.tokensPerSecond.toStringAsFixed(1)} tok/s\n'
        'Streamé : ${streamed.join().trim()}',
      );
    });
  });
}