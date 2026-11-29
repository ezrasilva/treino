import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../data/providers.dart';
import '../../../report/treino_report.dart';
import '../../server/controller/server_controller.dart';
import '../../settings/controller/goals_controller.dart';

/// Relatório da semana: 0 = esta semana (até hoje), 1 = semana passada.
final reportProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, int>((ref, weeksAgo) {
      final goals = ref.read(goalsProvider);
      return ref
          .read(reportServiceProvider)
          .build(
            kcalGoal: goals.kcal,
            proteinGoalG: goals.proteinG,
            weeksAgo: weeksAgo,
          );
    });

/// Relatório semanal (`treino-report/1`): copiar ou compartilhar (por exemplo, para o app do Claude).
class ReportPage extends ConsumerStatefulWidget {
  const ReportPage({super.key});

  @override
  ConsumerState<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends ConsumerState<ReportPage> {
  int _weeksAgo = 1; // o relatório útil é o da semana que acabou

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Relatório copiado.')));
  }

  Future<void> _shareText(String text, String weekId) => SharePlus.instance
      .share(ShareParams(text: text, subject: 'Relatório Treino $weekId'));

  Future<void> _shareFile(String text, String weekId) async {
    final dir = await Directory.systemTemp.createTemp('treino-report');
    final file = File('${dir.path}/treino-report-$weekId.json');
    await file.writeAsString(text);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/json')],
        subject: 'Relatório Treino $weekId',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(reportProvider(_weeksAgo));
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Relatório da semana')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 1, label: Text('Semana passada')),
                ButtonSegment(value: 0, label: Text('Esta semana')),
              ],
              selected: {_weeksAgo},
              onSelectionChanged: (s) => setState(() => _weeksAgo = s.first),
            ),
            const SizedBox(height: 12),
            async.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => Text('Não foi possível gerar o relatório: $e'),
              data: (r) {
                final text = reportToJson(r);
                final errors = validateReport(r);
                final weekId = r['weekId'] as String;
                final sessions = (r['sessions'] as List).length;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$weekId · ${(r['period'] as Map)['from']} a ${(r['period'] as Map)['to']}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '$sessions sessão(ões) com séries registradas. Só números reais do app; o que não existe fica vazio.',
                      style: theme.textTheme.bodySmall,
                    ),
                    if (errors.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Relatório fora do formato: ${errors.join('; ')}',
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => _copy(text),
                      icon: const Icon(Icons.copy_rounded),
                      label: const Text('Copiar relatório'),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.tonalIcon(
                      onPressed: ref.watch(serverControllerProvider).busy
                          ? null
                          : () async {
                              final msg = await ref
                                  .read(serverControllerProvider.notifier)
                                  .sendReport(weeksAgo: _weeksAgo);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(SnackBar(content: Text(msg)));
                            },
                      icon: const Icon(Icons.cloud_upload_rounded),
                      label: const Text('Enviar ao servidor'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => _shareText(text, weekId),
                      icon: const Icon(Icons.share_rounded),
                      label: const Text('Compartilhar como texto'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => _shareFile(text, weekId),
                      icon: const Icon(Icons.attach_file_rounded),
                      label: const Text('Compartilhar como arquivo (.json)'),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: SelectableText(
                          text,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
