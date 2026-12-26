import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/security_service.dart';

void main() {
  group('SecurityService.isValidPin', () {
    test('accepte 4 à 8 chiffres', () {
      expect(SecurityService.isValidPin('1234'), isTrue);
      expect(SecurityService.isValidPin('12345678'), isTrue);
    });

    test('refuse les PIN trop courts, trop longs ou non numériques', () {
      expect(SecurityService.isValidPin('123'), isFalse);
      expect(SecurityService.isValidPin('123456789'), isFalse);
      expect(SecurityService.isValidPin('12a4'), isFalse);
      expect(SecurityService.isValidPin(''), isFalse);
    });
  });

  group('SecurityService hashPin', () {
    test('ne contient jamais le PIN en clair', () {
      final hash = SecurityService.hashPin('4821');

      expect(hash.contains('4821'), isFalse);
      expect(hash.startsWith('v2\$'), isTrue);
      expect(hash.split(r'$'), hasLength(4));
    });

    test('deux hachages du même PIN utilisent des sels différents', () {
      final first = SecurityService.hashPin('4821');
      final second = SecurityService.hashPin('4821');

      expect(first, isNot(second));
    });

    test('le même sel produit le même condensat', () {
      final first = SecurityService.hashPin('4821', salt: 'sel-fixe');
      final second = SecurityService.hashPin('4821', salt: 'sel-fixe');

      expect(first, second);
    });

    test('vérifie le bon PIN et refuse un mauvais PIN', () {
      final hash = SecurityService.hashPin('4821');

      expect(SecurityService.verifyPinHash('4821', hash), isTrue);
      expect(SecurityService.verifyPinHash('4822', hash), isFalse);
      expect(SecurityService.verifyPinHash('', hash), isFalse);
    });

    test('refuse un condensat mal formé ou d’une autre version', () {
      expect(SecurityService.verifyPinHash('4821', ''), isFalse);
      expect(SecurityService.verifyPinHash('4821', 'v1\$sel'), isFalse);
      expect(SecurityService.verifyPinHash('4821', 'v2\$sel\$hash'), isFalse);
    });
  });

  group('SecurityService Argon2id', () {
    test('PIN et mot de passe : v3, vérifiés, marqués différemment', () async {
      final pin = await SecurityService.hashSecret('4821');
      final password = await SecurityService.hashSecret('Motdepasse42');
      expect(pin, startsWith(r'v3$'));
      expect(password, startsWith(r'v3pw$'));
      expect(await SecurityService.verifySecret('4821', pin), isTrue);
      expect(await SecurityService.verifySecret('4822', pin), isFalse);
      expect(
          await SecurityService.verifySecret('Motdepasse42', password), isTrue);
    });

    test('un ancien condensat v2 reste lisible ; paramètres fous refusés',
        () async {
      final old = SecurityService.hashPin('4821', iterations: 1000);
      expect(await SecurityService.verifySecret('4821', old), isTrue);
      expect(
          await SecurityService.verifySecret(
              '4821', r'v3$99999999$2$sel$abc'),
          isFalse);
    });

    test('le mot de passe exige longueur, casse et chiffre', () {
      expect(SecurityService.isValidPassword('Motdepasse42'), isTrue);
      expect(SecurityService.isValidPassword('motdepasse42'), isFalse);
      expect(SecurityService.isValidPassword('Court4'), isFalse);
    });
  });
}
