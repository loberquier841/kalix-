import 'dart:async';

import 'package:flutter/material.dart';

import '../models/money.dart';
import '../services/coin_service.dart';
import '../services/privacy_service.dart';

class CoinsPage extends StatefulWidget {
  const CoinsPage({super.key});

  @override
  State<CoinsPage> createState() => _CoinsPageState();
}

class _CoinsPageState extends State<CoinsPage> {
  List<Coin> _coins = [];
  Map<String, CoinPrice> _prices = {};
  bool _loading = true;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    var coins = <Coin>[];
    try {
      coins = await CoinService.load();
    } catch (_) {}
    final prices = await CoinService.cached();
    if (!mounted) return;
    setState(() {
      _coins = coins;
      _prices = prices;
      _loading = false;
    });
    await _refresh();
  }

  Future<void> _refresh() async {
    final prices = await CoinService.prices(_coins.map((c) => c.id));
    if (mounted) setState(() => _prices = prices);
  }

  Future<void> _store(List<Coin> coins) async {
    await CoinService.save(coins);
    if (!mounted) return;
    setState(() => _coins = coins);
    await _refresh();
  }

  String _euros(int cents) => PrivacyService.mask(
      Money.fromCents(cents).format(symbol: true, group: true));

  Future<void> _edit(Coin coin) async {
    var quantity = coin.quantity == 0 ? '' : '${coin.quantity}';
    var cost = coin.costCents == 0
        ? ''
        : (coin.costCents / 100).toStringAsFixed(2);
    const decimal = TextInputType.numberWithOptions(decimal: true);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${coin.name} (${coin.symbol})'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextFormField(
              initialValue: quantity,
              autofocus: true,
              keyboardType: decimal,
              decoration: const InputDecoration(labelText: 'Quantité détenue'),
              onChanged: (v) => quantity = v),
          TextFormField(
              initialValue: cost,
              keyboardType: decimal,
              decoration: const InputDecoration(
                  labelText: 'Payé au total (€), facultatif'),
              onChanged: (v) => cost = v),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Enregistrer')),
        ],
      ),
    );
    double? number(String s) =>
        double.tryParse(s.replaceAll(',', '.').replaceAll(' ', ''));
    final q = number(quantity);
    if (ok != true || q == null || q <= 0) return;
    final next = Coin(coin.id, coin.name, coin.symbol, q,
        costCents: ((number(cost) ?? 0) * 100).round());
    await _store([
      for (final c in _coins)
        if (c.id != coin.id) c,
      next
    ]);
  }

  Future<void> _add() async {
    final coin = await showDialog<Coin>(
        context: context, builder: (_) => const _CoinSearch());
    if (coin == null) return;
    await _edit(_coins.where((c) => c.id == coin.id).firstOrNull ?? coin);
  }

  @override
  Widget build(BuildContext context) {
    final total = CoinService.valueCents(_coins, _prices);
    final known = _coins.where((c) => c.costCents > 0).toList();
    final gain = CoinService.valueCents(known, _prices) -
        known.fold<int>(0, (sum, c) => sum + c.costCents);
    final oldest = _coins
        .map((c) => _prices[c.id]?.at)
        .whereType<DateTime>()
        .fold<DateTime?>(
            null, (a, b) => a == null || b.isBefore(a) ? b : a);
    String two(int n) => n.toString().padLeft(2, '0');
    return Scaffold(
      appBar: AppBar(title: const Text('Crypto'), actions: [
        IconButton(
            tooltip: 'Actualiser',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh)),
      ]),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: _add,
          icon: const Icon(Icons.add),
          label: const Text('Ajouter')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Valeur estimée'),
                          Text(_euros(total),
                              style:
                                  Theme.of(context).textTheme.headlineSmall),
                          if (known.isNotEmpty)
                            Text('${gain >= 0 ? 'Plus' : 'Moins'}-value : '
                                '${_euros(gain.abs())}'),
                          if (oldest != null)
                            Text('Cours CoinGecko du ${two(oldest.day)}/'
                                '${two(oldest.month)} à ${two(oldest.hour)}:'
                                '${two(oldest.minute)}'),
                        ]),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                      'Suivi seulement. Les cryptomonnaies sont très '
                      'volatiles ; KALIX ne donne aucun conseil et ne demande '
                      'jamais de clé ni de phrase secrète.'),
                ),
                for (final c in _coins)
                  ListTile(
                    title: Text('${c.name} (${c.symbol})'),
                    subtitle: Text(_prices[c.id] == null
                        ? '${c.quantity}, cours inconnu'
                        : '${c.quantity} × ${_prices[c.id]!.eur} €, '
                            '${_prices[c.id]!.change24h >= 0 ? '+' : ''}'
                            '${_prices[c.id]!.change24h.toStringAsFixed(1)} % sur 24 h'),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(_euros(CoinService.valueCents([c], _prices))),
                      IconButton(
                        tooltip: 'Supprimer',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _store([
                          for (final x in _coins)
                            if (x.id != c.id) x
                        ]),
                      ),
                    ]),
                    onTap: () => _edit(c),
                  ),
              ],
            ),
    );
  }
}

class _CoinSearch extends StatefulWidget {
  const _CoinSearch();

  @override
  State<_CoinSearch> createState() => _CoinSearchState();
}

class _CoinSearchState extends State<_CoinSearch> {
  List<Coin> _found = const [];
  String? _message;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _search(String query) {
    _debounce?.cancel();
    if (query.trim().length < 2) return;
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      final found = await CoinService.search(query.trim());
      if (!mounted) return;
      setState(() {
        _found = found ?? const [];
        _message = found == null
            ? 'Service de cours injoignable.'
            : found.isEmpty
                ? 'Aucun résultat.'
                : null;
      });
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Chercher une cryptomonnaie'),
        content: SizedBox(
          width: 360,
          height: 360,
          child: Column(children: [
            TextField(
                autofocus: true,
                onChanged: _search,
                decoration:
                    const InputDecoration(labelText: 'Bitcoin, ETH…')),
            if (_message != null) Text(_message!),
            Expanded(
              child: ListView(children: [
                for (final c in _found)
                  ListTile(
                    title: Text(c.name),
                    subtitle: Text(c.symbol),
                    onTap: () => Navigator.pop(context, c),
                  ),
              ]),
            ),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler')),
        ],
      );
}
