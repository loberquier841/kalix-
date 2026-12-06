import 'package:flutter/material.dart';

/// Simple error dialog used for critical initialization failures.
class CriticalErrorDialog extends StatelessWidget {
  final String title;
  final String message;

  const CriticalErrorDialog({
    Key? key,
    required this.title,
    required this.message,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('OK'),
        ),
      ],
    );
  }
}
