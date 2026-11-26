import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/parse.dart';
import '../../../core/theme.dart';
import '../../shared/ui/dialogs.dart';
import '../../shared/ui/progress_card.dart';
import '../controller/diet_controller.dart';

class DietPage extends ConsumerWidget {
  const DietPage({super.key});

  Future<void> _addMeal(BuildContext context, WidgetRef ref) async {
    final v = await showFieldsDialog(
      context,
      title: 'Nova refeição',
      fields: const [
        FieldSpec('Nome'),
        FieldSpec('Calorias', integer: true, suffix: 'kcal'),
        FieldSpec('Proteína', decimal: true, suffix: 'g'),
      ],
      validate: (v) =>
          v[0].isNotEmpty &&
          int.tryParse(v[1]) != null &&
          (parseDecimal(v[2]) ?? -1) >= 0,
    );
    if (v == null) return;
    await ref
        .read(dietActionsProvider)
        .addMeal(
          name: v[0],
          kcal: int.parse(v[1]),
          proteinG: parseDecimal(v[2])!,
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meals = ref.watch(mealsTodayProvider).value ?? const [];
    final totals = ref.watch(totalsTodayProvider);
    final theme = Theme.of(context);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addMeal(context, ref),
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
                        tooltip: 'Remover refeição',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () =>
                            ref.read(dietActionsProvider).deleteMeal(m.id),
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
