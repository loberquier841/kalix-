/// Phrase lisible pour une erreur : jamais de nom de classe ni de trace.
String userError(Object? error) {
  final raw = '$error';
  if (raw.contains('SqliteException') || raw.contains('DatabaseException')) {
    return 'la base de données n’a pas répondu.';
  }
  if (raw.contains('FileSystemException') ||
      raw.contains('PathNotFoundException') ||
      raw.contains('PathAccessException')) {
    return 'le fichier est introuvable ou protégé.';
  }
  if (raw.contains('SocketException') ||
      raw.contains('ClientException') ||
      raw.contains('TimeoutException')) {
    return 'pas de connexion au serveur.';
  }
  if (raw.contains('PlatformException') ||
      raw.contains('MissingPluginException')) {
    return 'cet appareil a refusé l’opération.';
  }
  // « Exception: message », « FormatException: message », « Bad state: … »
  final text = raw
      .replaceFirst(RegExp(r'^(\w*(Exception|Error)|Bad state)\s*:\s*'), '')
      .trim();
  return text.isEmpty || text.startsWith('Instance of')
      ? 'erreur inattendue.'
      : text;
}
