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
}
