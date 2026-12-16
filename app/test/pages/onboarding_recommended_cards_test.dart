import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/pages/onboarding_page.dart';

void main() {
  test('épargner met les objectifs en avant, sans prévisions ni alertes', () {
    expect(OnboardingPage.recommendedCards({'save'}),
        {'recent-transactions', 'goals'});
  });

  test('anticiper les dépenses affiche prévisions et alertes', () {
    expect(OnboardingPage.recommendedCards({'prepare-expenses'}),
        {'recent-transactions', 'forecast', 'alerts'});
  });

  test('plusieurs objectifs cumulent leurs cartes sans doublon', () {
    expect(
        OnboardingPage.recommendedCards({'understand-money', 'control-spending', 'save'}),
        {'recent-transactions', 'spending', 'alerts', 'goals'});
  });

  test('un objectif inconnu garde au moins les dernières transactions', () {
    expect(OnboardingPage.recommendedCards({'inconnu'}), {'recent-transactions'});
  });
}
