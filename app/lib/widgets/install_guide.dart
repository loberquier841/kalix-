import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Page des fichiers d'installation, gratuite (versions GitHub du projet).
final Uri downloadsPage =
    Uri.parse('https://github.com/loberquier841/kalix-/releases/latest');

/// Comment installer KALIX sur chaque appareil, sans magasin payant.
const installSteps = <(String, String)>[
  (
    'Android',
    'Télécharge le fichier .apk, ouvre-le, puis autorise « installer des '
        'applications inconnues » quand Android le demande.'
  ),
  (
    'Mac',
    'Ouvre le .dmg et glisse KALIX dans Applications. La première fois : clic '
        'droit sur KALIX puis Ouvrir (l’app n’a pas de certificat payant).'
  ),
  (
    'Windows',
    'Lance l’installateur. Si un écran bleu apparaît : « Informations '
        'complémentaires » puis « Exécuter quand même ».'
  ),
  ('Linux', 'Installe le paquet .deb (Ubuntu, Debian) ou .rpm (Fedora).'),
  (
    'iPhone et iPad',
    'Apple n’autorise pas d’installation libre et gratuite pour tout le monde. '
        'Utilise la version web dans Safari puis « Sur l’écran d’accueil ».'
  ),
];

Future<void> showInstallGuide(BuildContext context) => showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Installer KALIX ailleurs'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (name, steps) in installSteps) ...[
                Text(name,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(steps),
                const SizedBox(height: 12),
              ],
              const Text('Compare l’empreinte SHA-256 du fichier avec celle '
                  'publiée à côté avant d’installer.'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
          FilledButton(
            onPressed: () => launchUrl(downloadsPage,
                mode: LaunchMode.externalApplication),
            child: const Text('Ouvrir la page de téléchargement'),
          ),
        ],
      ),
    );
