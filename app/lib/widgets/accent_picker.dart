import 'package:flutter/material.dart';

import '../services/appearance_service.dart';

/// Pastilles de couleur, plus un réglage libre de la teinte.
class AccentPicker extends StatelessWidget {
  const AccentPicker({super.key, this.onChanged, this.second = false});

  /// Choisit la seconde couleur au lieu de la principale.
  final bool second;

  final VoidCallback? onChanged;

  static const colors = <String, int>{
    'Vert': 0xFF34C759,
    'Bleu': 0xFF3B82F6,
    'Rose': 0xFFF43F5E,
    'Violet': 0xFF8B5CF6,
    'Orange': 0xFFF97316,
    'Doré': 0xFFD4AF37,
  };

  Future<void> _set(int value) async {
    final appearance = AppearanceService.instance;
    second
        ? await appearance.setAccent2(value)
        : await appearance.setAccent(value);
    onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final selected = second
        ? AppearanceService.instance.accent2 ?? 0
        : AppearanceService.instance.accent ?? colors['Doré'];
    Widget dot(String label, Gradient? gradient, Color? color, bool on,
            VoidCallback tap) =>
        Semantics(
          button: true,
          selected: on,
          label: label,
          child: InkWell(
            onTap: tap,
            customBorder: const CircleBorder(),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                  shape: BoxShape.circle, color: color, gradient: gradient),
              child: on ? const Icon(Icons.check, color: Colors.white) : null,
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(spacing: 10, runSpacing: 10, children: [
        for (final e in colors.entries)
          dot(e.key, null, Color(e.value), selected == e.value,
              () => _set(e.value)),
        dot(
          'Autre couleur',
          const SweepGradient(colors: [
            Colors.red, Colors.yellow, Colors.green, Colors.blue, Colors.red,
          ]),
          null,
          !colors.containsValue(selected),
          () => showDialog<void>(
            context: context,
            builder: (context) {
              var hue = HSVColor.fromColor(Color(selected!)).hue;
              return StatefulBuilder(
                builder: (context, setState) {
                  final color =
                      HSVColor.fromAHSV(1, hue, 0.75, 0.85).toColor();
                  return AlertDialog(
                    title: const Text('Choisir une couleur'),
                    content: Slider(
                      max: 360,
                      value: hue,
                      activeColor: color,
                      onChanged: (v) => setState(() => hue = v),
                    ),
                    actions: [
                      FilledButton(
                        onPressed: () {
                          _set(color.toARGB32());
                          Navigator.pop(context);
                        },
                        child: const Text('Choisir'),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ]),
    );
  }
}
