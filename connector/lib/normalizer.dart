/// Pure, side-effect-free normalization helpers for GoCardless Bank Account
/// Data payloads. No network, no persistence, no Flutter dependencies.

/// Parses a decimal amount string into integer cents without floating point.
///
/// Accepts an optional sign, decimal point or comma, and at most two decimal
/// places. Integers are treated as whole currency units (`42` -> `4200`).
/// Throws [FormatException] for malformed input or excess precision instead of
/// silently rounding money.
int parseAmountToCents(Object? value) {
  if (value is int) {
    return value * 100;
  }
  final text = value?.toString();
  if (text == null) {
    throw const FormatException('Amount is missing');
  }
  var cleaned = text.trim().replaceAll(RegExp(r'[\s\u00A0]'), '');
  if (cleaned.contains(',') && !cleaned.contains('.')) {
    cleaned = cleaned.replaceAll(',', '.');
  }
  final match = RegExp(r'^([+-]?)(\d+)(?:\.(\d+))?$').firstMatch(cleaned);
  if (match == null) {
    throw FormatException('Invalid decimal amount', text);
  }
  final fraction = match.group(3) ?? '';
  if (fraction.length > 2) {
    throw FormatException('Amount has more than two decimal places', text);
  }
  final whole = int.parse(match.group(2)!);
  final cents = fraction.isEmpty ? 0 : int.parse(fraction.padRight(2, '0'));
  final magnitude = whole * 100 + cents;
  return match.group(1) == '-' ? -magnitude : magnitude;
}

