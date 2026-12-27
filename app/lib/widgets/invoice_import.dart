import '../services/system_bridge.dart';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../models/money.dart';
import '../models/transaction.dart';
import '../services/app_scope.dart';
import '../services/database_service.dart';
import '../services/document_service.dart';
import '../services/invoice_reader.dart';
import '../ui/user_error.dart';

/// Opérations qui peuvent correspondre : même montant, à dix jours près.
List<Transaction> invoiceMatches(Invoice invoice, List<Transaction> all) => [
      for (final t in all)
        if (!t.isDeleted &&
            t.type == TransactionType.expense &&
            t.amountCents.abs() == invoice.cents &&
            (invoice.date == null ||
                t.date.difference(invoice.date!).inDays.abs() <= 10))
          t
    ];

/// Choisir un PDF, lire ce qui peut l'être, puis le lier à une opération
/// existante ou en créer une. Rien n'est écrit avant validation.
Future<void> importInvoice(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final photos = SystemBridge.canReadImages;
    final file = await openFile(acceptedTypeGroups: [
      XTypeGroup(
          label: photos ? 'Facture (PDF ou photo)' : 'Facture PDF',
          extensions: [
            'pdf',
            if (photos) ...['jpg', 'jpeg', 'png', 'heic']
          ],
          uniformTypeIdentifiers: [
            'com.adobe.pdf',
            if (photos) 'public.image'
          ])
    ]);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    final invoice = file.name.toLowerCase().endsWith('.pdf')
        ? readInvoice(bytes)
        : readInvoiceText(await SystemBridge.readImage(bytes));
    final userId = AppScope.activeUserId;
    final db = DatabaseService.instance;
    final matches = invoice.cents == null
        ? <Transaction>[]
        : invoiceMatches(invoice, await db.getTransactions(userId: userId));
    if (!context.mounted) return;
    var amount = invoice.cents == null
        ? ''
        : (invoice.cents! / 100).toStringAsFixed(2);
    // '' : créer une nouvelle dépense.
    var choice = matches.isEmpty ? '' : matches.first.id;
    var date = invoice.date ?? DateTime.now();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(invoice.issuer ?? file.name),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (!invoice.readable)
                const Text('Lecture impossible : saisis le montant.'),
              TextFormField(
                initialValue: amount,
                decoration: const InputDecoration(labelText: 'Montant (€)'),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                onChanged: (v) => amount = v,
              ),
              TextButton(
                onPressed: () async {
                  final d = await showDatePicker(
                      context: ctx,
                      initialDate: date,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100));
                  if (d != null) setState(() => date = d);
                },
                child: Text('Date : ${date.day}/${date.month}/${date.year}'),
              ),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: choice,
                decoration: const InputDecoration(labelText: 'Opération'),
                items: [
                  const DropdownMenuItem(
                      value: '', child: Text('Créer une dépense')),
                  for (final t in matches)
                    DropdownMenuItem(
                        value: t.id,
                        child: Text(
                            '${t.description.isEmpty ? t.category : t.description}, '
                            '${t.date.day}/${t.date.month}, '
                            '${Money.fromCents(t.amountCents.abs()).format(symbol: true)}',
                            overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => choice = v ?? '',
              ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Annuler')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Enregistrer')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    var id = choice;
    var category = 'Factures';
    if (id.isEmpty) {
      final cents =
          ((double.tryParse(amount.replaceAll(',', '.').trim()) ?? 0) * 100)
              .round();
      if (cents <= 0) {
        messenger.showSnackBar(
            const SnackBar(content: Text('Montant manquant.')));
        return;
      }
      id = 'facture_${DateTime.now().microsecondsSinceEpoch}';
      await db.insertTransaction(
        Transaction(
          id: id,
          amountCents: cents,
          category: category,
          description: invoice.issuer ?? file.name,
          date: date,
          type: TransactionType.expense,
        ),
        userId: userId,
      );
    } else {
      category = matches.firstWhere((t) => t.id == id).category;
    }
    await DocumentService.importFile(
      transactionId: id,
      source: File(file.path),
      displayName: file.name,
      category: category,
      note: 'Facture du ${date.year}-${date.month.toString().padLeft(2, '0')}',
      userId: userId,
    );
    messenger.showSnackBar(
        const SnackBar(content: Text('Facture classée sur cet appareil.')));
  } catch (e) {
    messenger.showSnackBar(
        SnackBar(content: Text('Import impossible : ${userError(e)}')));
  }
}
