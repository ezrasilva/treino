import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/dates.dart';
import '../../../data/providers.dart';
import '../../../server/server_client.dart';
import '../../server/controller/server_controller.dart';
import '../../shared/ui/dialogs.dart';
import '../../workout/controller/program_controller.dart';

final _archivedCountProvider = FutureProvider.autoDispose<int>((ref) {
  ref.watch(activeProgramProvider); // refaz ao trocar de programa
  return ref.read(programRepoProvider).archivedCount();
});

/// Programa ativo e acesso à importação.
class ProgramPage extends ConsumerWidget {
  const ProgramPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(programViewProvider);
    final archived = ref.watch(_archivedCountProvider).value ?? 0;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Programa de treino')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (ref.watch(serverControllerProvider).proposal case final p?)
              Card(
                color: theme.colorScheme.tertiaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'O Claude propôs um programa',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Nada foi ativado. Veja a prévia e decida: só vale depois que você confirmar.',
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          FilledButton(
                            onPressed: () => context.push(
                              '/programa/importar',
                              extra: ProposalImport(p.id, p.programJson),
                            ),
                            child: const Text('Ver prévia'),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () async {
                              final ok = await confirmDialog(
                                context,
                                title: 'Recusar proposta?',
                                message: 'O Claude será informado de que você recusou. Seu programa atual não muda.',
                                confirmLabel: 'Recusar',
                              );
                              if (ok) {
                                await ref
                                    .read(serverControllerProvider.notifier)
                                    .ackProposal(id: p.id, applied: false);
                              }
                            },
                            child: const Text('Recusar'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            if (view == null)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Nenhum programa ativo. Importe um arquivo de programa para ver a semana, o bloco e o alvo de cada exercício.',
                  ),
                ),
              )
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        view.program.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(view.label, style: theme.textTheme.bodyLarge),
                      Text(
                        'Início em ${shortDate(view.active.row.startDate)} · '
                        '${view.program.sessions.length} sessões · ${view.program.exerciseCount} exercícios',
                        style: theme.textTheme.bodySmall,
                      ),
                      if (view.program.earlyDeloadTriggers.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          'Quando antecipar o deload',
                          style: theme.textTheme.titleSmall,
                        ),
                        for (final t in view.program.earlyDeloadTriggers)
                          Text('• $t', style: theme.textTheme.bodySmall),
                      ],
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () => context.push('/programa/importar'),
              icon: const Icon(Icons.upload_file_rounded),
              label: Text(
                view == null ? 'Importar programa' : 'Importar outro programa',
              ),
            ),
            if (view != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Importar um programa novo arquiva este e mantém todo o seu histórico.'
                  '${archived > 0 ? ' Arquivados: $archived.' : ''}',
                  style: theme.textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
