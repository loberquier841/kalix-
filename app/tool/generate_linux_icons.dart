import 'dart:io';
import 'package:image/image.dart' as img;

/// Generates the Linux hicolor launcher icons from the shared KALIX icon.
void main() async {
  final inputFile = File('assets/kalix_prism.png');
  if (!await inputFile.exists()) {
    stderr.writeln('Source icon not found: ${inputFile.path}');
    exit(1);
  }

  final bytes = await inputFile.readAsBytes();
  final image = img.decodeImage(bytes);
  if (image == null) {
    stderr.writeln('Failed to decode image: ${inputFile.path}');
    exit(1);
  }

  const sizes = [16, 24, 32, 48, 64, 128, 256, 512];
  final outputDir = Directory('linux/runner/icons');
  if (!await outputDir.exists()) {
    await outputDir.create(recursive: true);
  }

  final mainIcon = File('${outputDir.path}/kalix_icon.png');
  for (final size in sizes) {
    final resized = img.copyResize(image, width: size, height: size);
    final encoded = img.encodePng(resized);

    final iconFile = File('${outputDir.path}/kalix_icon_${size}x$size.png');
    await iconFile.writeAsBytes(encoded);
    stderr.writeln('Generated ${iconFile.path}');

    final hicolorDir = Directory('linux/runner/icons/hicolor/${size}x$size/apps');
    if (!await hicolorDir.exists()) {
      await hicolorDir.create(recursive: true);
    }
    final hicolorFile = File('${hicolorDir.path}/fr.kalix.kalix.png');
    await hicolorFile.writeAsBytes(encoded);
    stderr.writeln('Generated ${hicolorFile.path}');

    if (size == 512) {
      await mainIcon.writeAsBytes(encoded);
      stderr.writeln('Generated ${mainIcon.path}');
    }
  }
}
