import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/dates.dart';
import '../../shared/ui/dialogs.dart';
import '../controller/server_controller.dart';

/// Ajustes > Servidor: URL, token e estado da última sincronização.
class ServerCard extends ConsumerWidget {
  const ServerCard({super.key});

  Future<void> _configure(
    BuildContext context,
    WidgetRef ref,
    ServerConfig c,
  ) async {
    final v = await showFieldsDialog(
      context,
      title: 'Servidor do Treino',
      fields: [
        FieldSpec('URL (https://...)', initial: c.baseUrl),
        FieldSpec('Token do app', initial: c.token, obscure: true),
      ],
      validate: (v) {
        if (v[0].isEmpty && v[1].isEmpty) return true; // limpar a configuração
        final u = Uri.tryParse(v[0].trim());
        return u != null &&
            u.scheme == 'https' &&
            u.host.isNotEmpty &&
            v[1].trim().length >= 32;
      },
    );
    if (v == null) return;
    await ref
        .read(serverControllerProvider.notifier)
        .saveConfig(baseUrl: v[0], token: v[1]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(serverControllerProvider);
    final c = st.config;
    final theme = Theme.of(context);
    final status = st.status;
    final last = status.lastOkAt;
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.cloud_sync_rounded),
            title: const Text('Servidor (Claude)'),
            subtitle: Text(
              c.isConfigured
                  ? c.baseUrl
                  : 'Não configurado. Toque para informar a URL e o token.',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _configure(context, ref, c),
          ),
          if (c.isConfigured) ...[
            SwitchListTile(
              title: const Text('Enviar a semana automaticamente'),
              subtitle: const Text(
                'Ao abrir o app, manda o relatório da semana que acabou.',
              ),
              value: c.autoSend,
              onChanged: (v) =>
                  ref.read(serverControllerProvider.notifier).setAutoSend(v),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  [
                    last == null
                        ? 'Nenhuma sincronização ainda.'
                        : 'Última sincronização: ${shortDate(dayKey(last))} ${last.hour.toString().padLeft(2, '0')}:${last.minute.toString().padLeft(2, '0')}',
                    if (status.pending > 0)
                      'Na fila para enviar: ${status.pending}.',
                    if (status.lastMessage != null) status.lastMessage!,
                  ].join('\n'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: status.problem ? theme.colorScheme.error : null,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: st.busy
                        ? null
                        : () async {
                            final msg = await ref
                                .read(serverControllerProvider.notifier)
                                .sendReport();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context)
                                .showSnackBar(SnackBar(content: Text(msg)));
                          },
                    icon: const Icon(Icons.cloud_upload_rounded),
                    label: const Text('Enviar semana passada'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await ref
                          .read(serverControllerProvider.notifier)
                          .refreshProposal();
                      if (!context.mounted) return;
                      final s = ref.read(serverControllerProvider);
                      if (s.proposal != null) {
                        context.push('/programa');
                      } else if (s.message != null) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(s.message!)));
                      }
                    },
                    icon: const Icon(Icons.download_rounded),
                    label: const Text('Buscar proposta'),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
