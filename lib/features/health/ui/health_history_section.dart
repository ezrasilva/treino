import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/dates.dart';
import '../../../core/theme.dart';
import '../../../data/health/health_logic.dart';
import '../../../data/health/health_models.dart';
import '../../../data/providers.dart';
import '../controller/health_controller.dart';
import 'health_format.dart';

/// Gráficos de sono e passos dos últimos 30 dias e a comparação sono × treino.
class HealthHistorySection extends ConsumerWidget {
  const HealthHistorySection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(healthControllerProvider).status;
    if (status == null || status == HealthStatus.unavailable) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final today = ref.watch(todayProvider).value;
    final rows = ref.watch(healthHistoryProvider).value ?? const [];
    final pairs = ref.watch(sleepTrainingProvider).value ?? const [];

    if (today == null) return const SizedBox.shrink();
    final days = lastDays(today, healthHistoryDays);
    final byDay = {for (final r in rows) r.date: r};

    final hasSleep = rows.any((r) => r.sleepMinutes != null);
    final hasSteps = rows.any((r) => r.steps != null);

    Widget card(String title, Widget child) => Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );

    if (status != HealthStatus.ready && rows.isEmpty) {
      return card(
        'Sono e passos',
        const Text('Conecte o Health Connect em Ajustes para ver o histórico.'),
      );
    }

    return Column(
      children: [
        card(
          'Sono (30 dias)',
          hasSleep
              ? _DayBars(
                  days: days,
                  values: [
                    for (final d in days)
                      byDay[d]?.sleepMinutes == null
                          ? null
                          : byDay[d]!.sleepMinutes! / 60,
                  ],
                  color: AppColors.workoutA,
                  format: (h) => formatSleep((h * 60).round()),
                )
              : const Text('Sem dados de sono ainda.'),
        ),
        card(
          'Passos (30 dias)',
          hasSteps
              ? _DayBars(
                  days: days,
                  values: [for (final d in days) byDay[d]?.steps?.toDouble()],
                  color: AppColors.protein,
                  format: (v) => '${formatThousands(v.round())} passos',
                )
              : const Text('Sem dados de passos ainda.'),
        ),
        card('Sono e treino lado a lado', _SleepTraining(rows: pairs)),
      ],
    );
  }
}

class _DayBars extends StatelessWidget {
  const _DayBars({
    required this.days,
    required this.values,
    required this.color,
    required this.format,
  });

  final List<String> days;
  final List<double?> values;
  final Color color;
  final String Function(double) format;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 160,
      child: BarChart(
        BarChartData(
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            leftTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            topTitles: const AxisTitles(),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                interval: 1,
                getTitlesWidget: (v, meta) {
                  final i = v.toInt();
                  if (i < 0 || i >= days.length) return const SizedBox.shrink();
                  if (i % 7 != 0 && i != days.length - 1) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      shortDate(days[i]),
                      style: theme.textTheme.labelSmall,
                    ),
                  );
                },
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < days.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: values[i] ?? 0,
                    color: values[i] == null ? Colors.transparent : color,
                    width: 6,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ],
              ),
          ],
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                if (values[groupIndex] == null) return null;
                return BarTooltipItem(
                  '${shortDate(days[groupIndex])}\n${format(rod.toY)}',
                  TextStyle(
                    color: theme.colorScheme.onInverseSurface,
                    fontWeight: FontWeight.w700,
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _SleepTraining extends StatelessWidget {
  const _SleepTraining({required this.rows});

  final List<SleepTrainingRow> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (rows.isEmpty) {
      return const Text('Nenhum treino registrado nos últimos 30 dias.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final r in rows.take(10))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 52,
                  child: Text(
                    shortDate(r.date),
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                Expanded(
                  child: Text(
                    r.sleepMinutes == null
                        ? 'sono: sem dado'
                        : 'sono: ${formatSleep(r.sleepMinutes!)}',
                    style: TextStyle(
                      color: r.sleepMinutes == null
                          ? theme.disabledColor
                          : AppColors.workoutA,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '${formatThousands(r.volumeKg.round())} kg · ${r.sets} séries',
                  style: const TextStyle(
                    color: AppColors.kcal,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        Text(
          'Sono da noite anterior ao treino e volume do dia (carga × repetições). '
          'São só dois números lado a lado: não indicam que um causa o outro.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
