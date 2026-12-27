import 'package:flutter/material.dart';

import '../services/kalix_cloud_service.dart';

/// Avis anonyme envoyé au créateur.
Future<void> showFeedbackDialog(
    BuildContext context, KalixCloudService service) {
  return showDialog<void>(
    context: context,
    builder: (_) => _FeedbackDialog(service),
  );
}

class _FeedbackDialog extends StatefulWidget {
  final KalixCloudService service;
  const _FeedbackDialog(this.service);

  @override
  State<_FeedbackDialog> createState() => _FeedbackDialogState();
}

class _FeedbackDialogState extends State<_FeedbackDialog> {
  final _text = TextEditingController();
  String _tag = 'idee';
  String? _message;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_text.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      await widget.service.sendFeedback(_tag, _text.text);
      if (!mounted) return;
      _text.clear();
      setState(() => _message = 'Merci, ton avis est parti.');
    } on CloudException catch (e) {
      if (mounted) setState(() => _message = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Donner un avis'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
              'Anonyme : seul ton texte est envoyé. N’y écris rien de personnel.'),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'idee', label: Text('Idée')),
              ButtonSegment(value: 'bug', label: Text('Bug')),
              ButtonSegment(value: 'question', label: Text('Question')),
            ],
            selected: {_tag},
            onSelectionChanged: (s) => setState(() => _tag = s.first),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _text,
            maxLines: 4,
            maxLength: 2000,
            decoration: const InputDecoration(labelText: 'Ton message'),
          ),
          if (_message != null) Text(_message!),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer')),
        FilledButton(
            onPressed: _busy ? null : _send, child: const Text('Envoyer')),
      ],
    );
  }
}
