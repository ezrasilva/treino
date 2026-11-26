import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/db/app_database.dart';
import '../controller/exercises_controller.dart';

/// Créditos exigidos pela licença CC-BY-SA dos dados de exercícios do wger.
class CreditsPage extends ConsumerWidget {
  const CreditsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final credited = <Exercise>[
      for (final e in ref.watch(exercisesProvider).value ?? const <Exercise>[])
        if (e.attribution != null) e,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Créditos dos exercícios')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'Nomes, categorias, equipamentos e imagens dos exercícios vêm do '
                'projeto wger (https://wger.de), sob licenças Creative Commons '
                'Atribuição-CompartilhaIgual (CC-BY-SA 3 ou 4) ou CC0, definidas '
                'por exercício. O autor e a licença de cada um estão listados '
                'abaixo e na tela de detalhes do exercício.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ),
          for (final e in credited)
            Card(
              child: ListTile(
                title: Text(
                  e.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(e.attribution!),
              ),
            ),
        ],
      ),
    );
  }
}
