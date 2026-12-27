import 'package:flutter/material.dart';

import '../services/sync_journal.dart';
import '../theme/tena_theme.dart';
import '../widgets/tena_card.dart';

/// Ce qui a été échangé, quand et avec quel appareil.
class SyncJournalPage extends StatelessWidget {
  const SyncJournalPage({super.key});

  static String _date(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} à ${two(d.hour)}:${two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Journal de synchronisation')),
      body: FutureBuilder<List<SyncJournalEntry>>(
        future: SyncJournal.entries(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Le journal est illisible.'));
          }
          final entries = snapshot.data;
          if (entries == null) return const Center(child: CircularProgressIndicator());
          if (entries.isEmpty) {
            return const Center(child: Text('Aucune synchronisation pour l’instant.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(TenaSpacing.lg),
            itemCount: entries.length,
            separatorBuilder: (_, _) => const SizedBox(height: TenaSpacing.sm),
            itemBuilder: (context, i) {
              final e = entries[i];
              return TenaCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('${_date(e.at)} · ${e.deviceName}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: TenaSpacing.sm),
                    Text('Envoyé : ${SyncJournalEntry.describe(e.sent)}'),
                    Text('Reçu : ${SyncJournalEntry.describe(e.received)}'),
                    Text('Lignes modifiées ici : ${e.changed}',
                        style: TextStyle(color: TenaColors.textSecondary)),
                    if (e.conflicts > 0)
                      Text('Modifié des deux côtés : ${e.conflicts} (la plus récente est gardée)',
                          style: const TextStyle(color: TenaColors.danger)),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
