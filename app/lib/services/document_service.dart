import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:crypto/crypto.dart' as crypto_hash;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'crypto_service.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/transaction_document.dart';
import 'app_scope.dart';
import 'database_service.dart';
import '../core/platform_info.dart';

/// Stockage local des justificatifs (images/PDF). Hors ligne, aucun serveur.
/// Fichiers copiés sous `documents_root/kalix_attachments/<userId>/...`
/// La base ne stocke que des chemins RELATIFS à cette racine + métadonnées.
/// Migration transparente depuis l'ancien dossier `tena_attachments/`.
class DocumentService {
  DocumentService._();

  @visibleForTesting
  static String? testDocumentsRoot;

  /// Dossier temporaire simulé en test (le plugin natif est absent).
  @visibleForTesting
  static String? testTemporaryDirectory;

  @visibleForTesting
  static Future<void> migratePlainAttachmentsForTest() =>
      _migratePlainAttachments(testDocumentsRoot ?? '');

  static Future<Directory> _tempDir() async {
    if (testTemporaryDirectory != null) {
      return Directory(testTemporaryDirectory!);
    }
    return getTemporaryDirectory();
  }

  static Future<String> documentsRoot() async {
    if (testDocumentsRoot != null) return testDocumentsRoot!;
    final dir = await getApplicationDocumentsDirectory();
    final root = p.join(dir.path, 'kalix_attachments');
    await Directory(root).create(recursive: true);
    // Migration de l'ancien dossier tena_attachments vers kalix_attachments
    await _migrateLegacyAttachments(dir.path);
    await _migratePlainAttachments(root);
    return root;
  }

