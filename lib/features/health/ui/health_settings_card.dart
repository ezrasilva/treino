import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/health/health_models.dart';
import '../controller/health_controller.dart';

/// Estado da integração com o Health Connect, em Ajustes.
class HealthSettingsCard extends ConsumerWidget {
  const HealthSettingsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final hs = ref.watch(healthControllerProvider);
    final controller = ref.read(healthControllerProvider.notifier);

    final (String title, String detail, Widget? action) = switch (hs.status) {
      null => ('Verificando...', 'Consultando o Health Connect.', null),
      HealthStatus.unavailable => (
        'Indisponível',
        'Este aparelho não oferece o Health Connect.',
        null,
      ),
      HealthStatus.needsInstall => (
        'Health Connect não instalado',
        'Instale ou atualize o Health Connect pela loja de apps e volte aqui.',
        FilledButton.tonal(
          onPressed: controller.refresh,
          child: const Text('Verificar de novo'),
        ),
      ),
      HealthStatus.noPermission => (
        'Sem permissão',
        'Falta permitir a leitura de passos, sono e frequência cardíaca. '
            'O app continua funcionando sem isso.',
        FilledButton(
          onPressed: controller.connect,
          child: const Text('Conectar ao Health Connect'),
        ),
      ),
      HealthStatus.ready => (
        'Conectado',
        hs.lastSyncAt == null
            ? 'Pronto para ler.'
            : 'Última sincronização às ${_hhmm(hs.lastSyncAt!)}'
                  '${hs.failures > 0 ? ' (${hs.failures} dias falharam; tento de novo na próxima vez)' : ''}.',
        FilledButton.tonal(
          onPressed: hs.syncing ? null : controller.refresh,
          child: Text(hs.syncing ? 'Sincronizando...' : 'Sincronizar agora'),
        ),
      ),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Saúde (Health Connect)',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(title, style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(detail, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 8),
            Text(
              'Somente leitura de passos, sono e frequência cardíaca, vindos do '
              'Samsung Health. Os dados ficam só neste aparelho e não são '
              'enviados a lugar nenhum.',
              style: theme.textTheme.bodySmall,
            ),
            if (action != null) ...[const SizedBox(height: 12), action],
          ],
        ),
      ),
    );
  }

  String _hhmm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}
