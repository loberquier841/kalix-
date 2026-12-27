import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_info.dart';
import '../legal_texts.dart';
import 'scam_help_page.dart';

/// Aide, contact et textes légaux.
class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Aide et contact')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (tenaSupportEmail.isEmpty)
            const ListTile(
              leading: Icon(Icons.mail_outline),
              title: Text('Adresse de support pas encore définie'),
              subtitle: Text('Elle sera indiquée ici avant la publication.'),
            )
          else
            ListTile(
              leading: const Icon(Icons.mail_outline),
              title: const Text(tenaSupportEmail),
              subtitle: const Text('Réponse sous quelques jours.'),
              onTap: () => launchUrl(Uri.parse('mailto:$tenaSupportEmail')),
            ),
          ListTile(
            leading: const Icon(Icons.shield_outlined),
            title: const Text(
                'KALIX ne te demandera jamais ton code, ton mot de passe, ta '
                'clé de secours ni un export de tes données.'),
            subtitle: const Text('Repérer une arnaque'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const ScamHelpPage())),
          ),
          const Divider(),
          for (final doc in legalDocuments)
            ListTile(
              leading: const Icon(Icons.description_outlined),
              title: Text(doc.title),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => LegalPage(slug: doc.slug))),
            ),
        ],
      ),
    );
  }
}

class LegalPage extends StatelessWidget {
  final String slug;
  const LegalPage({super.key, required this.slug});

  @override
  Widget build(BuildContext context) {
    final doc = legalDocuments.firstWhere((d) => d.slug == slug);
    return Scaffold(
      appBar: AppBar(title: Text(doc.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final (heading, text) in doc.parts) ...[
            Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 4),
              child: Text(heading,
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            Text(text),
          ],
        ],
      ),
    );
  }
}
