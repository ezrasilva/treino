import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/dates.dart';
import '../../../core/parse.dart';
import '../../../core/theme.dart';
import '../../../data/db/app_database.dart';
import '../../shared/ui/progress_card.dart';
import '../../health/ui/health_history_section.dart';
import '../controller/history_controller.dart';

class HistoryPage extends ConsumerWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weights = ref.watch(weightHistoryProvider).value ?? const [];
    final loads = ref.watch(maxLoadsProvider).value ?? const [];
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const PageHeader(title: 'Histórico'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Peso',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (weights.length < 2)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: Text(
                            weights.isEmpty
                                ? 'Registre seu peso na aba Hoje.'
                                : 'Registre mais um dia para ver o gráfico.',
                          ),
                        ),
                      )
                    else
                      _WeightChart(weights: weights),
                  ],
                ),
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.insights_rounded,
                  color: AppColors.workoutA,
                ),
                title: const Text('Resumo da semana'),
                subtitle: const Text('Números dos últimos 7 dias e sugestões'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/semana'),
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.ios_share_rounded,
                  color: AppColors.workoutA,
                ),
                title: const Text('Relatório da semana'),
                subtitle: const Text('Copiar ou compartilhar (app do Claude)'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/relatorio'),
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.straighten_rounded,
                  color: AppColors.workoutA,
                ),
                title: const Text('Medidas com fita'),
                subtitle: const Text('Braço, antebraço e coxa'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/medidas'),
              ),
            ),
            const HealthHistorySection(),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                      child: Text(
                        'Carga máxima por exercício',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (loads.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: Text('Nenhuma série registrada ainda.'),
                      ),
                    for (final l in loads)
                      ListTile(
                        title: Text(l.exerciseName),
                        subtitle: Text('${l.reps} reps · ${shortDate(l.date)}'),
                        trailing: Text(
                          '${formatNumber(l.maxKg)} kg',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppColors.kcal,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeightChart extends StatelessWidget {
  const _WeightChart({required this.weights});

  final List<WeightEntry> weights;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final first = DateTime.parse(weights.first.date);
    final spots = [
      for (final w in weights)
        FlSpot(
          DateTime.parse(w.date).difference(first).inDays.toDouble(),
          w.kg,
        ),
    ];
    final kgs = weights.map((w) => w.kg);
    final minKg = kgs.reduce((a, b) => a < b ? a : b);
    final maxKg = kgs.reduce((a, b) => a > b ? a : b);
    final pad = (maxKg - minKg) < 1 ? 1.0 : (maxKg - minKg) * 0.2;
    final maxX = spots.last.x;
    final delta = weights.last.kg - weights.first.kg;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${formatNumber(weights.last.kg)} kg',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '${delta >= 0 ? '+' : '−'}${formatNumber(delta.abs())} kg desde ${shortDate(weights.first.date)}',
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 190,
          child: LineChart(
            LineChartData(
              minX: 0,
              maxX: maxX,
              minY: minKg - pad,
              maxY: maxKg + pad,
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) => FlLine(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
                  strokeWidth: 1,
                ),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 40,
                    getTitlesWidget: (v, meta) {
                      if (v == meta.min || v == meta.max) {
                        return const SizedBox.shrink();
                      }
                      return Text(
                        formatNumber(double.parse(v.toStringAsFixed(1))),
                        style: TextStyle(fontSize: 11, color: muted),
                      );
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    interval: maxX == 0 ? 1 : maxX,
                    getTitlesWidget: (v, meta) => Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        shortDate(dayKey(first.add(Duration(days: v.round())))),
                        style: TextStyle(fontSize: 11, color: muted),
                      ),
                    ),
                  ),
                ),
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  isCurved: true,
                  curveSmoothness: 0.25,
                  preventCurveOverShooting: true,
                  color: AppColors.weight,
                  barWidth: 4,
                  dotData: FlDotData(
                    getDotPainter: (spot, percent, bar, index) =>
                        FlDotCirclePainter(
                          radius: 4,
                          color: AppColors.weight,
                          strokeWidth: 2,
                          strokeColor: theme.colorScheme.surface,
                        ),
                  ),
                  belowBarData: BarAreaData(
                    show: true,
                    color: AppColors.weight.withValues(alpha: 0.15),
                  ),
                ),
              ],
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  getTooltipItems: (touched) => [
                    for (final t in touched)
                      LineTooltipItem(
                        '${formatNumber(t.y)} kg\n${shortDate(dayKey(first.add(Duration(days: t.x.round()))))}',
                        const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
