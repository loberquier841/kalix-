import 'dart:async';

import 'package:flutter/services.dart';

Timer? _clearTimer;

/// Copie une donnée sensible puis vide le presse-papiers au bout de [after],
/// sauf si autre chose y a été copié entre-temps.
Future<void> copySensitive(String text,
    {Duration after = const Duration(seconds: 45)}) async {
  await Clipboard.setData(ClipboardData(text: text));
  _clearTimer?.cancel();
  _clearTimer = Timer(after, () async {
    final current = await Clipboard.getData(Clipboard.kTextPlain);
    if (current?.text == text) {
      await Clipboard.setData(const ClipboardData(text: ''));
    }
  });
}
