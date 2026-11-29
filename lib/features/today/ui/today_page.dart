import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/dates.dart';
import '../../../core/parse.dart';
import '../../../core/theme.dart';
import '../../../data/providers.dart';
import '../../diet/controller/diet_controller.dart';
import '../../health/ui/health_today_card.dart';

import 'package:go_router/go_router.dart';

import '../../measurements/controller/measurements_controller.dart';
import '../../shared/ui/dialogs.dart';
import '../../shared/ui/progress_card.dart';
import '../../workout/controller/workout_controller.dart';
import '../controller/today_controller.dart';

class TodayPage extends ConsumerWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = ref.watch(todayProvider).value;
    final totals = ref.watch(totalsTodayProvider);
    final plan = ref.watch(todayPlanProvider);
    final sets = ref.watch(setsTodayProvider).value ?? const [];
    final weight = ref.watch(latestWeightProvider).value;
    final theme = Theme.of(context);

    final title = day == null
        ? 'Hoje'
        : weekdayName(DateTime.parse(day).weekday);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            PageHeader(
              title: title,
              subtitle: day == null ? null : shortDate(day),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 24,
                  horizontal: 8,
                ),
                child: MacroRings(totals: totals),
              ),
            ),
            const HealthTodayCard(),
            if (ref.watch(measurementReminderProvider))
              Card(
                child: ListTile(
                  leading: const Icon(Icons.straighten_rounded),
                  title: const Text('Hora de medir'),
                  subtitle: const Text(
                    'Passaram 2 semanas (ou ainda não há medidas): braço, antebraço e coxa.',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/medidas'),
                ),
              ),
            if (plan == null)
              GradientCard(
                colors: const [Color(0xFF2BB5A0), Color(0xFF1F7AE0)],
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Treino de hoje',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Descanso',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text('Aproveite para recuperar.'),
                  ],
                ),
              )
            else
              GradientCard(
                colors: planGradient(plan.plan.name, plan.plan.ordem),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Treino de hoje',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      plan.plan.name,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: plan.totalSets == 0
                            ? 0
                            : (sets.length / plan.totalSets).clamp(0.0, 1.0),
                        minHeight: 10,
                        backgroundColor: Colors.white24,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text('${sets.length} de ${plan.totalSets} séries'),
                    const SizedBox(height: 14),
                    for (final e in plan.items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text('${e.exercise.name}  ·  ${e.link.scheme}'),
                      ),
                  ],
                ),
              ),
            GradientCard(
              colors: const [AppColors.weight, Color(0xFFFF9A3D)],
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Peso',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: Colors.black54,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          weight == null
                              ? 'Sem registro'
                              : '${formatNumber(weight.kg)} kg',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: Colors.black87,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (weight != null)
                          Text(
                            shortDate(weight.date),
                            style: const TextStyle(color: Colors.black54),
                          ),
                      ],
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.black87,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      final kg = await askDecimal(
                        context,
                        title: 'Registrar peso',
                        label: 'Peso',
                        suffix: 'kg',
                        initial: weight == null ? '' : formatNumber(weight.kg),
                      );
                      if (kg != null) {
                        await ref.read(todayActionsProvider).addWeight(kg);
                      }
                    },
                    child: const Text('Registrar'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
