import 'package:flutter/material.dart';

import '../services/kalix_cloud_service.dart';

/// Mot de passe oublié sans clé de secours. Ne marche que pour les comptes qui
/// l'ont activé à l'avance ; la réponse ne dit pas si le compte existe.
Future<void> showEmailResetDialog(
        BuildContext context, KalixCloudService service, String email) =>
    showDialog<void>(
      context: context,
      builder: (_) => _EmailResetDialog(service: service, email: email),
    );

class _EmailResetDialog extends StatefulWidget {
  final KalixCloudService service;
  final String email;
  const _EmailResetDialog({required this.service, required this.email});

  @override
  State<_EmailResetDialog> createState() => _EmailResetDialogState();
}

class _EmailResetDialogState extends State<_EmailResetDialog> {
  late final _email = TextEditingController(text: widget.email);
  final _code = TextEditingController();
  final _password = TextEditingController();
  bool _sent = false;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (!_sent) {
        await widget.service.requestEmailReset(_email.text);
        _sent = true;
        _message = 'Si ce compte a activé l’oubli par e-mail, un code vient '
            'de partir.';
      } else {
        await widget.service
            .finishEmailReset(_email.text, _code.text, _password.text);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Mot de passe changé. Connecte-toi.')));
          Navigator.pop(context);
        }
        return;
      }
    } on CloudException catch (e) {
      _message = e.message;
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Code par e-mail'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _email,
                enabled: !_sent,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'E-mail'),
              ),
              if (_sent) ...[
                TextField(
                  controller: _code,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Code reçu'),
                ),
                TextField(
                  controller: _password,
                  obscureText: true,
                  decoration: const InputDecoration(
                      labelText: 'Nouveau mot de passe',
                      helperText: '10 caractères minimum'),
                ),
              ],
              if (_message != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_message!),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Fermer')),
          FilledButton(
            onPressed: _busy ? null : _next,
            child: Text(_sent ? 'Changer' : 'Recevoir un code'),
          ),
        ],
      );
}
