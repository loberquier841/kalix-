/// Pure, side-effect-free normalization helpers for Bridge API
/// (bridgeapi.io) payloads. No network, no persistence, no Flutter
/// dependencies.
///
/// Output shapes intentionally match [normalizer.dart] (the GoCardless
/// normalizer) field-for-field, so the app side (`RemoteBankConnector`,
/// `bank_provider.dart`) never needs to know which provider answered.
library;

import 'normalizer.dart' show parseAmountToCents, transactionFingerprint;

/// Normalizes one Bridge account object into the same shape
/// `normalizeAccountDetails` produces for GoCardless.
Map<String, dynamic> normalizeBridgeAccountDetails(Map<String, dynamic> account) {
  return <String, dynamic>{
    'id': account['id']?.toString(),
    'currency': _text(account['currency_code']),
    'iban': _text(account['iban']),
    'name': _text(account['name']),
    'displayName': _text(account['name']),
    'ownerName': null,
    'product': _text(account['type']),
    'status': account['data_access'] == 'disabled' ? 'disabled' : _text(account['last_refresh_status']),
    'raw': account,
  };
}

/// Normalizes a Bridge account's `balance`/`instant_balance` fields into the
/// same shape `normalizeBalances` produces for GoCardless.
///
/// Bridge has no separate balances endpoint: balances are fields on the
/// account object itself.
Map<String, dynamic> normalizeBridgeBalances(Map<String, dynamic> account) {
  final currencyCode = _text(account['currency_code']);

  Map<String, dynamic>? build(String balanceType, Object? rawAmount) {
    if (rawAmount == null) {
      return null;
    }
    return <String, dynamic>{
      'balanceType': balanceType,
      'amount': parseAmountToCents(rawAmount),
      'currency': currencyCode,
      'referenceDate': null,
      'raw': account,
    };
  }

  final current = build('interimBooked', account['balance']);
  final instant = build('interimAvailable', account['instant_balance']);
  final all = <Map<String, dynamic>>[
    if (current != null) current,
    if (instant != null) instant,
  ];
  final byType = <String, Map<String, dynamic>>{
    for (final entry in all) entry['balanceType'] as String: entry,
  };

  final selected = current ?? (all.isEmpty ? null : all.first);
  return <String, dynamic>{
    'currency': selected?['currency'],
    'amount': selected?['amount'],
    'balanceType': selected?['balanceType'],
    'current': selected,
    'balances': all,
    'byType': byType,
  };
}

/// Normalizes one Bridge transaction into the same shape
/// `normalizeTransaction` produces for GoCardless.
Map<String, dynamic> normalizeBridgeTransaction(Map<String, dynamic> transaction) {
  final amount = parseAmountToCents(transaction['amount']);
  final label = _text(transaction['clean_description']) ??
      _text(transaction['provider_description']) ??
      '';
  final bookingDate = _date(transaction['booking_date']) ?? _date(transaction['date']);
  final valueDate = _date(transaction['value_date']);
  final id = transaction['id']?.toString();
  final fingerprint = transactionFingerprint(
    date: bookingDate ?? valueDate ?? '',
    amount: amount,
    label: label,
  );
  final future = transaction['future'] == true;

  return <String, dynamic>{
    'id': id ?? fingerprint,
    'transactionId': id,
    'internalTransactionId': null,
    'amount': amount,
    'currency': _text(transaction['currency_code']),
    'bookingDate': bookingDate,
    'valueDate': valueDate,
    'label': label,
    'bookingStatus': future ? 'pending' : 'booked',
    'fingerprint': fingerprint,
    'raw': transaction,
  };
}

/// Normalizes a list of Bridge transactions into the same shape
/// `normalizeTransactionsWithMeta` produces for GoCardless. Bridge marks a
/// soft-deleted transaction with `deleted: true` (e.g. the sandbox's
/// "deleted" test scenario); those are dropped here rather than surfaced,
/// matching how a reconciled app never shows a bank-side retraction as a
/// live transaction.
Map<String, dynamic> normalizeBridgeTransactionsWithMeta(
  List<Map<String, dynamic>> transactions,
) {
  final merged = <Map<String, dynamic>>[];
  final seen = <String>{};
  var duplicates = 0;
  var bookedCount = 0;
  var pendingCount = 0;

  for (final raw in transactions) {
    if (raw['deleted'] == true) {
      continue;
    }
    final normalized = normalizeBridgeTransaction(raw);
    final keys = <String>{
      if (normalized['transactionId'] != null) 'transactionId:${normalized['transactionId']}',
      'fingerprint:${normalized['fingerprint']}',
    };
    if (keys.any(seen.contains)) {
      duplicates++;
      continue;
    }
    seen.addAll(keys);
    merged.add(normalized);
    if (normalized['bookingStatus'] == 'pending') {
      pendingCount++;
    } else {
      bookedCount++;
    }
  }

  return <String, dynamic>{
    'transactions': merged,
    'bookedCount': bookedCount,
    'pendingCount': pendingCount,
    'duplicateCount': duplicates,
    'lastUpdated': null,
  };
}

String? _text(Object? value) {
  if (value is String) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
  return null;
}

String? _date(Object? value) {
  final text = _text(value);
  if (text == null) {
    return null;
  }
  return DateTime.tryParse(text)?.toIso8601String();
}
