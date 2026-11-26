import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/parse.dart';
import '../../../core/theme.dart';
import '../controller/diet_controller.dart';

/// Lista de refeições favoritas: um toque relança hoje.
Future<void> showFavoritesSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => const _FavoritesSheet(),
  );
}

class _FavoritesSheet extends ConsumerWidget {
  const _FavoritesSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final favorites = ref.watch(favoritesProvider).value ?? const [];
    final messenger = ScaffoldMessenger.of(context);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.7,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
              child: Text(
                'Favoritas',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (favorites.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Nenhuma favorita ainda. Na lista de refeições de hoje, toque na '
                  'estrela de uma refeição para salvá-la aqui.',
                ),
              ),
            for (final f in favorites)
              Card(
                child: ListTile(
                  title: Text(
                    f.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Row(
                    children: [
                      Text(
                        '${f.kcal} kcal',
                        style: const TextStyle(
                          color: AppColors.kcal,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${formatNumber(f.proteinG)} g prot',
                        style: const TextStyle(
                          color: AppColors.protein,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  onTap: () async {
                    await ref.read(dietActionsProvider).addFavorite(f);
                    messenger.showSnackBar(
                      SnackBar(content: Text('${f.name} adicionado hoje.')),
                    );
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  trailing: IconButton(
                    tooltip: 'Remover favorita',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () =>
                        ref.read(dietActionsProvider).deleteFavorite(f.id),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
