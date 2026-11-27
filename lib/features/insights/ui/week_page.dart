import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/dates.dart';
import '../../shared/ui/progress_card.dart';
import '../../../insights/week_report.dart';
import '../controller/insights_controller.dart';
import 'ai_config_dialog.dart';

/// Aviso fixo (exigido pela fase): sugestões automáticas não substituem profissional.
const insightsDisclaimer =
    'Sugestões automáticas não substituem nutricionista nem profissional de educação física, '
    'e podem errar. Use como apoio e confira sempre os números abaixo.';

String _two(int n) => n.toString().padLeft(2, '0');

class WeekPage extends ConsumerWidget {
  const WeekPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final report = ref.watch(weekReportProvider);
    final st = ref.watch(insightsControllerProvider);
    final config = ref.watch(aiConfigProvider);
    final controller = ref.read(insightsControllerProvider.notifier);
    final numbers = report.value?.toPromptText();
    final result = st.result;
    final outdated =
        result != null && numbers != null && result.basis != numbers;

    Widget card(Widget child) => Card(
      child: Padding(padding: const EdgeInsets.all(20), child: child),
    );
    TextStyle? title() =>
        theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800);

    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          PageHeader(
            title: 'Semana',
            subtitle: report.value == null
                ? null
                : '${shortDate(report.value!.startDay)} a ${shortDate(report.value!.endDay)}',
          ),
          card(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    insightsDisclaimer,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
          card(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Sugestões', style: title()),
                const SizedBox(height: 8),
                if (result == null)
                  Text(
                    'Ainda não há sugestões. Toque em "Gerar" para criar a partir dos números da semana.',
                    style: theme.textTheme.bodyMedium,
                  )
                else ...[
                  SelectableText(
                    result.text,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${result.providerId == 'rules' ? 'Regras locais (sem IA)' : 'IA: ${result.model ?? 'modelo não informado'}'}'
                    ' · gerado em ${_two(result.generatedAt.day)}/${_two(result.generatedAt.month)} '
                    'às ${_two(result.generatedAt.hour)}:${_two(result.generatedAt.minute)}',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (outdated)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'Os números da semana mudaram desde que isto foi gerado. Gere de novo para atualizar.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.tertiary,
                        ),
                      ),
                    ),
                ],
                if (st.error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      '${st.error}${result != null ? ' Mostrando o último resumo gerado.' : ''}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      onPressed: (st.busy || numbers == null)
                          ? null
                          : () => controller.generate(),
                      child: Text(
                        st.busy
                            ? 'Gerando...'
                            : config.isConfigured
                            ? 'Gerar com IA'
                            : 'Gerar (regras locais)',
                      ),
                    ),
                    if (config.isConfigured)
                      OutlinedButton(
                        onPressed: (st.busy || numbers == null)
                            ? null
                            : () => controller.generate(forceRules: true),
                        child: const Text('Usar regras locais'),
                      ),
                  ],
                ),
                if (!config.isConfigured)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      'Para sugestões com IA, coloque a chave do serviço em Ajustes. Sem chave, o app usa regras locais.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
          card(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Números da semana', style: title()),
                const SizedBox(height: 4),
                Text(
                  'É exatamente este texto que as sugestões usam; com IA, é o único conteúdo enviado ao serviço.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                report.when(
                  data: (_) => SelectableText(
                    numbers!,
                    style: theme.textTheme.bodyMedium,
                  ),
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) =>
                      const Text('Não foi possível ler os dados da semana.'),
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => editAiConfig(context, ref),
              icon: const Icon(Icons.tune_rounded),
              label: const Text('Configurar a IA'),
            ),
          ),
        ],
      ),
    );
  }
}
