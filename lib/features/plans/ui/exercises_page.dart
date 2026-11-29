import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/db/app_database.dart';
import '../../../data/providers.dart';
import '../../shared/ui/dialogs.dart';
import '../controller/exercises_controller.dart';
import 'exercise_info_sheet.dart';

class ExercisesPage extends ConsumerWidget {
  const ExercisesPage({super.key});

  Future<void> _edit(BuildContext context, WidgetRef ref, Exercise? e) async {
    final v = await showFieldsDialog(
      context,
      title: e == null ? 'Novo exercício' : 'Editar exercício',
      fields: [
        FieldSpec('Nome', initial: e?.name ?? ''),
        FieldSpec('Grupo muscular (opcional)', initial: e?.muscleGroup ?? ''),
        FieldSpec('Equipamento (opcional)', initial: e?.equipment ?? ''),
      ],
      validate: (v) => v[0].isNotEmpty,
    );
    if (v == null) return;
    final repo = ref.read(exerciseRepoProvider);
    if (e == null) {
      await repo.add(v[0], muscleGroup: v[1], equipment: v[2]);
    } else {
      await repo.update(e.id, name: v[0], muscleGroup: v[1], equipment: v[2]);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Exercise e) async {
    final messenger = ScaffoldMessenger.of(context);
    if (await ref.read(exerciseRepoProvider).usedInActiveProgram(e.id)) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Este exercício faz parte do programa ativo. Troque-o no plano (Planos > plano > trocar) antes de apagar.',
          ),
        ),
      );
      return;
    }
    if (!context.mounted) return;
    final ok = await confirmDialog(
      context,
      title: 'Apagar exercício?',
      message: '"${e.name}" também será removido dos planos.',
    );
    if (!ok) return;
    final deleted = await ref.read(exerciseRepoProvider).delete(e.id);
    if (!deleted) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Não dá para apagar: há séries registradas com este exercício.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercises = ref.watch(exercisesProvider).value ?? const [];
    return Scaffold(
      appBar: AppBar(title: const Text('Exercícios')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, ref, null),
        icon: const Icon(Icons.add),
        label: const Text('Exercício'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          if (exercises.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: Text('Nenhum exercício.')),
            ),
          for (final e in exercises)
            Card(
              child: ListTile(
                title: Text(
                  e.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                leading: _thumb(e),
                subtitle: _subtitle(e),
                onTap: () => _edit(context, ref, e),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (e.attribution != null)
                      IconButton(
                        tooltip: 'Imagem e créditos',
                        icon: const Icon(Icons.info_outline_rounded),
                        onPressed: () => showExerciseInfo(context, e),
                      ),
                    IconButton(
                      tooltip: 'Apagar exercício',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _delete(context, ref, e),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget? _thumb(Exercise e) {
    final ref = e.imageRef;
    if (ref == null) return null;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      // Fundo branco: as ilustrações são traço preto sobre fundo transparente.
      child: ColoredBox(
        color: Colors.white,
        child: Image.asset(
          ref,
          width: 48,
          height: 48,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const SizedBox(width: 48, height: 48),
        ),
      ),
    );
  }

  Widget? _subtitle(Exercise e) {
    final parts = [e.muscleGroup, e.equipment].whereType<String>().toList();
    return parts.isEmpty ? null : Text(parts.join(' · '));
  }
}
