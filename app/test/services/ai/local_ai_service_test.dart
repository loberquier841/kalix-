import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kalix/models/ai/ai_model_status.dart';
import 'package:kalix/services/ai/local_ai_service.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
  });

  group('LocalAiService', () {
    test('état initial : modèle non installé', () {
      final service = LocalAiService.instance;
      expect(service.model.status, AiModelStatus.notInstalled);
      expect(service.model.isReady, isFalse);
      expect(service.model.isInstalling, isFalse);
    });

    test('markModelReady passe le modèle à prêt', () async {
      final service = LocalAiService.instance;
      await service.uninstallModel();
      expect(service.model.status, AiModelStatus.notInstalled);

      await service.markModelReady();
      expect(service.model.status, AiModelStatus.ready);
      expect(service.model.isReady, isTrue);

      // Nettoyage pour ne pas impacter les autres tests.
      await service.uninstallModel();
      expect(service.model.status, AiModelStatus.notInstalled);
    });

    test('installModel ne passe pas à prêt sans fichier modèle', () async {
      final service = LocalAiService.instance;
      await service.uninstallModel();

      // L'installation simulée ne crée pas de fichier réel : reste non installé.
      await service.installModel();
      expect(service.model.status, AiModelStatus.notInstalled);
      expect(service.model.errorMessage, isNotEmpty);
    });

    test('uninstallModel repasse à non installé', () async {
      final service = LocalAiService.instance;
      await service.markModelReady();
      expect(service.model.status, AiModelStatus.ready);

      await service.uninstallModel();
      expect(service.model.status, AiModelStatus.notInstalled);
    });

    test('disponibilité des modèles documentés', () {
      final service = LocalAiService.instance;
      final specs = service.availableModels;
      expect(specs.any((s) => s.id == 'qwen-0.6b'), isTrue);
      expect(specs.any((s) => s.id == 'gemma-3-1b'), isTrue);
      // Tailles plausibles (quantifiés) pour un modèle léger.
      expect(service.availableModels.first.sizeBytes, greaterThan(0));
    });
  });
}
