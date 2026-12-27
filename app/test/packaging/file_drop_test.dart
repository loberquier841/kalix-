import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/widgets/file_drop_zone.dart';

void main() {
  test('les relevés, les sauvegardes et le reste sont distingués', () {
    expect(droppedFileKind('/x/releve.CSV'), DroppedFileKind.statement);
    expect(droppedFileKind('/x/releve.ofx'), DroppedFileKind.statement);
    expect(droppedFileKind('/x/a.tenabackup'), DroppedFileKind.backup);
    expect(droppedFileKind('/x/photo.png'), DroppedFileKind.unsupported);
  });

  test('le fichier passé au lancement est reconnu', () {
    expect(launchFileFrom(['--x', '/tmp/releve.csv']), '/tmp/releve.csv');
    expect(launchFileFrom(['file:///tmp/mon%20releve.ofx']), '/tmp/mon releve.ofx');
    expect(launchFileFrom(['/tmp/photo.png']), isNull);
    expect(launchFileFrom(const []), isNull);
  });
}
