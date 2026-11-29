import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/dates.dart';
import '../../../core/parse.dart';
import '../../../data/repo/measurement_repo.dart';
import '../../shared/ui/dialogs.dart';
import '../controller/measurements_controller.dart';

/// Medidas com fita: braço, antebraço e coxa, esquerdo e direito, relaxado e contraído.
class MeasurementsPage extends ConsumerWidget {
  const MeasurementsPage({super.key});

  Future<void> _add(
    BuildContext context,
    WidgetRef ref,
    String site,
    String side,
    String state,
    double? last,
  ) async {
    final cm = await askDecimal(
      context,
      title:
          '${measurementSites[site]} ${measurementSides[side]!.toLowerCase()}, '
          '${measurementStates[state]!.toLowerCase()}',
      label: 'Medida',
      suffix: 'cm',
      initial: last == null ? '' : formatNumber(last),
    );
    if (cm == null) return;
    if (cm > 300) return;
    await ref.read(measurementActionsProvider).add(site, side, state, cm);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(measurementsProvider).value ?? const [];
    final latest = latestByKey(all);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Medidas com fita')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Meça a cada 2 semanas, de manhã, no mesmo ponto. Toque em um valor para lançar a medida de hoje.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            for (final site in measurementSites.entries)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        site.value,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final side in measurementSides.entries)
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            SizedBox(width: 76, child: Text(side.value)),
                            for (final st in measurementStates.entries)
                              ActionChip(
                                label: Text(
                                  '${st.value}: ${_value(latest[measurementKey(site.key, side.key, st.key)])}',
                                ),
                                onPressed: () => _add(
                                  context,
                                  ref,
                                  site.key,
                                  side.key,
                                  st.key,
                                  latest[measurementKey(
                                        site.key,
                                        side.key,
                                        st.key,
                                      )]
                                      ?.cm,
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Text('Histórico', style: theme.textTheme.titleMedium),
            if (all.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Nenhuma medida lançada ainda.'),
              ),
            for (final m in all)
              ListTile(
                dense: true,
                title: Text(
                  '${measurementSites[m.site]} ${measurementSides[m.side]!.toLowerCase()}, '
                  '${measurementStates[m.state]!.toLowerCase()}: ${formatNumber(m.cm)} cm',
                ),
                subtitle: Text(shortDate(m.date)),
                trailing: IconButton(
                  tooltip: 'Remover',
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () async {
                    final ok = await confirmDialog(
                      context,
                      title: 'Remover medida?',
                      message: 'Esta medida será apagada.',
                      confirmLabel: 'Remover',
                    );
                    if (ok) {
                      await ref.read(measurementActionsProvider).delete(m.id);
                    }
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String _value(dynamic m) =>
    m == null ? '—' : '${formatNumber(m.cm as double)} cm';