  /// Migre l'ancien dossier tena_attachments vers kalix_attachments.
  /// Ne supprime rien, copie seulement si la destination n'existe pas.
  static Future<void> _migrateLegacyAttachments(String appDocPath) async {
    final legacyRoot = p.join(appDocPath, 'tena_attachments');
    final newRoot = p.join(appDocPath, 'kalix_attachments');
    final legacyDir = Directory(legacyRoot);
    if (!await legacyDir.exists()) return; // Rien à migrer

    try {
      // Copie récursive : ne copie que les fichiers manquants
      await for (final entity in legacyDir.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          final relPath = p.relative(entity.path, from: legacyRoot);
          final targetPath = p.join(newRoot, relPath);
          final targetFile = File(targetPath);
          if (!await targetFile.exists()) {
            await targetFile.parent.create(recursive: true);
            await entity.copy(targetPath);
          }
        }
      }
      // Ne supprime PAS l'ancien dossier - il peut être référencé ailleurs
      // ou servir de backup. L'utilisateur peut le supprimer manuellement plus tard.
    } catch (e) {
      debugPrint('Migration tena_attachments échouée: $e');
      // Continue silencieusement - l'ancien dossier reste utilisable
    }
  }

  static String _safeSegment(String input) =>
      input.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');

  /// Résout un chemin relatif, avec fallback vers l'ancien dossier tena_attachments.
  static Future<File> _resolveRelative(String relativePath) async {
    final root = await documentsRoot();
    final full = p.normalize(p.join(root, relativePath));
    final normRoot = p.normalize(root);
    if (!full.startsWith(normRoot)) {
      throw StateError('PATH_TRAVERSAL_BLOCKED');
    }
    final file = File(full);
    if (await file.exists()) return file;

    // Fallback : tente l'ancien dossier tena_attachments (production uniquement).
    if (testDocumentsRoot == null) {
      try {
        final dir = await getApplicationDocumentsDirectory();
        final legacyRoot = p.join(dir.path, 'tena_attachments');
        final legacyFull = p.normalize(p.join(legacyRoot, relativePath));
        final legacyFile = File(legacyFull);
        if (await legacyFile.exists()) return legacyFile;
      } catch (_) {
        // Environnement de test sans plugin natif : on ignore le fallback.
      }
    }

    // Fichier introuvable dans les deux emplacements
    return file; // Retourne le chemin "normal" pour cohérence d'erreur
  }

  static String _mimeFromName(String name) {
    final n = name.toLowerCase();
    if (n.endsWith('.pdf')) return 'application/pdf';
    if (n.endsWith('.png')) return 'image/png';
    if (n.endsWith('.jpg') || n.endsWith('.jpeg')) return 'image/jpeg';
    if (n.endsWith('.webp')) return 'image/webp';
    if (n.endsWith('.heic')) return 'image/heic';
    return 'application/octet-stream';
  }

  static Future<TransactionDocument> importFile({
    required String transactionId,
    required File source,
    String? displayName,
    String? category,
    String? note,
    String? userId,
    bool deleteSourceIfTemporary = false,
  }) async {
    userId ??= AppScope.activeUserId;
    if (!await source.exists()) {
      throw StateError('SOURCE_FILE_MISSING');
    }
    final bytes = await source.readAsBytes();
    final now = DateTime.now().toUtc().toIso8601String();
    final id = 'doc_${DateTime.now().microsecondsSinceEpoch}_${bytes.length}';
    final rawName = displayName ?? p.basename(source.path);
    final safeName = _safeSegment(rawName);
    final rel = p.join(userId, transactionId, '${id}_$safeName');
    final target = await _resolveRelative(rel);
    await target.parent.create(recursive: true);
    // Chiffré au repos : ouvert hors de l'app, le fichier est illisible.
    await target.writeAsBytes(await CryptoService.encryptBytes(bytes),
        flush: true);
    // Le ticket scanné est une copie temporaire : on l'efface après l'import,
    // mais jamais un fichier que la personne a choisi elle-même sur le disque.
    if (deleteSourceIfTemporary) await _deleteIfTemporary(source);
    final sha = crypto_hash.sha256.convert(bytes).toString();
    final doc = TransactionDocument(
      id: id,
      transactionId: transactionId,
      fileName: rawName,
      relativePath: rel.replaceAll('\\', '/'),
      mimeType: _mimeFromName(rawName),
      sizeBytes: bytes.length,
      category: category,
      createdAt: now,
      updatedAt: now,
      note: note,
      sha256: sha,
    );
    await DatabaseService.instance.insertDocument(doc, userId: userId);
    return doc;
  }

  /// Supprime [source] seulement si elle vit dans un dossier temporaire du
  /// système (cache de l'outil de scan/sélection), jamais ailleurs.
  static Future<void> _deleteIfTemporary(File source) async {
    try {
      final temp = await _tempDir();
      final cacheDirs = <String>[p.normalize(temp.path)];
      try {
        final support = await getApplicationSupportDirectory();
        cacheDirs.add(p.normalize(support.path));
      } catch (_) {}
      final path = p.normalize(source.path);
      final inTemp = cacheDirs.any((d) => path.startsWith('$d${p.separator}'));
      if (inTemp && await source.exists()) await source.delete();
    } catch (_) {
      // Ne jamais faire échouer un import pour un ménage de fichier.
    }
  }

  /// Contenu en clair d'un justificatif (déchiffré en mémoire).
  static Future<Uint8List?> readBytes(TransactionDocument doc) async {
    final f = await resolveFile(doc);
    if (f == null) return null;
    try {
      return await CryptoService.decryptBytes(await f.readAsBytes());
    } catch (_) {
      return null;
    }
  }

  /// Écrit une copie en clair dans un dossier temporaire, pour qu'une
  /// application externe puisse l'ouvrir. Les copies précédentes sont effacées
  /// à chaque appel pour ne pas laisser traîner de clair.
  static Future<File?> materializeForOpening(TransactionDocument doc) async {
    final bytes = await readBytes(doc);
    if (bytes == null) return null;
    final temp = await _tempDir();
    final dir = Directory(p.join(temp.path, 'kalix_open'));
    if (await dir.exists()) {
      try { await dir.delete(recursive: true); } catch (_) {}
    }
    await dir.create(recursive: true);
    final out = File(p.join(dir.path, _safeSegment(doc.fileName)));
    await out.writeAsBytes(bytes, flush: true);
    return out;
  }

  /// Chiffre sur place les justificatifs encore en clair (migration douce).
  /// N'écrit que des fichiers déjà présents, ne supprime jamais de données.
  static Future<void> _migratePlainAttachments(String root) async {
    try {
      final dir = Directory(root);
      if (!await dir.exists()) return;
      await for (final e in dir.list(recursive: true, followLinks: false)) {
        if (e is! File) continue;
        try {
          final bytes = await e.readAsBytes();
          if (CryptoService.isEncryptedBytes(bytes)) continue;
          final enc = await CryptoService.encryptBytes(bytes);
          final tmp = File('${e.path}.enc');
          await tmp.writeAsBytes(enc, flush: true);
          await tmp.rename(e.path);
        } catch (_) {
          // Un fichier illisible ne bloque pas les autres.
        }
      }
    } catch (_) {}
  }

  static Future<List<TransactionDocument>> listForTransaction(
      String transactionId,
      {String? userId,
      bool includeDeleted = false}) {
    userId ??= AppScope.activeUserId;
    return DatabaseService.instance.getDocumentsForTransaction(transactionId,
        userId: userId, includeDeleted: includeDeleted);
  }

  static Future<File?> resolveFile(TransactionDocument doc) async {
    try {
      final f = await _resolveRelative(doc.relativePath);
      if (await f.exists()) return f;
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> fileExists(TransactionDocument doc) async =>
      (await resolveFile(doc)) != null;

  /// Ouvre le justificatif avec l'application par défaut du système.
  ///
  /// Windows passe par `ShellExecute` (application associée au type), macOS et
  /// Linux par l'ouvreur natif. Retourne `false` si le fichier manque ou si le
  /// système refuse l'ouverture : l'appelant doit alors afficher l'erreur, sans
  /// prétendre que le document s'est ouvert.
  static Future<bool> openExternal(TransactionDocument doc) async {
    final file = await materializeForOpening(doc);
    if (file == null) return false;
    try {
      return await launchUrl(
        Uri.file(file.path),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }

  /// Affiche le fichier dans l'explorateur natif (Windows/macOS/Linux).
  static Future<bool> revealInFolder(TransactionDocument doc) async {
    final file = await resolveFile(doc);
    if (file == null) return false;
    try {
      if (PlatformInfo.isWindows) {
        await Process.run('explorer.exe', ['/select,', file.path]);
        return true;
      }
      if (PlatformInfo.isMacOS) {
        await Process.run('open', ['-R', file.path]);
        return true;
      }
      if (PlatformInfo.isLinux) {
        await Process.run('xdg-open', [p.dirname(file.path)]);
        return true;
      }
    } catch (_) {
      // Aucun ouvreur disponible : l'interface doit rester honnête.
    }
    return false;
  }

  static Future<void> updateMetadata(TransactionDocument doc,
      {String? userId}) async {
    userId ??= AppScope.activeUserId;
    final now = DateTime.now().toUtc().toIso8601String();
    await DatabaseService.instance.updateDocument(doc.copyWith(updatedAt: now),
        userId: userId);
  }

  /// Suppression contrôlée: soft-delete en base; fichier conservé sauf [deleteFile].
  static Future<void> deleteDocument(String id,
      {String? userId, bool deleteFile = false}) async {
    userId ??= AppScope.activeUserId;
    if (deleteFile) {
      final doc = await DatabaseService.instance.getDocumentById(id, userId: userId);
      if (doc != null) {
        final f = await resolveFile(doc);
        if (f != null && await f.exists()) {
          try { await f.delete(); } catch (_) {}
        }
      }
    }
    await DatabaseService.instance.deleteDocument(id, userId: userId);
  }

  static Future<void> restoreDocument(String id,
      {String? userId}) =>
      DatabaseService.instance.restoreDocument(id, userId: userId ?? AppScope.activeUserId);

  /// Pour backup: métadonnées + contenu base64 (si fichier présent).
  static Future<List<Map<String, dynamic>>> exportForBackup(
      {String? userId}) async {
    userId ??= AppScope.activeUserId;
    final docs = await DatabaseService.instance.getAllDocuments(userId: userId);
    final out = <Map<String, dynamic>>[];
    for (final d in docs) {
      final json = d.toJson();
      final f = await resolveFile(d);
      if (f != null && await f.exists()) {
        try {
          json['contentBase64'] =
              base64Encode(await CryptoService.decryptBytes(await f.readAsBytes()));
        } catch (_) {
          json['contentMissing'] = true;
        }
      } else {
        json['contentMissing'] = true;
      }
      out.add(json);
    }
    return out;
  }

  static Future<int> importFromBackup(List<dynamic> items,
      {String? userId}) async {
    userId ??= AppScope.activeUserId;
    var n = 0;
    for (final raw in items) {
      if (raw is! Map) continue;
      try {
        final m = Map<String, dynamic>.from(raw);
        final b64 = m['contentBase64'] as String?;
        final doc = TransactionDocument.fromJson(m);
        await DatabaseService.instance.upsertDocument(doc, userId: userId);
        if (b64 != null && b64.isNotEmpty) {
          final target = await _resolveRelative(doc.relativePath);
          await target.parent.create(recursive: true);
          await target.writeAsBytes(
              await CryptoService.encryptBytes(base64Decode(b64)),
              flush: true);
        }
        n++;
      } catch (_) {
        // élément ignoré, pas de perte silencieuse globale (rapport backup)
      }
    }
    return n;
  }
}