/// Deterministic, local-only dedupe fingerprint from date, amount and label.
///
/// This is a 32-bit FNV-1a style hash. It is NOT cryptographic and provides no
/// security guarantees; it only makes repeat detection stable across runs and
/// across booked/pending lists.
String transactionFingerprint({
  String? date,
  required int amount,
  required String label,
}) {
  final payload = '${date ?? ''}|$amount|$label';
  var hash = 0x811c9dc5;
  for (final unit in payload.codeUnits) {
    hash = (hash ^ unit) & 0xffffffff;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}

/// Human-readable label with the documented GoCardless field precedence.
String chooseTransactionLabel(Map<String, dynamic> transaction) {
  final unstructured = _text(transaction['remittanceInformationUnstructured']);
  if (unstructured != null) {
    return unstructured;
  }
  final array = transaction['remittanceInformationUnstructuredArray'];
  if (array is List) {
    for (final item in array) {
      final text = _text(item);
      if (text != null) {
        return text;
      }
    }
  }
  for (final key in <String>[
    'additionalInformation',
    'creditorName',
    'debtorName',
    'transactionId',
  ]) {
    final text = _text(transaction[key]);
    if (text != null) {
      return text;
    }
  }
  return '';
}

/// Normalizes one booked or pending transaction into a plain map.
Map<String, dynamic> normalizeTransaction(
  Map<String, dynamic> transaction, {
  required String bookingStatus,
}) {
  final amountObject = _asMap(transaction['transactionAmount']);
  final amount = parseAmountToCents(amountObject?['amount']);
  final label = chooseTransactionLabel(transaction);
  final bookingDate = _date(transaction['bookingDate']);
  final valueDate = _date(transaction['valueDate']);
  final transactionId = _text(transaction['transactionId']);
  final internalTransactionId = _text(transaction['internalTransactionId']);
  final fingerprint = transactionFingerprint(
    date: bookingDate ?? valueDate ?? '',
    amount: amount,
    label: label,
  );

  return <String, dynamic>{
    'id': transactionId ?? internalTransactionId ?? fingerprint,
    'transactionId': transactionId,
    'internalTransactionId': internalTransactionId,
    'amount': amount,
    'currency': _text(amountObject?['currency']),
    'bookingDate': bookingDate,
    'valueDate': valueDate,
    'label': label,
    'bookingStatus': bookingStatus,
    'fingerprint': fingerprint,
    'raw': transaction,
  };
}

/// Merges booked and pending transactions, preferring booked entries when the
/// same operation appears in both lists.
///
/// Dedupe keys, in order: transactionId, internalTransactionId, fingerprint.
List<Map<String, dynamic>> normalizeTransactions(
  Map<String, dynamic> response,
) {
  return (normalizeTransactionsWithMeta(response)['transactions']
          as List<Map<String, dynamic>>)
      .toList();
}

/// Same as [normalizeTransactions], with booked/pending/duplicate counts and
/// the last-updated timestamp from the API response.
Map<String, dynamic> normalizeTransactionsWithMeta(
  Map<String, dynamic> response,
) {
  final transactions = _asMap(response['transactions']);
  final booked = _list(transactions?['booked']);
  final pending = _list(transactions?['pending']);

  final merged = <Map<String, dynamic>>[];
  final seen = <String>{};
  var duplicates = 0;

  void add(Map<String, dynamic> raw, String status) {
    final normalized = normalizeTransaction(raw, bookingStatus: status);
    final keys = <String>{
      if (normalized['transactionId'] != null)
        'transactionId:${normalized['transactionId']}',
      if (normalized['internalTransactionId'] != null)
        'internalTransactionId:${normalized['internalTransactionId']}',
      'fingerprint:${normalized['fingerprint']}',
    };
    if (keys.any(seen.contains)) {
      duplicates++;
      return;
    }
    seen.addAll(keys);
    merged.add(normalized);
  }

  for (final item in booked) {
    final raw = _asMap(item);
    if (raw != null) {
      add(raw, 'booked');
    }
  }
  for (final item in pending) {
    final raw = _asMap(item);
    if (raw != null) {
      add(raw, 'pending');
    }
  }

  return <String, dynamic>{
    'transactions': merged,
    'bookedCount': booked.length,
    'pendingCount': pending.length,
    'duplicateCount': duplicates,
    'lastUpdated': _date(response['last_updated']),
  };
}

/// Normalizes a balances response, exposing every balance plus the selected
/// "current" balance.
///
/// Selection order: closingBooked, interimBooked, expected, closingAvailable.
Map<String, dynamic> normalizeBalances(Map<String, dynamic> response) {
  final rawBalances = _list(response['balances']);
  final byType = <String, Map<String, dynamic>>{};
  final all = <Map<String, dynamic>>[];

  for (final item in rawBalances) {
    final raw = _asMap(item);
    if (raw == null) {
      continue;
    }
    final amountObject = _asMap(raw['balanceAmount']);
    final normalized = <String, dynamic>{
      'balanceType': _text(raw['balanceType']),
      'amount': parseAmountToCents(amountObject?['amount']),
      'currency': _text(amountObject?['currency']),
      'referenceDate': _date(raw['referenceDate']),
      'raw': raw,
    };
    all.add(normalized);
    final type = normalized['balanceType'] as String?;
    if (type != null && !byType.containsKey(type)) {
      byType[type] = normalized;
    }
  }

  Map<String, dynamic>? selected;
  for (final type in <String>[
    'closingBooked',
    'interimBooked',
    'expected',
    'closingAvailable',
  ]) {
    selected = byType[type];
    if (selected != null) {
      break;
    }
  }
  selected ??= all.isEmpty ? null : all.first;

  return <String, dynamic>{
    'currency': selected?['currency'],
    'amount': selected?['amount'],
    'balanceType': selected?['balanceType'],
    'current': selected,
    'balances': all,
    'byType': byType,
  };
}

/// Normalizes an account details response (`{account: {...}}`).
Map<String, dynamic> normalizeAccountDetails(Map<String, dynamic> response) {
  final account = _asMap(response['account']) ?? _asMap(response) ??
      <String, dynamic>{};
  return <String, dynamic>{
    'id': _text(account['resourceId']) ?? _text(account['id']),
    'currency': _text(account['currency']),
    'iban': _text(account['iban']),
    'name': _text(account['name']),
    'displayName': _text(account['displayName']),
    'ownerName': _text(account['ownerName']),
    'product': _text(account['product']),
    'status': _text(account['status']),
    'raw': account,
  };
}

Map<String, dynamic>? _asMap(Object? value) {
  if (value is! Map) {
    return null;
  }
  final result = <String, dynamic>{};
  for (final entry in value.entries) {
    result[entry.key.toString()] = entry.value;
  }
  return result;
}

List<dynamic> _list(Object? value) => value is List ? value : <dynamic>[];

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
