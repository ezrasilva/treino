import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/parse.dart';
import '../../../core/theme.dart';
import '../controller/diet_controller.dart';

/// Resumo dos últimos 7 dias: médias e dias em que a meta foi atingida.
class WeeklySummaryCard extends ConsumerWidget {
  const WeeklySummaryCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final s = ref.watch(weeklySummaryProvider).value;
    if (s == null) return const SizedBox.shrink();

    Widget stat(String value, String label, Color color) => Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Últimos 7 dias',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              s.daysLogged == 0
                  ? 'Sem refeições registradas.'
                  : '${s.daysLogged} de 7 dias com registro (as médias consideram só esses dias).',
              style: theme.textTheme.bodySmall,
            ),
            if (s.daysLogged > 0) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  stat(
                    '${s.avgKcal.round()}',
                    'kcal/dia\nem média',
                    AppColors.kcal,
                  ),
                  stat(
                    formatNumber((s.avgProteinG * 10).round() / 10),
                    'g proteína/dia\nem média',
                    AppColors.protein,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  stat(
                    '${s.daysKcalGoal}',
                    'dias com a\nmeta de kcal',
                    AppColors.kcal,
                  ),
                  stat(
                    '${s.daysProteinGoal}',
                    'dias com a\nmeta de proteína',
                    AppColors.protein,
                  ),
                  stat(
                    '${s.daysBothGoals}',
                    'dias com\nas duas metas',
                    theme.colorScheme.primary,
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
