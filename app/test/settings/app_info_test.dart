import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/app_info.dart';

/// Empêche la version affichée dans « À propos » de diverger du pubspec.
void main() {
  test('les métadonnées affichées correspondent au pubspec', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(r'^version:\s*([0-9.]+)\+([0-9]+)\s*$', multiLine: true)
        .firstMatch(pubspec);

    expect(match, isNotNull, reason: 'version absente ou mal formée');
    expect(tenaAppVersion, match!.group(1));
    expect(tenaAppBuild, int.parse(match.group(2)!));
    expect(tenaVersionLabel, '${match.group(1)}+${match.group(2)}');
  });
}
