import 'package:flutter/material.dart';

import '../../../data/db/app_database.dart';

/// Detalhe do exercício: imagem (se houver) e crédito de autor/licença.
Future<void> showExerciseInfo(BuildContext context, Exercise e) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _ExerciseInfo(exercise: e),
  );
}

class _ExerciseInfo extends StatelessWidget {
  const _ExerciseInfo({required this.exercise});

  final Exercise exercise;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final parts = [
      exercise.muscleGroup,
      exercise.equipment,
    ].whereType<String>().toList();
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (exercise.imageRef != null)
              Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: ColoredBox(
                    color: Colors.white,
                    child: Image.asset(
                      exercise.imageRef!,
                      height: 240,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Text(
              exercise.name,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            if (parts.isNotEmpty) Text(parts.join(' · ')),
            if (exercise.attribution != null) ...[
              const SizedBox(height: 16),
              Text('Créditos', style: theme.textTheme.titleSmall),
              const SizedBox(height: 4),
              SelectableText(
                exercise.attribution!,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
