import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/parse.dart';
import '../../shared/ui/dialogs.dart';
import '../controller/diet_controller.dart';

/// Lançamento manual de refeição (sempre disponível). [name] pré-preenche o nome.
Future<void> addManualMeal(
  BuildContext context,
  WidgetRef ref, {
  String name = '',
}) async {
  final v = await showFieldsDialog(
    context,
    title: 'Nova refeição',
    fields: [
      FieldSpec('Nome', initial: name),
      const FieldSpec('Calorias', integer: true, suffix: 'kcal'),
      const FieldSpec('Proteína', decimal: true, suffix: 'g'),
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
