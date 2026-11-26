import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/parse.dart';
import '../../../core/theme.dart';
import '../../../data/db/app_database.dart';
import '../../../data/repo/plan_repo.dart';
import '../../shared/ui/dialogs.dart';
import '../../shared/ui/progress_card.dart';
import '../controller/workout_controller.dart';

class WorkoutPage extends ConsumerWidget {
  const WorkoutPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(activePlanProvider);
    final plans = ref.watch(plansProvider).value ?? const <PlanWithItems>[];
    final sets = ref.watch(setsTodayProvider).value ?? const [];

    final header = PageHeader(
      title: 'Treino',
      subtitle: plan?.plan.name,
      trailing: IconButton.filledTonal(
        tooltip: 'Editar planos',
        icon: const Icon(Icons.edit_calendar_rounded),
        onPressed: () => context.push('/planos'),
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            header,
            if (plan == null)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Text('Nenhum plano de treino ainda.'),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => context.push('/planos'),
                      child: const Text('Criar plano'),
                    ),
                  ],
                ),
              )
            else ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in plans)
                    ChoiceChip(
                      label: Text(p.plan.name),
                      selected: p.plan.id == plan.plan.id,
                      showCheckmark: false,
                      selectedColor: planAccent(p.plan.name, p.plan.ordem),
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: p.plan.id == plan.plan.id ? Colors.white : null,
                      ),
                      shape: const StadiumBorder(),
                      onSelected: (_) => ref
                          .read(selectedPlanIdProvider.notifier)
                          .select(p.plan.id),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (plan.items.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(
                    child: Text('Este plano ainda não tem exercícios.'),
                  ),
                ),
              for (final item in plan.items)
                _ExerciseCard(
                  item: item,
                  accent: planAccent(plan.plan.name, plan.plan.ordem),
                  sets: sets
                      .where((s) => s.exerciseId == item.exercise.id)
                      .toList(),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ExerciseCard extends ConsumerWidget {
  const _ExerciseCard({
    required this.item,
    required this.sets,
    required this.accent,
  });

  final PlanItem item;
  final List<SetLog> sets;
  final Color accent;

  Future<void> _addSet(BuildContext context, WidgetRef ref) async {
    final last = await ref
        .read(workoutActionsProvider)
        .lastFor(item.exercise.id);
    if (!context.mounted) return;
    final values = await showFieldsDialog(
      context,
      title: item.exercise.name,
      fields: [
        FieldSpec(
          'Carga',
          decimal: true,
          suffix: 'kg',
          initial: last == null ? '' : formatNumber(last.weightKg),
        ),
        FieldSpec(
          'Repetições',
          integer: true,
          initial: last == null ? '' : '${last.reps}',
        ),
      ],
      validate: (v) =>
          parseDecimal(v[0]) != null && (int.tryParse(v[1]) ?? 0) > 0,
    );
    if (values == null) return;
    await ref
        .read(workoutActionsProvider)
        .addSet(
          exerciseId: item.exercise.id,
          weightKg: parseDecimal(values[0])!,
          reps: int.parse(values[1]),
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final done = sets.length >= item.link.sets;
    final badge = done ? AppColors.protein : accent;
    final last = ref.watch(lastSetProvider(item.exercise.id)).value;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: badge.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: done
                      ? Icon(Icons.check_rounded, color: badge)
                      : Text(
                          '${sets.length}/${item.link.sets}',
                          style: TextStyle(
                            color: badge,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.exercise.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        last == null
                            ? item.link.scheme
                            : '${item.link.scheme}  ·  última: ${formatNumber(last.weightKg)} kg × ${last.reps}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => _addSet(context, ref),
                  child: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            if (sets.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final s in sets)
                    InputChip(
                      label: Text('${formatNumber(s.weightKg)} kg × ${s.reps}'),
                      labelStyle: const TextStyle(fontWeight: FontWeight.w700),
                      shape: const StadiumBorder(),
                      deleteButtonTooltipMessage: 'Remover série ${s.setIndex}',
                      onDeleted: () =>
                          ref.read(workoutActionsProvider).deleteSet(s.id),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
