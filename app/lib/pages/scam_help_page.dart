import 'package:flutter/material.dart';

import '../theme/tena_theme.dart';

/// Aide statique contre les arnaques. Ne demande et n'envoie rien.
class ScamHelpPage extends StatelessWidget {
  const ScamHelpPage({super.key});

  static const _examples = [
    (
      'Faux support KALIX',
      '« Votre compte est bloqué, envoyez-nous votre code PIN ou un export '
          'pour le débloquer. » KALIX ne peut pas bloquer votre app et n’a '
          'besoin ni de l’un ni de l’autre.'
    ),
    (
      'Faux conseiller bancaire',
      '« Une fraude est en cours, confirmez-la avec le code reçu par SMS. » '
          'Raccrochez et rappelez votre banque au numéro écrit sur votre carte.'
    ),
    (
      'Faux email de sécurité',
      'Un lien qui imite KALIX ou votre banque et demande un mot de passe. '
          'N’ouvrez pas le lien.'
    ),
    (
      'Prise en main à distance',
      'Quelqu’un vous demande d’installer un logiciel pour « vous aider » et '
          'voit votre écran. Refusez.'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Attention aux arnaques')),
      body: ListView(
        padding: const EdgeInsets.all(TenaSpacing.lg),
        children: [
          const Text(
            'KALIX ne vous demandera JAMAIS votre code PIN, votre mot de '
            'passe, votre code de secours ou un export de vos données, ni par '
            'téléphone, ni par SMS, ni par email. Toute demande de ce type est '
            'une arnaque.',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: TenaSpacing.lg),
          for (final (title, text) in _examples)
            Card(
              child: ListTile(
                leading: const Icon(Icons.warning_amber_rounded,
                    color: TenaColors.gold),
                title: Text(title),
                subtitle: Text(text),
              ),
            ),
        ],
      ),
    );
  }
}
