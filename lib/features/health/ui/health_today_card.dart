import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../../../data/health/health_logic.dart';
import '../../../data/health/health_models.dart';
import '../controller/health_controller.dart';
import 'health_format.dart';

/// Passos de hoje e sono da noite passada, vindos do Health Connect.
/// Sem permissão, explica o que falta; sem Health Connect, não aparece.
class HealthTodayCard extends ConsumerWidget {
  const HealthTodayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final status = ref.watch(healthControllerProvider).status;
    final row = ref.watch(healthTodayProvider).value;

    if (status == null || status == HealthStatus.unavailable) {
      return const SizedBox.shrink();
    }

    if (status != HealthStatus.ready) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Saúde',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                status == HealthStatus.needsInstall
                    ? 'Instale ou atualize o Health Connect para ver passos e sono aqui.'
                    : 'Conecte o Health Connect para ver seus passos e o sono da '
                          'noite passada. O app só lê esses dados e eles ficam neste aparelho.',
              ),
              const SizedBox(height: 12),
              FilledButton.tonal(
                onPressed: () => context.go('/ajustes'),
                child: const Text('Ir para Ajustes'),
              ),
            ],
          ),
        ),
      );
    }

    Widget stat(String label, String value, Color color) => Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );

    final empty = row == null || row.steps == null && row.sleepMinutes == null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Saúde',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                stat(
                  'passos hoje',
                  row?.steps == null ? '—' : formatThousands(row!.steps!),
                  AppColors.protein,
                ),
                stat(
                  'sono da noite',
                  row?.sleepMinutes == null
                      ? '—'
                      : formatSleep(row!.sleepMinutes!),
                  AppColors.workoutA,
                ),
                stat(
                  'FC média',
                  row?.avgHr == null ? '—' : '${row!.avgHr!.round()} bpm',
                  AppColors.workoutB,
                ),
              ],
            ),
            if (empty) ...[
              const SizedBox(height: 12),
              Text(
                'Ainda sem dados de hoje. O Samsung Health leva alguns minutos '
                'para enviar ao Health Connect.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
