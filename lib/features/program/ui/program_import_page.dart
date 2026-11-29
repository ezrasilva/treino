import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/dates.dart';
import '../../../data/providers.dart';
import '../../../program/exercise_match.dart';
import '../../../program/program_plan.dart';
import '../../plans/ui/exercise_picker.dart';
import '../../server/controller/server_controller.dart';
import '../controller/program_import_controller.dart';

/// Importar programa: arquivo `.json`, texto colado ou compartilhado de outro app.
/// Sempre passa pela prévia; nada é gravado antes de "Confirmar".
class ProgramImportPage extends ConsumerStatefulWidget {
  const ProgramImportPage({super.key, this.sharedText, this.proposalId});

  /// Proposta do Claude (id no servidor): depois de confirmar, o servidor é avisado.
  final int? proposalId;

  /// Texto recebido por compartilhamento (abre direto na prévia).
  final String? sharedText;

  @override
  ConsumerState<ProgramImportPage> createState() => _ProgramImportPageState();
}

class _ProgramImportPageState extends ConsumerState<ProgramImportPage> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      final c = ref.read(programImportProvider.notifier)..reset();
      final t = widget.sharedText;
      if (t != null && t.trim().isNotEmpty) c.loadText(t);
    });
  }

  Future<void> _pickFile() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (file == null) return;
    final size = await file.length();
    if (size != null && size > 256 * 1024) {
      ref.read(programImportProvider.notifier).tooLarge();
      return;
    }
    await ref
        .read(programImportProvider.notifier)
        .loadBytes(await file.readAsBytes());
  }

  Future<void> _paste() async {
    final c = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Colar o programa'),
        content: TextField(
          controller: c,
          maxLines: 8,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: '{ "schema": "treino-program/1", ... }',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(c.text),
            child: const Text('Ler'),
          ),
        ],
      ),
    );
    c.dispose();
    if (text != null && text.trim().isNotEmpty) {
      await ref.read(programImportProvider.notifier).loadText(text);
    }
  }

  Future<void> _pickDate(String current) async {
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime.parse(current),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d != null) {
      ref.read(programImportProvider.notifier).setStartDate(dayKey(d));
    }
  }

  Future<void> _confirm() async {
    try {
      final id = await ref.read(programImportProvider.notifier).confirm();
      if (id == null || !mounted) return;
      var msg = 'Programa importado e ativo.';
      final pid = widget.proposalId;
      if (pid != null) {
        // Só avisa o servidor DEPOIS de gravar (a ativação é sempre sua).
        final ok = await ref
            .read(serverControllerProvider.notifier)
            .ackProposal(id: pid, applied: true);
        if (!ok) {
          msg = 'Programa ativo. Não consegui avisar o servidor agora; tento de novo na próxima abertura.';
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      context.go('/programa');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Não foi possível importar: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(programImportProvider);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Importar programa')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!st.hasPreview) ...[
              Text(
                'O arquivo é só dado: nada nele é executado. Você verá uma prévia e confirma antes de qualquer mudança. '
                'Seu histórico de séries, refeições, pesos e medidas não é alterado.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _pickFile,
                icon: const Icon(Icons.folder_open_rounded),
                label: const Text('Escolher arquivo (.json)'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _paste,
                icon: const Icon(Icons.content_paste_rounded),
                label: const Text('Colar texto'),
              ),
            ],
            if (st.errors.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Card(
                  color: theme.colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Arquivo recusado (nada foi gravado)',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: theme.colorScheme.onErrorContainer,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (final e in st.errors)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              '• $e',
                              style: TextStyle(
                                color: theme.colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            if (st.hasPreview) ..._preview(context, st),
          ],
        ),
      ),
    );
  }

  List<Widget> _preview(BuildContext context, ProgramImportState st) {
    final p = st.program!;
    final theme = Theme.of(context);
    final startMonday = mondayOf(parseDay(st.startDate!));
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                p.name,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${p.sessions.length} sessões · ${p.exerciseCount} exercícios · ${p.weeks} semanas',
                style: theme.textTheme.bodyLarge,
              ),
              for (final b in p.blocks)
                Text(
                  'Bloco ${b.id}: semanas ${b.weeks.first}–${b.weeks.last}'
                  '${b.focus == null ? '' : ' · ${b.focus}'}',
                  style: theme.textTheme.bodySmall,
                ),
              if (p.deload != null)
                Text(
                  'Deload nas semanas ${p.deload!.weeks.join(', ')}',
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ),
        ),
      ),
      Card(
        child: ListTile(
          leading: const Icon(Icons.event_rounded),
          title: Text('Início: ${shortDate(st.startDate!)}'),
          subtitle: Text(
            'A semana 1 é a que contém esta data (começa em ${shortDate(dayString(startMonday))}).',
          ),
          trailing: const Icon(Icons.edit_calendar_rounded),
          onTap: () => _pickDate(st.startDate!),
        ),
      ),
      if (st.alreadyActive)
        Card(
          color: theme.colorScheme.secondaryContainer,
          child: const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Este arquivo já é o programa ativo. Reimportar não muda nada.',
            ),
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
        child: Text(
          st.unresolvedCount == 0
              ? 'Exercícios: todos associados'
              : 'Exercícios: ${st.unresolvedCount} sem correspondência — escolha um da biblioteca ou crie um novo',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      for (final m in st.matches)
        _MatchTile(match: m, state: st, onPick: _pickOther),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () {
                ref.read(programImportProvider.notifier).reset();
                context.pop();
              },
              child: const Text('Cancelar'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton(
              onPressed: st.canConfirm ? _confirm : null,
              child: st.busy
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Confirmar'),
            ),
          ),
        ],
      ),
    ];
  }

  Future<void> _pickOther(String programName) async {
    final id = await pickExercise(context);
    if (id != null) {
      ref.read(programImportProvider.notifier).choose(programName, id);
    }
  }
}

