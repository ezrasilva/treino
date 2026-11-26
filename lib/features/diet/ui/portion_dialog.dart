import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/parse.dart';
import '../../../core/theme.dart';
import '../../../data/db/app_database.dart';
import '../controller/diet_controller.dart';
import '../food_logic.dart';

/// Pergunta a porção em gramas, mostrando kcal e proteína calculadas na hora.
/// Devolve os gramas ou null se cancelado.
Future<double?> askPortion(BuildContext context, Food food) {
  return showDialog<double>(
    context: context,
    builder: (_) => _PortionDialog(food: food),
  );
}

/// Pergunta a porção e lança a refeição de hoje. Devolve true se lançou.
Future<bool> addFoodAsMeal(
  BuildContext context,
  WidgetRef ref,
  Food food,
) async {
  final grams = await askPortion(context, food);
  if (grams == null) return false;
  final p = portionFor(
    kcal100g: food.kcal100g,
    protein100g: food.protein100g,
    grams: grams,
  );
  await ref
      .read(dietActionsProvider)
      .addMeal(
        name: mealNameFor(food.name, grams, unit: unitOf(food)),
        kcal: p.kcal,
        proteinG: p.proteinG,
      );
  return true;
}

class _PortionDialog extends StatefulWidget {
  const _PortionDialog({required this.food});

  final Food food;

  @override
  State<_PortionDialog> createState() => _PortionDialogState();
}

class _PortionDialogState extends State<_PortionDialog> {
  final _controller = TextEditingController(text: '100');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double? get _grams {
    final g = parseDecimal(_controller.text);
    return (g != null && g > 0 && g <= 5000) ? g : null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final f = widget.food;
    final g = _grams;
    final p = g == null
        ? null
        : portionFor(
            kcal100g: f.kcal100g,
            protein100g: f.protein100g,
            grams: g,
          );

    return AlertDialog(
      title: Text(f.name),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${sourceLabel(f)} · por 100 ${unitOf(f)}: ${formatNumber(f.kcal100g)} kcal, '
            '${formatNumber(f.protein100g)} g de proteína',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
            decoration: InputDecoration(
              labelText: 'Porção',
              suffixText: unitOf(f),
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) {
              if (g != null) Navigator.of(context).pop(g);
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Text(
                p == null ? '—' : '${p.kcal} kcal',
                style: const TextStyle(
                  color: AppColors.kcal,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
              const SizedBox(width: 16),
              Text(
                p == null ? '—' : '${formatNumber(p.proteinG)} g prot',
                style: const TextStyle(
                  color: AppColors.protein,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: g == null ? null : () => Navigator.of(context).pop(g),
          child: const Text('Adicionar'),
        ),
      ],
    );
  }
}
