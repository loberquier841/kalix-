import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// KALIX est réservé aux 16 ans et plus. C'est une déclaration : l'application
/// ne peut pas vérifier l'âge réel, et ne demande aucune date de naissance.
class AgeGate extends StatefulWidget {
  static const minimumAge = 16;
  static const _key = 'kalix_age16_confirmed';

  final Widget child;
  const AgeGate({super.key, required this.child});

  @override
  State<AgeGate> createState() => _AgeGateState();
}

class _AgeGateState extends State<AgeGate> {
  bool? _confirmed;
  bool _refused = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var confirmed = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      confirmed = prefs.getBool(AgeGate._key) ?? false;
    } catch (_) {
      // Réglage illisible : on repose la question.
    }
    if (mounted) setState(() => _confirmed = confirmed);
  }

  Future<void> _accept() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AgeGate._key, true);
    if (mounted) setState(() => _confirmed = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_confirmed == true) return widget.child;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF34A853)),
      darkTheme: ThemeData(
          colorSchemeSeed: const Color(0xFF34A853),
          brightness: Brightness.dark),
      home: Scaffold(
        body: _confirmed == null
            ? const SizedBox.shrink()
            : SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: _refused
                            ? [
                                const Text(
                                  'KALIX est réservé aux 16 ans et plus. '
                                  'Rien n’a été enregistré.',
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 16),
                                TextButton(
                                  onPressed: () =>
                                      setState(() => _refused = false),
                                  child: const Text('Retour'),
                                ),
                              ]
                            : [
                                const Text(
                                  'Quel âge as-tu ?',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'KALIX est réservé aux 16 ans et plus.',
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 24),
                                FilledButton(
                                  onPressed: _accept,
                                  child: const Text('J’ai 16 ans ou plus'),
                                ),
                                const SizedBox(height: 8),
                                OutlinedButton(
                                  onPressed: () =>
                                      setState(() => _refused = true),
                                  child: const Text('J’ai moins de 16 ans'),
                                ),
                              ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
