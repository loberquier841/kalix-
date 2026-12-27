import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/nav_index.dart';
import 'package:kalix/services/appearance_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('un module retiré le reste après redémarrage, puis revient', () async {
    SharedPreferences.setMockInitialValues({});
    final a = AppearanceService.instance;
    await a.load();
    await a.setModuleShown('Patrimoine', false);
    await a.load();
    expect(a.isHidden('Patrimoine'), isTrue);
    await a.setModuleShown('Patrimoine', true);
    expect(a.isHidden('Patrimoine'), isFalse);
    expect(AppearanceService.optionalModules.every(navTitles.contains), isTrue);
  });

  test('l’ordre de l’accueil est gardé et complète les blocs manquants',
      () async {
    SharedPreferences.setMockInitialValues({
      'tena_appearance_home_order': ['assistant', 'inconnu'],
    });
    final a = AppearanceService.instance;
    await a.load();
    expect(a.homeOrder.first, 'assistant');
    expect(a.homeOrder.toSet(), AppearanceService.homeBlocks.keys.toSet());
    await a.moveHomeBlock(0, 2);
    await a.load();
    expect(a.homeOrder[2], 'assistant');
  });

  test('un choix explicite l’emporte sur le mode Simple', () async {
    SharedPreferences.setMockInitialValues({});
    final a = AppearanceService.instance;
    await a.load();
    await a.setSimple(true);
    expect(a.isShown('Patrimoine'), isFalse);
    await a.chooseModules({'Patrimoine', 'Entre amis'});
    expect(a.isShown('Patrimoine'), isTrue);
    expect(a.isShown('Entre amis'), isTrue);
    expect(a.isShown('Budget'), isFalse);
    await a.chooseModules(AppearanceService.optionalModules.toSet());
  });
}
