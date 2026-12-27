import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

enum DroppedFileKind { statement, backup, unsupported }

/// Ce que KALIX sait faire d'un fichier ouvert ou déposé dans la fenêtre.
DroppedFileKind droppedFileKind(String path) {
  final name = path.toLowerCase();
  if (name.endsWith('.tenabackup')) return DroppedFileKind.backup;
  const statements = ['.csv', '.txt', '.ofx', '.qfx', '.qif', '.xml', '.xlsx', '.json'];
  return statements.any(name.endsWith)
      ? DroppedFileKind.statement
      : DroppedFileKind.unsupported;
}

/// Demande du widget, transmise comme un fichier à ouvrir.
const String newExpenseAction = 'action:depense';

/// Fichier demandé au lancement (argument de la ligne de commande).
String? launchFile;

/// Premier argument qui ressemble à un fichier que KALIX sait ouvrir.
String? launchFileFrom(List<String> args) {
  for (final a in args) {
    if (a.startsWith('-') || droppedFileKind(a) == DroppedFileKind.unsupported) {
      continue;
    }
    if (!a.startsWith('file:')) return a;
    return Uri.tryParse(a)?.toFilePath();
  }
  return null;
}

/// Glisser-déposer d'un relevé sur la fenêtre (macOS, Windows, Linux).
class FileDropZone extends StatelessWidget {
  const FileDropZone({super.key, required this.onFile, required this.child});

  final Future<void> Function(String path) onFile;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final desktop = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.macOS ||
            defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.linux);
    if (!desktop) return child;
    return DropTarget(
      onDragDone: (details) {
        // Une page ouverte par-dessus garde la main : on n'empile rien.
        if (ModalRoute.of(context)?.isCurrent == false) return;
        if (details.files.isNotEmpty) onFile(details.files.first.path);
      },
      child: child,
    );
  }
}
