import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/parse.dart';

/// Série digitada: carga, repetições e, opcionais, RIR (0 a 4) e lado.
class SetEntry {
  const SetEntry({required this.kg, required this.reps, this.rir, this.side});
  final double kg;
  final int reps;
  final int? rir;
  final String? side;
}

/// Lado sugerido: o esquerdo (lado fraco) primeiro; depois o direito.
String nextSide(Iterable<String?> sidesDoneToday) {
  final done = sidesDoneToday.toList();
  final left = done.where((s) => s == 'left').length;
  final right = done.where((s) => s == 'right').length;
  return left > right ? 'right' : 'left';
}

Future<SetEntry?> showSetEntryDialog(
  BuildContext context, {
  required String title,
  String initialKg = '',
  String initialReps = '',
  bool unilateral = false,
  String initialSide = 'left',
  String repsLabel = 'Repetições',
  String? hint,
}) {
  return showDialog<SetEntry>(
    context: context,
    builder: (_) => _SetEntryDialog(
      title: title,
      initialKg: initialKg,
      initialReps: initialReps,
      unilateral: unilateral,
      initialSide: initialSide,
      repsLabel: repsLabel,
      hint: hint,
    ),
  );
}

class _SetEntryDialog extends StatefulWidget {
  const _SetEntryDialog({
    required this.title,
    required this.initialKg,
    required this.initialReps,
    required this.unilateral,
    required this.initialSide,
    required this.repsLabel,
    this.hint,
  });

  final String title;
  final String initialKg;
  final String initialReps;
  final bool unilateral;
  final String initialSide;
  final String repsLabel;
  final String? hint;

  @override
  State<_SetEntryDialog> createState() => _SetEntryDialogState();
}

class _SetEntryDialogState extends State<_SetEntryDialog> {
  late final _kg = TextEditingController(text: widget.initialKg);
  late final _reps = TextEditingController(text: widget.initialReps);
  final _rir = TextEditingController();
  late String _side = widget.initialSide;
  bool _error = false;

  @override
  void dispose() {
    _kg.dispose();
    _reps.dispose();
    _rir.dispose();
    super.dispose();
  }

  void _submit() {
    final kg = parseDecimal(_kg.text.trim());
    final reps = int.tryParse(_reps.text.trim());
    final rirText = _rir.text.trim();
    final rir = rirText.isEmpty ? null : int.tryParse(rirText);
    final rirBad = rirText.isNotEmpty && (rir == null || rir < 0 || rir > 4);
    if (kg == null || reps == null || reps <= 0 || rirBad) {
      setState(() => _error = true);
      return;
    }
    Navigator.of(context).pop(
      SetEntry(
        kg: kg,
        reps: reps,
        rir: rir,
        side: widget.unilateral ? _side : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final decimal = FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'));
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.hint != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  widget.hint!,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            if (widget.unilateral)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'left', label: Text('Esquerdo')),
                    ButtonSegment(value: 'right', label: Text('Direito')),
                  ],
                  selected: {_side},
                  onSelectionChanged: (s) => setState(() => _side = s.first),
                ),
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _kg,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Carga',
                suffixText: 'kg',
                border: OutlineInputBorder(),
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [decimal],
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _reps,
              decoration: InputDecoration(
                labelText: widget.repsLabel,
                border: const OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _rir,
              decoration: const InputDecoration(
                labelText: 'RIR (opcional, 0 a 4)',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(1),
              ],
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
            ),
            if (_error)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'Confira os valores digitados.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Salvar')),
      ],
    );
  }
}
