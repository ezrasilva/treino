import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../shared/ui/dialogs.dart';
import '../controller/exercises_controller.dart';

/// Escolhe um exercício da biblioteca (com busca) ou cria um novo. Devolve o id.
Future<int?> pickExercise(BuildContext context) {
  return showDialog<int>(
    context: context,
    builder: (_) => const _ExercisePickerDialog(),
  );
}

class _ExercisePickerDialog extends ConsumerStatefulWidget {
  const _ExercisePickerDialog();

  @override
  ConsumerState<_ExercisePickerDialog> createState() =>
      _ExercisePickerDialogState();
}

class _ExercisePickerDialogState extends ConsumerState<_ExercisePickerDialog> {
  String _query = '';

  Future<void> _createNew() async {
    final v = await showFieldsDialog(
      context,
      title: 'Novo exercício',
      fields: [FieldSpec('Nome', initial: _query)],
      validate: (v) => v[0].isNotEmpty,
    );
    if (v == null) return;
    final id = await ref.read(exerciseRepoProvider).add(v[0]);
    if (mounted) Navigator.of(context).pop(id);
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(exercisesProvider).value ?? const [];
    final q = _query.trim().toLowerCase();
    final shown = q.isEmpty
        ? all
        : all.where((e) => e.name.toLowerCase().contains(q)).toList();

    return AlertDialog(
      title: const Text('Escolher exercício'),
      content: SizedBox(
        width: double.maxFinite,
        height: 380,
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Buscar',
                prefixIcon: Icon(Icons.search_rounded),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: shown.isEmpty
                  ? const Center(child: Text('Nenhum exercício encontrado.'))
                  : ListView(
                      children: [
                        for (final e in shown)
                          ListTile(
                            title: Text(e.name),
                            subtitle: e.muscleGroup == null
                                ? null
                                : Text(e.muscleGroup!),
                            onTap: () => Navigator.of(context).pop(e.id),
                          ),
                      ],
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
        FilledButton.icon(
          onPressed: _createNew,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Novo'),
        ),
      ],
    );
  }
}
