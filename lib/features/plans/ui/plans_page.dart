import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/dates.dart';
import '../../../core/theme.dart';
import '../../../data/providers.dart';
import '../../../data/repo/plan_repo.dart';
import '../../shared/ui/dialogs.dart';
import '../../workout/controller/workout_controller.dart';

class PlansPage extends ConsumerWidget {
  const PlansPage({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final v = await showFieldsDialog(
      context,
      title: 'Novo plano',
      fields: const [FieldSpec('Nome')],
      validate: (v) => v[0].isNotEmpty,
    );
    if (v == null) return;
    final id = await ref.read(planRepoProvider).createPlan(v[0]);
    if (context.mounted) context.push('/planos/$id');
  }

  Widget _planCard(BuildContext context, PlanWithItems p, ThemeData theme) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(20, 8, 12, 8),
        leading: CircleAvatar(
          backgroundColor: planAccent(
            p.plan.name,
            p.plan.ordem,
          ).withValues(alpha: 0.2),
          child: Icon(
            Icons.fitness_center_rounded,
            color: planAccent(p.plan.name, p.plan.ordem),
          ),
        ),
        title: Text(
          p.plan.name,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          '${p.plan.weekday == null ? 'Sem dia fixo' : weekdayName(p.plan.weekday!)}'
          ' · ${p.items.length} exercícios',
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => context.push('/planos/${p.plan.id}'),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(plansProvider).value ?? const <PlanWithItems>[];
    final plans = programFirst(all);
    final hasProgram = plans.any((p) => p.plan.programId != null);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Planos de treino')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Plano'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          for (var i = 0; i < plans.length; i++) ...[
            if (hasProgram &&
                (i == 0 ||
                    (plans[i - 1].plan.programId != null) !=
                        (plans[i].plan.programId != null)))
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
                child: Text(
                  plans[i].plan.programId != null
                      ? 'Programa ativo'
                      : 'Planos avulsos',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            if (hasProgram &&
                plans[i].plan.programId == null &&
                (i == 0 || plans[i - 1].plan.programId != null))
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
                child: Text(
                  'Não fazem parte do programa. Nos dias em que o programa tem treino, o relógio e a tela Treino usam o do programa. Apague os que você não usa.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            _planCard(context, plans[i], theme),
          ],
          if (plans.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: Text('Nenhum plano. Crie o primeiro.')),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => context.push('/exercicios'),
            icon: const Icon(Icons.list_alt_rounded),
            label: const Text('Biblioteca de exercícios'),
          ),
        ],
      ),
    );
  }
}
