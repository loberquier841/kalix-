import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/nav_index.dart';

void main() {
  test('les raccourcis visent les pages réellement déclarées', () {
    final source = File('lib/main.dart').readAsStringSync();
    final start = source.indexOf('final pages = <TenaNavItem>[');
    final declared = RegExp(r"TenaNavItem\(\s*title: '([^']+)'")
        .allMatches(source.substring(start))
        .map((m) => m.group(1))
        .take(navTitles.length)
        .toList();
    expect(declared, navTitles);
    expect(source, contains("page: ${navIndex('Comptes')}),"));
  });
}
