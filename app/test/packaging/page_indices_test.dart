import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Les menus natifs et la barre du bas désignent les pages par leur rang :
/// retirer un module ne doit pas les décaler sans qu'on le voie.
void main() {
  final main = File('lib/main.dart').readAsStringSync();
  final list = main.substring(main.indexOf('final pages = <TenaNavItem>['));
  final titles = [
    for (final m in RegExp(r"title: '([^']+)'")
        .allMatches(list.substring(0, list.indexOf('\n  ];'))))
      m.group(1)!,
  ];

  test('le menu « Aller » de macOS ouvre la page annoncée', () {
    final swift = File('macos/Runner/AppDelegate.swift').readAsStringSync();
    for (final m in RegExp(r'\("([^"]+)", "[^"]", (\d+)\)').allMatches(swift)) {
      expect(titles[int.parse(m.group(2)!)], m.group(1), reason: m.group(0));
    }
    for (final m in RegExp(r'title: "([^"]+)",\s*action: #selector\(navigateToModule\(_:\)\),\s*keyEquivalent: ""\s*\)\s*\w+\.tag = (\d+)')
        .allMatches(swift)) {
      expect(titles[int.parse(m.group(2)!)], m.group(1), reason: m.group(1));
    }
    expect(titles[16], 'Paramètres');
    expect(titles[15], 'Sauvegardes');
  });

  test('la barre du bas ouvre la page annoncée', () {
    for (final m in RegExp(r"label: '(Transactions|Budget|Mon profil)',\s*pageIndex: (\d+)")
        .allMatches(main)) {
      expect(titles[int.parse(m.group(2)!)], m.group(1));
    }
  });

  test('le lancement macOS ne saute pas les menus sur une exception', () {
    final swift = File('macos/Runner/AppDelegate.swift').readAsStringSync();
    // Ces deux lignes levaient une exception au démarrage : ni menus, ni
    // Dock, ni canal avec Flutter.
    expect(
        swift.contains('super.applicationDidFinishLaunching('), isFalse);
    expect(swift.contains('submenu = NSApp.servicesMenu'), isFalse);
    // `open urls:` prend le pas sur openFile : sans elle, « Ouvrir avec » ne fait rien.
    expect(swift.contains('open urls: [URL]'), isTrue);
  });
}
