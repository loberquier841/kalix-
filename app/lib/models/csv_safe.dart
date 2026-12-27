/// Un tableur exécute une cellule qui commence par `=`, `+`, `-` ou `@` : un
/// libellé venu d'un virement pourrait alors lancer une formule à l'ouverture
/// de l'export. Une apostrophe la garde en texte ; l'import la retire.
final _formula = RegExp(r'^[=+@\t\r]|^-(?![0-9 ])');
final _escaped = RegExp(r"^'(?=[=+@\t\r]|-(?![0-9 ]))");

String csvSafe(String value) => _formula.hasMatch(value) ? "'$value" : value;
String csvUnsafe(String value) => value.replaceFirst(_escaped, '');