class _MatchTile extends ConsumerWidget {
  const _MatchTile({
    required this.match,
    required this.state,
    required this.onPick,
  });

  final ExerciseMatch match;
  final ProgramImportState state;
  final Future<void> Function(String programName) onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final id = state.resolved(match);
    final names = {
      for (final e in ref.watch(_libraryProvider).value ?? const [])
        e.id: e.name,
    };
    final auto = match.kind != MatchKind.unresolved;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  id == null
                      ? Icons.help_outline_rounded
                      : Icons.check_circle_rounded,
                  color: id == null
                      ? theme.colorScheme.error
                      : theme.colorScheme.primary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    match.programName,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            if (id != null)
              Padding(
                padding: const EdgeInsets.only(left: 28, top: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${auto ? (match.kind == MatchKind.exact ? 'Mesmo nome' : 'Escolha lembrada') : 'Escolhido'}: ${names[id] ?? '#$id'}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    if (!auto)
                      TextButton(
                        onPressed: () => onPick(match.programName),
                        child: const Text('Trocar'),
                      ),
                  ],
                ),
              ),
            if (id == null) ...[
              if (match.candidates.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 28, top: 4),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final c in match.candidates)
                        ActionChip(
                          label: Text(c.name),
                          onPressed: () => ref
                              .read(programImportProvider.notifier)
                              .choose(match.programName, c.id),
                        ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(left: 20),
                child: TextButton.icon(
                  onPressed: () => onPick(match.programName),
                  icon: const Icon(Icons.search_rounded, size: 18),
                  label: Text(
                    match.candidates.isEmpty
                        ? 'Buscar na biblioteca ou criar novo'
                        : 'Outro exercício ou criar novo',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

final _libraryProvider = StreamProvider(
  (ref) => ref.watch(exerciseRepoProvider).watchAll(),
);
