import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kalix/services/category_service.dart';
import 'package:kalix/services/crypto_service.dart';

class _MemoryKeyStore implements SecretKeyStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String keyBase64) async => value = keyBase64;
  @override
  Future<void> delete() async => value = null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MemoryKeyStore keyStore;

  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
  });

  setUp(() async {
    keyStore = _MemoryKeyStore();
    CryptoService.debugSetKey(null);
    CryptoService.useKeyStore(keyStore);
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  });

  group('CategoryService - liste par defaut', () {
    test('renvoie les categories par defaut quand aucune persistee', () async {
      final cats = await CategoryService.getCategories();
      expect(cats, isNotEmpty);
      expect(cats, contains('Alimentation'));
      expect(cats, contains('Salaire'));
    });
  });

  group('CategoryService - ajout', () {
    test('ajoute une nouvelle categorie', () async {
      await CategoryService.addCategory('Vetements');
      final cats = await CategoryService.getCategories();
      expect(cats, contains('Vetements'));
    });

    test('ignore le nom vide', () async {
      final before = await CategoryService.getCategories();
      await CategoryService.addCategory('   ');
      final after = await CategoryService.getCategories();
      expect(after, equals(before));
    });

    test('ignore le doublon (insensible à la casse)', () async {
      await CategoryService.addCategory('alimentation');
      final cats = await CategoryService.getCategories();
      expect(cats.where((c) => c.toLowerCase() == 'alimentation').length, 1);
    });

    test('ajoute plusieurs categories distinctes', () async {
      await CategoryService.addCategory('Categorie A');
      await CategoryService.addCategory('Categorie B');
      final cats = await CategoryService.getCategories();
      expect(cats, contains('Categorie A'));
      expect(cats, contains('Categorie B'));
    });
  });

  group('CategoryService - suppression', () {
    test('supprime une categorie existante', () async {
      await CategoryService.addCategory('A Supprimer');
      await CategoryService.deleteCategory('A Supprimer');
      final cats = await CategoryService.getCategories();
      expect(cats, isNot(contains('A Supprimer')));
    });

    test('suppression d\'une categorie absente ne plante pas', () async {
      await CategoryService.deleteCategory('Inexistante');
      final cats = await CategoryService.getCategories();
      expect(cats, isNotEmpty);
    });
  });

  group('CategoryService - renommage', () {
    test('renomme une categorie existante', () async {
      await CategoryService.addCategory('Ancien');
      await CategoryService.renameCategory('Ancien', 'Nouveau');
      final cats = await CategoryService.getCategories();
      expect(cats, contains('Nouveau'));
      expect(cats, isNot(contains('Ancien')));
    });

    test('ignore le nouveau nom vide', () async {
      await CategoryService.addCategory('A Garder');
      await CategoryService.renameCategory('A Garder', '   ');
      final cats = await CategoryService.getCategories();
      expect(cats, contains('A Garder'));
    });

    test('ignore la cible inconnue', () async {
      await CategoryService.renameCategory('Inconnue', 'Nouveau');
      final cats = await CategoryService.getCategories();
      expect(cats, isNot(contains('Nouveau')));
    });

    test('ignore le doublon de cible', () async {
      await CategoryService.addCategory('Cible');
      await CategoryService.addCategory('Existante');
      await CategoryService.renameCategory('Cible', 'Existante');
      final cats = await CategoryService.getCategories();
      expect(cats.where((c) => c.toLowerCase() == 'existante').length, 1);
    });
  });
}
