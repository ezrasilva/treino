import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../data/providers.dart';
import '../../../data/repo/plan_repo.dart';
import '../../settings/controller/rest_controller.dart';
import '../../shared/ui/dialogs.dart';
import '../../workout/controller/workout_controller.dart';
import 'exercise_picker.dart';

const _dayLabels = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];

class PlanEditPage extends ConsumerWidget {
  const PlanEditPage({super.key, required this.planId});

  final int planId;

  PlanWithItems? _find(List<PlanWithItems> plans) {
    for (final p in plans) {
      if (p.plan.id == planId) return p;
    }
    return null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = ref.watch(plansProvider);
    final plan = _find(plans.value ?? const []);
    final repo = ref.read(planRepoProvider);
    final theme = Theme.of(context);

    if (plan == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: plans.isLoading
              ? const CircularProgressIndicator()
              : const Text('Plano não encontrado.'),
        ),
      );
    }

    Future<void> rename() async {
      final v = await showFieldsDialog(
        context,
        title: 'Renomear plano',
        fields: [FieldSpec('Nome', initial: plan.plan.name)],
        validate: (v) => v[0].isNotEmpty,
      );
      if (v != null) await repo.updatePlan(planId, name: v[0]);
    }

    Future<void> delete() async {
      final ok = await confirmDialog(
        context,
        title: 'Apagar plano?',
        message:
            '"${plan.plan.name}" será removido. As séries já registradas são mantidas.',
      );
      if (!ok) return;
      await repo.deletePlan(planId);
      if (context.mounted) Navigator.of(context).pop();
    }

    Future<void> add() async {
      final exerciseId = await pickExercise(context);
      if (exerciseId != null) await repo.addExercise(planId, exerciseId);
    }

    // Plano de programa: a estrutura (sessões, exercícios, ordem, séries e faixas) vem do
    // arquivo. Dá para trocar o exercício, o descanso, o dia e o nome; o resto fica travado
    // para não desalinhar os alvos da semana (inclusive no relógio).
    final locked = plan.plan.programId != null;

    Future<void> swap(PlanItem item) async {
      final newId = await pickExercise(context);
      if (newId == null || newId == item.exercise.id) return;
      final ok = await repo.swapExercise(item.link.id, newId);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Esse exercício já está neste plano.')),
        );
      }
    }

    Future<void> editItem(PlanItem item) async {
      final defaultRest = ref.read(defaultRestProvider);
      final v = await showFieldsDialog(
        context,
        title: item.exercise.name,
        fields: [
          if (!locked) ...[
            FieldSpec('Séries', integer: true, initial: '${item.link.sets}'),
            FieldSpec('Esquema (ex.: 3x8-12)', initial: item.link.scheme),
          ],
          FieldSpec(
            'Descanso (padrão ${formatRest(defaultRest)})',
            integer: true,
            suffix: 's',
            initial: item.link.restSeconds == null
                ? ''
                : '${item.link.restSeconds}',
          ),
        ],
        validate: (v) {
          if (!locked && ((int.tryParse(v[0]) ?? 0) <= 0 || v[1].isEmpty)) {
            return false;
          }
          final restText = v.last;
          if (restText.isEmpty) return true; // sem valor = usa o padrão
          final rest = int.tryParse(restText);
          return rest != null &&
              rest >= minRestSeconds &&
              rest <= maxRestSeconds;
        },
      );
      if (v != null) {
        final restText = v.last;
        await repo.updateItem(
          item.link.id,
          sets: locked ? item.link.sets : int.parse(v[0]),
          scheme: locked ? item.link.scheme : v[1],
          restSeconds: Value(restText.isEmpty ? null : int.parse(restText)),
        );
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(plan.plan.name),
        actions: [
          IconButton(
            tooltip: 'Renomear',
            icon: const Icon(Icons.edit_rounded),
            onPressed: rename,
          ),
          if (!locked)
            IconButton(
              tooltip: 'Apagar plano',
              icon: const Icon(Icons.delete_outline),
              onPressed: delete,
            ),
        ],
      ),
      floatingActionButton: locked
          ? null
          : FloatingActionButton.extended(
              onPressed: add,
              icon: const Icon(Icons.add),
              label: const Text('Exercício'),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          Text('Dia da semana', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < 7; i++)
                ChoiceChip(
                  label: Text(_dayLabels[i]),
                  selected: plan.plan.weekday == i + 1,
                  showCheckmark: false,
                  selectedColor: planAccent(plan.plan.name, plan.plan.ordem),
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: plan.plan.weekday == i + 1 ? Colors.white : null,
                  ),
                  shape: const StadiumBorder(),
                  onSelected: (_) =>
                      repo.updatePlan(planId, weekday: Value(i + 1)),
                ),
              ActionChip(
                label: const Text('Sem dia'),
                shape: const StadiumBorder(),
                onPressed: () =>
                    repo.updatePlan(planId, weekday: const Value(null)),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            locked
                ? 'Exercícios do programa'
                : 'Exercícios (arraste para reordenar)',
            style: theme.textTheme.titleSmall,
          ),
          if (locked)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Este plano vem do programa. Você pode trocar um exercício por outro (a prescrição de séries, faixa e RIR é mantida) e ajustar o descanso e o dia. Para mudar a estrutura, importe um programa novo.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: 8),
          if (plan.items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('Nenhum exercício neste plano.')),
            ),
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderItem: (oldIndex, newIndex) {
              if (locked) return;
              final ids = plan.items.map((i) => i.link.id).toList();
              ids.insert(newIndex, ids.removeAt(oldIndex));
              repo.reorder(ids);
            },
            children: [
              for (var i = 0; i < plan.items.length; i++)
                Card(
                  key: ValueKey(plan.items[i].link.id),
                  child: ListTile(
                    leading: locked
                        ? const Icon(Icons.lock_outline_rounded)
                        : ReorderableDragStartListener(
                            index: i,
                            child: const Icon(Icons.drag_handle_rounded),
                          ),
                    title: Text(
                      plan.items[i].exercise.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${plan.items[i].link.sets} séries · ${plan.items[i].link.scheme}'
                      ' · descanso ${formatRest(plan.items[i].link.restSeconds ?? ref.watch(defaultRestProvider))}'
                      '${plan.items[i].link.restSeconds == null ? ' (padrão)' : ''}',
                    ),
                    onTap: () => editItem(plan.items[i]),
                    trailing: locked
                        ? IconButton(
                            tooltip: 'Trocar exercício',
                            icon: const Icon(Icons.swap_horiz_rounded),
                            onPressed: () => swap(plan.items[i]),
                          )
                        : IconButton(
                            tooltip: 'Remover do plano',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () =>
                                repo.removeItem(plan.items[i].link.id),
                          ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
