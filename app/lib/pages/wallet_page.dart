import '../models/money.dart';
import 'package:flutter/material.dart';
import '../models/wallet_card.dart';
import '../services/wallet_service.dart';
import '../theme/tena_theme.dart';
import '../widgets/tena_card.dart';

/// Espace Portefeuille KALIX — cartes de fidélité, magasins et moyens de paiement.
class WalletPage extends StatefulWidget {
  const WalletPage({super.key});

  @override
  State<WalletPage> createState() => _WalletPageState();
}

class _WalletPageState extends State<WalletPage> {
  final WalletService _walletService = WalletService.instance;
  List<WalletCard> _cards = [];
  bool _loading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final cards = await _walletService.getCards();
    if (!mounted) return;
    setState(() {
      _cards = cards;
      _loading = false;
    });
  }

  List<WalletCard> get _filteredCards {
    if (_searchQuery.trim().isEmpty) return _cards;
    final q = _searchQuery.toLowerCase().trim();
    return _cards.where((c) =>
      c.title.toLowerCase().contains(q) ||
      (c.merchant ?? '').toLowerCase().contains(q) ||
      c.identifier.toLowerCase().contains(q)
    ).toList();
  }

  Future<void> _addOrEditCard([WalletCard? existing]) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final merchantCtrl = TextEditingController(text: existing?.merchant ?? '');
    final idCtrl = TextEditingController(text: existing?.identifier ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    WalletCardKind kind = existing?.kind ?? WalletCardKind.loyalty;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text(existing == null ? 'Nouvelle carte' : 'Modifier la carte'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Titre (ex: Carte Leclerc)'),
                ),
                TextField(
                  controller: merchantCtrl,
                  decoration: const InputDecoration(labelText: 'Enseigne / Émetteur'),
                ),
                TextField(
                  controller: idCtrl,
                  decoration: const InputDecoration(labelText: 'Numéro de carte / Code client'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<WalletCardKind>(
                  value: kind,
                  decoration: const InputDecoration(labelText: 'Type de carte'),
                  items: const [
                    DropdownMenuItem(value: WalletCardKind.loyalty, child: Text('Fidélité / Magasin')),
                    DropdownMenuItem(value: WalletCardKind.transport, child: Text('Transport / Abonnement')),
                    DropdownMenuItem(value: WalletCardKind.bankCard, child: Text('Moyen de paiement (suivi)')),
                    DropdownMenuItem(value: WalletCardKind.other, child: Text('Autre')),
                  ],
                  onChanged: (val) {
                    if (val != null) setDlgState(() => kind = val);
                  },
                ),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(labelText: 'Notes (facultatif)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () {
                if (titleCtrl.text.trim().isEmpty) return;
                Navigator.of(ctx).pop(true);
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      final now = DateTime.now();
      final card = WalletCard(
        id: existing?.id ?? 'card_${now.microsecondsSinceEpoch}',
        title: titleCtrl.text.trim(),
        merchant: merchantCtrl.text.trim().isEmpty ? null : merchantCtrl.text.trim(),
        kind: kind,
        identifier: idCtrl.text.trim(),
        notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
        isFavorite: existing?.isFavorite ?? false,
        cashbackCents: existing?.cashbackCents ?? 0,
        cashbackUsedCents: existing?.cashbackUsedCents ?? 0,
      );
      await _walletService.saveCard(card);
      await _load();
    }
  }

  Future<void> _addCashback(WalletCard card, {bool used = false}) async {
    var input = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(used ? 'Cashback utilisé' : 'Cashback reçu'),
        content: TextField(
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Montant (€)'),
          onChanged: (v) => input = v,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Ajouter')),
        ],
      ),
    );
    final cents =
        ((double.tryParse(input.replaceAll(',', '.').trim()) ?? 0) * 100)
            .round();
    if (ok != true || cents <= 0) return;
    if (used && cents > card.cashbackLeftCents) return;
    await _walletService.saveCard(used
        ? card.copyWith(cashbackUsedCents: card.cashbackUsedCents + cents)
        : card.copyWith(cashbackCents: card.cashbackCents + cents));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Portefeuille KALIX'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Ajouter une carte',
            onPressed: () => _addOrEditCard(),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(TenaSpacing.lg),
        child: Column(
          children: [
            TextField(
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Rechercher une carte, magasin ou numéro...',
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: TenaRadius.md,
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (val) => setState(() => _searchQuery = val),
            ),
            const SizedBox(height: TenaSpacing.md),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _filteredCards.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.wallet_outlined, size: 64, color: TenaColors.goldMuted),
                              const SizedBox(height: 12),
                              const Text('Aucune carte enregistrée.'),
                              const SizedBox(height: 8),
                              ElevatedButton.icon(
                                icon: const Icon(Icons.add),
                                label: const Text('Ajouter ma première carte'),
                                onPressed: () => _addOrEditCard(),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          itemCount: _filteredCards.length,
                          separatorBuilder: (_, __) => const SizedBox(height: TenaSpacing.sm),
                          itemBuilder: (ctx, index) {
                            final card = _filteredCards[index];
                            return TenaCard(
                              padding: const EdgeInsets.all(TenaSpacing.md),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: TenaColors.gold.withValues(alpha: 0.15),
                                  child: Icon(
                                    card.kind == WalletCardKind.loyalty
                                        ? Icons.storefront
                                        : card.kind == WalletCardKind.bankCard
                                            ? Icons.credit_card
                                            : Icons.card_membership,
                                    color: TenaColors.gold,
                                  ),
                                ),
                                title: Text(
                                  card.title,
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (card.merchant != null) Text(card.merchant!),
                                    if (card.cashbackCents > 0)
                                      Text('Cashback : ${Money.fromCents(card.cashbackLeftCents).format(symbol: true, group: true)} disponibles, '
                                          '${Money.fromCents(card.cashbackCents).format(symbol: true, group: true)} gagnés'),
                                    if (card.identifier.isNotEmpty)
                                      Text(
                                        card.identifier,
                                        style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                                      ),
                                  ],
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: Icon(
                                        card.isFavorite ? Icons.star : Icons.star_border,
                                        color: card.isFavorite ? TenaColors.gold : null,
                                      ),
                                      onPressed: () async {
                                        await _walletService.toggleFavorite(card.id);
                                        await _load();
                                      },
                                    ),
                                    PopupMenuButton<String>(
                                      onSelected: (action) async {
                                        if (action == 'cashback') {
                                          await _addCashback(card);
                                        } else if (action == 'use') {
                                          await _addCashback(card, used: true);
                                        } else if (action == 'edit') {
                                          _addOrEditCard(card);
                                        } else if (action == 'delete') {
                                          await _walletService.deleteCard(card.id);
                                          await _load();
                                        }
                                      },
                                      itemBuilder: (_) => const [
                                        PopupMenuItem(value: 'cashback', child: Text('Noter un cashback')),
                                        PopupMenuItem(value: 'use', child: Text('Utiliser du cashback')),
                                        PopupMenuItem(value: 'edit', child: Text('Modifier')),
                                        PopupMenuItem(value: 'delete', child: Text('Supprimer')),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
