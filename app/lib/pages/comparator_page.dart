import 'package:flutter/material.dart';

import '../models/money.dart';
import '../services/price_search.dart';

class ComparatorPage extends StatefulWidget {
  final PriceSearch? search;
  const ComparatorPage({super.key, this.search});

  @override
  State<ComparatorPage> createState() => _ComparatorPageState();
}

class _ComparatorPageState extends State<ComparatorPage> {
  late final PriceSearch _search = widget.search ?? PriceSearch();
  final _query = TextEditingController();
  String _city = '';
  List<Product>? _products;
  List<PriceOffer>? _offers;
  Product? _selected;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on PriceSearchException catch (e) {
      _error = e.message;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _find() => _run(() async {
        _offers = null;
        _selected = null;
        _products = await _search.products(_query.text);
      });

  Future<void> _open(Product product) => _run(() async {
        _offers = null;
        _selected = product;
        _offers = await _search.prices(product.code);
      });

  @override
  Widget build(BuildContext context) {
    final offers =
        _offers == null ? null : PriceSearch.inCity(_offers!, _city);
    return Scaffold(
      appBar: AppBar(title: const Text('Comparateur')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
              'Prix relevés par des contributeurs (Open Prices). La couverture '
              'est partielle, surtout hors alimentation. Seul ce que tu '
              'cherches est envoyé.'),
          const SizedBox(height: 12),
          TextField(
            controller: _query,
            onSubmitted: (_) => _find(),
            decoration: InputDecoration(
              labelText: 'Produit ou code-barres',
              suffixIcon: IconButton(
                  tooltip: 'Chercher',
                  onPressed: _busy ? null : _find,
                  icon: const Icon(Icons.search)),
            ),
          ),
          TextField(
            onChanged: (v) => setState(() => _city = v),
            decoration: const InputDecoration(
                labelText: 'Ville (facultatif, jamais enregistrée)'),
          ),
          if (_busy) const LinearProgressIndicator(),
          if (_error != null)
            Padding(
                padding: const EdgeInsets.only(top: 12), child: Text(_error!)),
          if (_selected == null)
            if (_products != null) ...[
              if (_products!.isEmpty) const Text('Aucun produit trouvé.'),
              for (final p in _products!)
                ListTile(
                  title: Text(p.name),
                  subtitle: Text(
                      [p.brand, p.quantity].where((x) => x.isNotEmpty).join(' · ')),
                  onTap: () => _open(p),
                ),
            ],
          if (_selected != null) ...[
            ListTile(
              title: Text(_selected!.name),
              trailing: TextButton(
                onPressed: () => setState(() {
                  _selected = null;
                  _offers = null;
                }),
                child: const Text('Retour'),
              ),
            ),
            if (offers != null && offers.isEmpty)
              const Text('Aucun prix connu pour ce produit ici.'),
            for (final o in offers ?? const <PriceOffer>[])
              ListTile(
                title: Text(
                    '${Money.fromCents(o.cents).format(symbol: true)}${o.promo ? ' (promotion)' : ''}'),
                subtitle: Text(
                    '${o.store}${o.city.isEmpty ? '' : ', ${o.city}'} · relevé le '
                    '${o.date.day}/${o.date.month}/${o.date.year} · Open Prices'),
              ),
          ],
        ],
      ),
    );
  }
}
