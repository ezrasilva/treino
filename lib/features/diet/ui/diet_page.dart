import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/parse.dart';
import '../../../core/theme.dart';
import '../../shared/ui/progress_card.dart';
import '../controller/diet_controller.dart';
import 'favorites_sheet.dart';
import 'manual_meal.dart';
import 'weekly_summary_card.dart';

class DietPage extends ConsumerWidget {
  const DietPage({super.key});

  /// Como lançar: busca, código de barras, favoritas ou manual (sempre disponível).
  void _openAddSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        Widget option(
          IconData icon,
          String title,
          String subtitle,
          VoidCallback onTap,
        ) {
          return ListTile(
            leading: Icon(icon),
            title: Text(title),
            subtitle: Text(subtitle),
            onTap: () {
              Navigator.of(sheetContext).pop();
              onTap();
            },
          );
        }

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              option(
                Icons.search_rounded,
                'Buscar alimento',
                'TACO e produtos já consultados, com a porção em gramas',
                () => context.push('/dieta/buscar'),
              ),
              option(
                Icons.qr_code_scanner_rounded,
                'Escanear código de barras',
                'Produtos embalados (Open Food Facts)',
                () => context.push('/dieta/escanear'),
              ),
              option(
                Icons.star_rounded,
                'Favoritas',
                'Relançar uma refeição salva',
                () => showFavoritesSheet(context),
              ),
              option(
                Icons.edit_rounded,
                'Lançar manualmente',
                'Nome, calorias e proteína',
                () => addManualMeal(context, ref),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meals = ref.watch(mealsTodayProvider).value ?? const [];
    final totals = ref.watch(totalsTodayProvider);
    final theme = Theme.of(context);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddSheet(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Refeição'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          children: [
            const PageHeader(title: 'Dieta', subtitle: 'Refeições de hoje'),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 24,
                  horizontal: 8,
                ),
                child: MacroRings(totals: totals),
              ),
            ),
            if (meals.isEmpty)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Center(
                  child: Text(
                    'Nenhuma refeição hoje.',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ),
              ),
            for (final m in meals)
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 8, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.name,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Text(
                                  '${m.kcal} kcal',
                                  style: const TextStyle(
                                    color: AppColors.kcal,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  '${formatNumber(m.proteinG)} g prot',
                                  style: const TextStyle(
                                    color: AppColors.protein,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Salvar como favorita',
                        icon: const Icon(Icons.star_outline_rounded),
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          await ref.read(dietActionsProvider).favoriteMeal(m);
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text('${m.name} salva nas favoritas.'),
                            ),
                          );
                        },
                      ),
                      IconButton(
                        tooltip: 'Remover refeição',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () =>
                            ref.read(dietActionsProvider).deleteMeal(m.id),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 6),
            const WeeklySummaryCard(),
          ],
        ),
      ),
    );
  }
}
