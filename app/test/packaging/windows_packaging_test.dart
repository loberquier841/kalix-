import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:xml/xml.dart';

/// Vérifie que les artefacts de packaging Windows restent cohérents avec le
/// projet. Aucun binaire Windows n'est compilé ici : le test contrôle
/// uniquement les fichiers de configuration et l'absence de promesses
/// trompeuses dans la documentation.
void main() {
  final repoRoot = Directory.current.parent;
  final installer = Directory('${repoRoot.path}/installer/windows');
  final pubspec = File('pubspec.yaml').readAsStringSync();

  String pubspecVersion() {
    final match = RegExp(r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+',
            multiLine: true)
        .firstMatch(pubspec);
    expect(match, isNotNull);
    return match!.group(1)!;
  }

  test('les fichiers de packaging Windows existent', () {
    expect(File('${installer.path}/tena_budget.iss').existsSync(), isTrue);
    expect(File('${installer.path}/build_windows.ps1').existsSync(), isTrue);
    expect(File('${installer.path}/msix/AppxManifest.xml').existsSync(), isTrue);
    expect(
      File('${installer.path}/msix/Assets/Square150x150Logo.png').existsSync(),
      isTrue,
    );
    expect(
      File('${installer.path}/msix/Assets/Square44x44Logo.png').existsSync(),
      isTrue,
    );
  });

  test('la version de l’installeur suit le pubspec', () {
    final iss = File('${installer.path}/tena_budget.iss').readAsStringSync();
    final match =
        RegExp(r'#define MyAppVersion "([^"]+)"').firstMatch(iss);

    expect(match, isNotNull);
    expect(match!.group(1), pubspecVersion());
  });

  test('le manifeste MSIX cible l’exécutable Flutter', () {
    final document = XmlDocument.parse(
      File('${installer.path}/msix/AppxManifest.xml').readAsStringSync(),
    );

    final identity = document.findAllElements('Identity').single;
    expect(identity.getAttribute('ProcessorArchitecture'), 'x64');
    expect(identity.getAttribute('Version'), '1.0.0.0');

    final application = document.findAllElements('Application').single;
    expect(application.getAttribute('Executable'), 'tena_budget.exe');
    expect(
      application.getAttribute('EntryPoint'),
      'Windows.FullTrustApplication',
    );
    final capabilities = document.descendants
        .whereType<XmlElement>()
        .where((element) => element.name.local == 'Capability');
    expect(
      capabilities.any(
        (element) => element.getAttribute('Name') == 'runFullTrust',
      ),
      isTrue,
    );
  });

  test('les métadonnées de l’exécutable sont renseignées', () {
    final runnerRc = File(
      'windows/runner/Runner.rc',
    ).readAsStringSync();

    expect(runnerRc, contains('VALUE "ProductName", "KALIX"'));
    expect(
      runnerRc,
      contains('VALUE "FileDescription", "KALIX — Gestion financière personnelle"'),
    );
  });

  test('la documentation ne promet pas d’installeur préconstruit', () {
    final install = File(
      '${repoRoot.path}/docs/INSTALL_WINDOWS.md',
    ).readAsStringSync();
    final build = File(
      '${repoRoot.path}/docs/WINDOWS_BUILD.md',
    ).readAsStringSync();

    expect(install, contains('aucun binaire'));
    expect(build, contains('doit être produit sur une machine Windows'));
    expect(build, contains('n\'est pas signé'));
  });

  test('le runner gère le plein écran et une taille minimale', () {
    final source = File(
      'windows/runner/win32_window.cpp',
    ).readAsStringSync();

    expect(source, contains('WM_GETMINMAXINFO'));
    expect(source, contains('VK_F11'));
    expect(source, contains('ToggleFullscreen'));
  });
}
