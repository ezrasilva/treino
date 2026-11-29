import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/parse.dart';
import '../../../core/theme.dart';
import '../../health/ui/health_settings_card.dart';
import '../../insights/controller/insights_controller.dart';
import '../../insights/ui/ai_config_dialog.dart';
import '../../server/ui/server_card.dart';
import '../../sync/ui/wear_sync_card.dart';
import '../../shared/ui/dialogs.dart';
import '../../shared/ui/progress_card.dart';
import '../controller/goals_controller.dart';
import '../controller/rest_controller.dart';
import 'theme_sheet.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  Future<void> _editGoal(
    BuildContext context, {
    required String title,
    required String label,
    required String suffix,
    required int current,
    required Future<void> Function(int) onSave,
  }) async {
    final v = await showFieldsDialog(
      context,
      title: title,
      fields: [
        FieldSpec(label, integer: true, suffix: suffix, initial: '$current'),
      ],
      validate: (v) => (int.tryParse(v[0]) ?? 0) > 0,
    );
    if (v != null) await onSave(int.parse(v[0]));
  }

  Future<void> _editProtein(
    BuildContext context,
    Goals goals,
    GoalsController controller,
  ) async {
    final v = await showFieldsDialog(
      context,
      title: 'Meta de proteína',
      fields: [
        FieldSpec(
          'Por kg de peso (usual 1,6 a 2,0)',
          decimal: true,
          suffix: 'g/kg',
          initial: goals.proteinPerKg == null
              ? ''
              : formatNumber(goals.proteinPerKg!),
        ),
        FieldSpec(
          'Ou gramas fixas por dia',
          integer: true,
          suffix: 'g',
          initial: goals.proteinPerKg == null ? '${goals.proteinG}' : '',
        ),
      ],
      validate: (v) {
        final perKg = parseDecimal(v[0]);
        if (v[0].isNotEmpty) {
          return perKg != null && perKg >= 1.0 && perKg <= 3.0;
        }
        return (int.tryParse(v[1]) ?? 0) > 0;
      },
    );
    if (v == null) return;
    if (v[0].isNotEmpty) {
      await controller.setProteinPerKg(parseDecimal(v[0])!);
    } else {
      await controller.setProteinG(int.parse(v[1]));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = ref.watch(goalsProvider);
    final controller = ref.read(goalsProvider.notifier);
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const PageHeader(title: 'Ajustes'),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                      child: Text(
                        'Metas diárias',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.local_fire_department_rounded,
                        color: AppColors.kcal,
                      ),
                      title: const Text('Calorias'),
                      trailing: Text(
                        '${goals.kcal} kcal',
                        style: theme.textTheme.titleMedium,
                      ),
                      onTap: () => _editGoal(
                        context,
                        title: 'Meta de calorias',
                        label: 'Calorias',
                        suffix: 'kcal',
                        current: goals.kcal,
                        onSave: controller.setKcal,
                      ),
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.egg_alt_rounded,
                        color: AppColors.protein,
                      ),
                      title: const Text('Proteína'),
                      subtitle: Text(
                        goals.proteinFromWeight
                            ? '${formatNumber(goals.proteinPerKg!)} g/kg × ${formatNumber(goals.weightKg!)} kg (último peso)'
                            : goals.proteinPerKg != null
                            ? 'Registre seu peso para usar g/kg'
                            : 'Toque para definir em g/kg (usual: 1,6 a 2,0)',
                      ),
                      trailing: Text(
                        '${goals.proteinG} g',
                        style: theme.textTheme.titleMedium,
                      ),
                      onTap: () => _editProtein(context, goals, controller),
                    ),
                  ],
                ),
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.event_note_rounded),
                title: const Text('Programa de treino'),
                subtitle: const Text('Semana, blocos e importar arquivo'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/programa'),
              ),
            ),
            const HealthSettingsCard(),
            const WearSyncCard(),
            const ServerCard(),
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.auto_awesome_rounded,
                  color: AppColors.kcal,
                ),
                title: const Text('IA das sugestões da semana'),
                subtitle: Text(
                  ref.watch(aiConfigProvider).isConfigured
                      ? 'Configurada: ${ref.watch(aiConfigProvider).model}'
                      : 'Sem chave: o app usa regras locais. Toque para configurar.',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => editAiConfig(context, ref),
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.timer_rounded,
                  color: AppColors.workoutA,
                ),
                title: const Text('Descanso entre séries'),
                subtitle: const Text(
                  'Padrão para todos os exercícios; cada exercício pode ter o seu '
                  'no editor do plano. O relógio usa estes tempos.',
                ),
                trailing: Text(
                  formatRest(ref.watch(defaultRestProvider)),
                  style: theme.textTheme.titleMedium,
                ),
                onTap: () async {
                  final v = await showFieldsDialog(
                    context,
                    title: 'Descanso padrão',
                    fields: [
                      FieldSpec(
                        'Segundos ($minRestSeconds a $maxRestSeconds)',
                        integer: true,
                        suffix: 's',
                        initial: '${ref.read(defaultRestProvider)}',
                      ),
                    ],
                    validate: (v) {
                      final n = int.tryParse(v[0]);
                      return n != null &&
                          n >= minRestSeconds &&
                          n <= maxRestSeconds;
                    },
                  );
                  if (v != null) {
                    await ref
                        .read(defaultRestProvider.notifier)
                        .setSeconds(int.parse(v[0]));
                  }
                },
              ),
            ),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.edit_calendar_rounded),
                    title: const Text('Planos de treino'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push('/planos'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.list_alt_rounded),
                    title: const Text('Biblioteca de exercícios'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push('/exercicios'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.favorite_outline_rounded),
                    title: const Text('Créditos dos exercícios'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push('/creditos'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.info_outline_rounded),
                    title: const Text('Sobre e fontes dos dados'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push('/sobre'),
                  ),
                ],
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Aparência',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const ThemeSelector(),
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
