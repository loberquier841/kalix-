import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/premium_gate.dart';

void main() {
  test('sans palier décidé rien n’est bloqué ; le drapeau débloque', () {
    expect(PremiumFeature.values.every(PremiumGate.allows), isTrue);
    PremiumGate.paid = {PremiumFeature.styledExports};
    expect(PremiumGate.allows(PremiumFeature.styledExports), isFalse);
    expect(PremiumGate.allows(PremiumFeature.cloudSync), isTrue);
    PremiumGate.premium = true;
    expect(PremiumGate.allows(PremiumFeature.styledExports), isTrue);
    PremiumGate.paid = const {};
    PremiumGate.premium = false;
  });
}
