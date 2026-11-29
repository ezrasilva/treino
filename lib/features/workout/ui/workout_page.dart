import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/parse.dart';
import '../../../core/theme.dart';
import '../../../data/db/app_database.dart';
import '../../../data/repo/plan_repo.dart';
import '../../shared/ui/progress_card.dart';
import '../../../program/progression.dart';
import '../controller/program_controller.dart';
import '../controller/workout_controller.dart';
import 'set_entry_dialog.dart';

class WorkoutPage extends ConsumerWidget {
  const WorkoutPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(activePlanProvider);
    final plans = programFirst(
      ref.watch(plansProvider).value ?? const <PlanWithItems>[],
    );
    final hasProgram = plans.any((p) => p.plan.programId != null);
    final sets = ref.watch(setsTodayProvider).value ?? const [];
    final view = ref.watch(programViewProvider);
    final warnings = ref.watch(earlyDeloadWarningsProvider).value ?? const [];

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
            if (view != null) _ProgramBanner(view: view, warnings: warnings),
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
                      // Com programa ativo, o avulso é identificado (há nomes repetidos).
                      label: Text(
                        hasProgram && p.plan.programId == null
                            ? '${p.plan.name} · avulso'
                            : p.plan.name,
                      ),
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
              for (var i = 0; i < plan.items.length; i++)
                _ExerciseCard(
                  item: plan.items[i],
                  program: exerciseProgramFor(view, plans, plan, i),
                  accent: planAccent(plan.plan.name, plan.plan.ordem),
                  sets: sets
                      .where((s) => s.exerciseId == plan.items[i].exercise.id)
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
    this.program,
  });

  final ExerciseProgram? program;
  final PlanItem item;
  final List<SetLog> sets;
  final Color accent;

  Future<void> _addSet(BuildContext context, WidgetRef ref) async {
    final last = await ref
        .read(workoutActionsProvider)
        .lastFor(item.exercise.id);
    if (!context.mounted) return;
    final p = program;
    final unilateral = p?.exercise.unilateral ?? item.link.unilateral;
    final inSeconds = (p?.exercise.repsUnit ?? item.link.repsUnit) == 's';
    final top = p?.target?.topSet;
    final hint = [
      if (p?.target != null)
        p!.target!.describe(
          tempo: p.exercise.tempo,
          unit: inSeconds ? 's' : '',
        ),
      if (top != null)
        'Reavaliação: série pesada de ${top.reps} repetições, RIR ${top.rir}.',
    ].join('\n');
    final entry = await showSetEntryDialog(
      context,
      title: item.exercise.name,
      initialKg: last == null ? '' : formatNumber(last.weightKg),
      initialReps: last == null ? '' : '${last.reps}',
      unilateral: unilateral,
      initialSide: nextSide(sets.map((s) => s.side)),
      repsLabel: inSeconds ? 'Segundos' : 'Repetições',
      hint: hint.isEmpty ? null : hint,
    );
    if (entry == null) return;
    await ref
        .read(workoutActionsProvider)
        .addSet(
          exerciseId: item.exercise.id,
          weightKg: entry.kg,
          reps: entry.reps,
          rir: entry.rir,
          side: entry.side,
        );
  }

  String _subtitle(SetLog? last) {
    final t = program?.target;
    final inSeconds = (program?.exercise.repsUnit ?? item.link.repsUnit) == 's';
    final scheme = t == null
        ? item.link.scheme
        : t.describe(
            tempo: program!.exercise.tempo,
            unit: inSeconds ? 's' : '',
          );
    final top = t?.topSet == null
        ? ''
        : '  ·  série pesada: ${t!.topSet!.reps}, RIR ${t.topSet!.rir}';
    return last == null
        ? '$scheme$top'
        : '$scheme$top  ·  última: ${formatNumber(last.weightKg)} kg × ${last.reps}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final goal = program?.target?.sets ?? item.link.sets;
    final done = sets.length >= goal;
    final badge = done ? AppColors.protein : accent;
    final last = ref.watch(lastSetProvider(item.exercise.id)).value;
    final previous =
        ref.watch(previousSessionsProvider(item.exercise.id)).value ??
        const <List<SetResult>>[];
    final hint = program == null ? null : loadHint(program!, previous);
    final oneRm = program?.estimatedOneRm(
      sets.map((s) => (kg: s.weightKg, reps: s.reps)),
    );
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
                          '${sets.length}/$goal',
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
                      Text(_subtitle(last), style: theme.textTheme.bodySmall),
                      if (hint != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            hint,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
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
            if (oneRm != null) ...[
              const SizedBox(height: 8),
              Text(
                '1RM estimado: ${formatNumber(double.parse(oneRm.toStringAsFixed(1)))} kg (estimativa: carga × ${program!.oneRmFactor.toString().replaceAll('.', ',')})',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            if (sets.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final s in sets)
                    InputChip(
                      label: Text(_chip(s)),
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

String _chip(SetLog s) {
  final side = switch (s.side) {
    'left' => ' E',
    'right' => ' D',
    _ => '',
  };
  final rir = s.rir == null ? '' : ' · RIR ${s.rir}';
  return '${formatNumber(s.weightKg)} kg × ${s.reps}$side$rir';
}

class _ProgramBanner extends StatelessWidget {
  const _ProgramBanner({required this.view, required this.warnings});

  final ProgramView view;
  final List<String> warnings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final focus = view.block?.focus;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  view.label,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (focus != null)
                  Text(focus, style: theme.textTheme.bodySmall),
                if (view.running && view.program.isDeloadWeek(view.week))
                  Text(
                    'Semana de deload: metade das séries, carga reduzida, RIR 4+.',
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          for (final w in warnings)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'Considere antecipar o deload. $w',
                  style: TextStyle(color: theme.colorScheme.onErrorContainer),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
