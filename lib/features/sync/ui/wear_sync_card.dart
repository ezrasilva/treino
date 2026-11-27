import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../controller/wear_sync_controller.dart';

/// Estado da sincronização com o relógio, em Ajustes.
class WearSyncCard extends ConsumerWidget {
  const WearSyncCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final st = ref.watch(wearSyncControllerProvider);
    final controller = ref.read(wearSyncControllerProvider.notifier);

    String two(int n) => n.toString().padLeft(2, '0');
    final when = st.lastSyncAt == null
        ? 'ainda não sincronizou'
        : 'última verificação às ${two(st.lastSyncAt!.hour)}:${two(st.lastSyncAt!.minute)}';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Relógio',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'As séries registradas no relógio chegam aqui sozinhas, sem '
              'duplicar. O plano de treino daqui vai para o relógio.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            Text(
              '$when · ${st.receivedThisSession} séries recebidas nesta sessão',
              style: theme.textTheme.bodySmall,
            ),
            if (st.waiting > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '${st.waiting} séries do relógio aguardam (o exercício não '
                  'existe mais aqui).',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: st.busy ? null : controller.syncNow,
              child: Text(st.busy ? 'Sincronizando...' : 'Sincronizar agora'),
            ),
          ],
        ),
      ),
    );
  }
}
