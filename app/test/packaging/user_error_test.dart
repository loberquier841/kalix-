import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/ui/user_error.dart';

void main() {
  test('une erreur technique devient une phrase lisible', () {
    expect(userError(const FileSystemException('x', '/tmp/a')),
        'le fichier est introuvable ou protégé.');
    expect(userError(Exception('Code trop court.')), 'Code trop court.');
    expect(userError(const FormatException('Date illisible')), 'Date illisible');
    expect(userError(Object()), 'erreur inattendue.');
  });
}
