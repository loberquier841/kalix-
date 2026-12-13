/// Pure, side-effect-free normalization helpers for Powens Open Finance
/// payloads. No network, no persistence, no Flutter dependencies.
///
/// Output shapes intentionally match [normalizer.dart] (the GoCardless
/// normalizer) field-for-field, so the app side (`RemoteBankConnector`,
/// `bank_provider.dart`) never needs to know which provider answered.
library;

import 'normalizer.dart' show parseAmountToCents, transactionFingerprint;

/// Normalizes one Powens account object into the same shape
/// `normalizeAccountDetails` produces for GoCardless.
Map<String, dynamic> normalizePowensAccountDetails(Map<String, dynamic> account) {
  final currency = _asMap(account['currency']);
  final type = _asMap(account['type']);
  return <String, dynamic>{
    'id': account['id']?.toString(),
    'currency': _text(currency?['id']) ?? _text(currency?['code']) ?? _text(account['currency']),
    'iban': _text(account['iban']),
    'name': _text(account['name']) ?? _text(account['original_name']),
    'displayName': _text(account['name']),
    'ownerName': _text(account['company_name']),
    'product': _text(type?['name']) ?? _text(type?['id']) ?? _text(account['usage']),
    'status': account['disabled'] == true ? 'disabled' : _text(account['error']),
    'raw': account,
  };
}

/// Normalizes a Powens account's `balance`/`coming` fields into the same
/// shape `normalizeBalances` produces for GoCardless.
///
/// Powens has no separate balances endpoint: the current and upcoming
/// (pending) balances are fields on the account object itself.
Map<String, dynamic> normalizePowensBalances(Map<String, dynamic> account) {
  final currency = _asMap(account['currency']);
  final currencyCode =
      _text(currency?['id']) ?? _text(currency?['code']) ?? _text(account['currency']);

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
  final coming = build('expected', account['coming']);
  final all = <Map<String, dynamic>>[
    if (current != null) current,
    if (coming != null) coming,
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

/// Normalizes one Powens transaction into the same shape
/// `normalizeTransaction` produces for GoCardless.
Map<String, dynamic> normalizePowensTransaction(
  Map<String, dynamic> transaction, {
  String? currency,
}) {
  final amount = parseAmountToCents(transaction['value']);
  final label = _text(transaction['wording']) ??
      _text(transaction['simplified_wording']) ??
      _text(transaction['original_wording']) ??
      '';
  final bookingDate = _date(transaction['date']);
  final valueDate = _date(transaction['vdate']);
  final id = transaction['id']?.toString();
  final fingerprint = transactionFingerprint(
    date: bookingDate ?? valueDate ?? '',
    amount: amount,
    label: label,
  );
  final coming = transaction['coming'] == true;

  return <String, dynamic>{
    'id': id ?? fingerprint,
    'transactionId': id,
    'internalTransactionId': null,
    'amount': amount,
    'currency': currency,
    'bookingDate': bookingDate,
    'valueDate': valueDate,
    'label': label,
    'bookingStatus': coming ? 'pending' : 'booked',
    'fingerprint': fingerprint,
    'raw': transaction,
  };
}

/// Normalizes a list of Powens transactions into the same shape
/// `normalizeTransactionsWithMeta` produces for GoCardless (dedupe by id,
/// then fingerprint — Powens has no separate booked/pending lists to merge,
/// so `duplicateCount` only catches a transaction returned twice by the API).
Map<String, dynamic> normalizePowensTransactionsWithMeta(
  List<Map<String, dynamic>> transactions, {
  String? currency,
}) {
  final merged = <Map<String, dynamic>>[];
  final seen = <String>{};
  var duplicates = 0;
  var bookedCount = 0;
  var pendingCount = 0;

  for (final raw in transactions) {
    final normalized = normalizePowensTransaction(raw, currency: currency);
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

Map<String, dynamic>? _asMap(Object? value) {
  if (value is! Map) {
    return null;
  }
  return value.map((key, v) => MapEntry(key.toString(), v));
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
