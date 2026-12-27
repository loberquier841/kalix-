import 'dart:io';

/// Notification par `notify-send` (paquet libnotify), présent sur les bureaux
/// courants. Arguments séparés : aucun interpréteur de commandes.
Future<bool> linuxNotifyAvailable() async {
  try {
    return (await Process.run('notify-send', ['--version'])).exitCode == 0;
  } on ProcessException {
    return false;
  }
}

Future<void> linuxNotify(String body) async {
  try {
    await Process.run('notify-send', ['--app-name=KALIX', '--', 'KALIX', body]);
  } on ProcessException {
    // Pas de service de notification : l'alerte reste dans l'application.
  }
}
