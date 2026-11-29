import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/dates.dart';
import '../../../data/providers.dart';
import '../../../program/exercise_match.dart';
import '../../../program/program.dart';

/// Importação de um programa `treino-program/1`: ler, validar, mostrar a prévia, casar os
/// exercícios (o usuário confirma cada um) e só então gravar. Cancelar não grava nada.
class ProgramImportState {
  const ProgramImportState({
    this.json,
    this.program,
    this.errors = const [],
    this.matches = const [],
    this.chosen = const {},
    this.startDate,
    this.alreadyActive = false,
    this.busy = false,
    this.done = false,
  });

  final String? json;
  final Program? program;
  final List<String> errors;
  final List<ExerciseMatch> matches;

  /// Nome no arquivo -> id escolhido pelo usuário (só os que não casaram sozinhos).
  final Map<String, int> chosen;
  final String? startDate;

  /// O arquivo é igual ao programa ativo: nada a fazer.
  final bool alreadyActive;
  final bool busy;
  final bool done;

  bool get hasPreview => program != null;

  /// Id final do exercício (casado sozinho ou escolhido), ou nulo se pendente.
  int? resolved(ExerciseMatch m) => m.exerciseId ?? chosen[m.programName];

  int get unresolvedCount => matches.where((m) => resolved(m) == null).length;

  bool get canConfirm =>
      hasPreview &&
      !alreadyActive &&
      !busy &&
      unresolvedCount == 0 &&
      startDate != null;

  ProgramImportState copyWith({
    Map<String, int>? chosen,
    String? startDate,
    bool? busy,
    bool? done,
  }) => ProgramImportState(
    json: json,
    program: program,
    errors: errors,
    matches: matches,
    chosen: chosen ?? this.chosen,
    startDate: startDate ?? this.startDate,
    alreadyActive: alreadyActive,
    busy: busy ?? this.busy,
    done: done ?? this.done,
  );
}

class ProgramImportController extends Notifier<ProgramImportState> {
  @override
  ProgramImportState build() => const ProgramImportState();

  void reset() => state = const ProgramImportState();

  void tooLarge() => state = const ProgramImportState(
    errors: ['O arquivo passa de 256 KB, o limite do formato.'],
  );

  /// Lê bytes de um arquivo (limite do formato: 256 KB).
  Future<void> loadBytes(Uint8List bytes) async {
    if (bytes.length > programMaxBytes) {
      state = const ProgramImportState(
        errors: ['O arquivo passa de 256 KB, o limite do formato.'],
      );
      return;
    }
    try {
      await loadText(utf8.decode(bytes));
    } on FormatException {
      state = const ProgramImportState(
        errors: ['O arquivo não está em UTF-8.'],
      );
    }
  }

  /// Valida o texto e prepara a prévia. Nada é gravado aqui.
  Future<void> loadText(String text) async {
    final r = parseProgram(text);
    if (!r.isOk) {
      state = ProgramImportState(errors: r.errors);
      return;
    }
    final program = r.program!;
    final library = [
      for (final e in await ref.read(exerciseRepoProvider).watchAll().first)
        LibraryExercise(e.id, e.name),
    ];
    final repo = ref.read(programRepoProvider);
    final aliases = await repo.aliases();
    final names = <String>{
      for (final s in program.sessions)
        for (final e in s.exercises) e.exercise,
    }.toList();
    state = ProgramImportState(
      json: text,
      program: program,
      matches: matchExercises(names, library, aliases),
      startDate: dayKey(ref.read(clockProvider)()),
      alreadyActive: await repo.isActive(text),
    );
  }

  void choose(String programName, int exerciseId) {
    state = state.copyWith(chosen: {...state.chosen, programName: exerciseId});
  }

  void setStartDate(String day) => state = state.copyWith(startDate: day);

  /// Grava (arquiva o programa anterior, cria os planos). Devolve o id do programa.
  Future<int?> confirm() async {
    if (!state.canConfirm) return null;
    state = state.copyWith(busy: true);
    try {
      final ids = {
        for (final m in state.matches) m.programName: state.resolved(m)!,
      };
      // Só o que o usuário confirmou vira alias (casamento exato não precisa).
      final aliases = {
        for (final e in state.chosen.entries) normalizeName(e.key): e.value,
      };
      final id = await ref
          .read(programRepoProvider)
          .install(
            program: state.program!,
            json: state.json!,
            startDate: state.startDate!,
            exerciseIds: ids,
            newAliases: aliases,
          );
      state = state.copyWith(busy: false, done: true);
      return id;
    } catch (_) {
      state = state.copyWith(busy: false);
      rethrow;
    }
  }
}

final programImportProvider =
    NotifierProvider<ProgramImportController, ProgramImportState>(
      ProgramImportController.new,
    );
