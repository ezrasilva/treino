import 'dart:convert';

import 'package:drift/drift.dart';

import '../../program/program.dart';
import '../../program/program_plan.dart';
import 'plan_repo.dart';
import '../db/app_database.dart';

/// Programa ativo já lido: a linha do banco e o arquivo original interpretado.
class ActiveProgram {
  const ActiveProgram(this.row, this.program);
  final ProgramRow row;
  final Program program;
}

/// Resumo da identidade do conteúdo (FNV-1a 64 bits) para reimportar sem duplicar.
/// Não é criptografia: serve só para reconhecer o mesmo arquivo.
String contentHashOf(String text) {
  var h = BigInt.parse('cbf29ce484222325', radix: 16);
  final prime = BigInt.parse('100000001b3', radix: 16);
  final mask = (BigInt.one << 64) - BigInt.one;
  for (final b in utf8.encode(text)) {
    h = ((h ^ BigInt.from(b)) * prime) & mask;
  }
  return h.toRadixString(16).padLeft(16, '0');
}

class ProgramRepo {
  ProgramRepo(this._db, this._clock);
  final AppDatabase _db;
  final DateTime Function() _clock;

  Future<ActiveProgram?> active() async {
    final row = await (_db.select(
      _db.programs,
    )..where((p) => p.status.equals('active'))).getSingleOrNull();
    return row == null ? null : _read(row);
  }

  Stream<ActiveProgram?> watchActive() {
    return (_db.select(_db.programs)..where((p) => p.status.equals('active')))
        .watchSingleOrNull()
        .map((r) => r == null ? null : _read(r));
  }

  ActiveProgram? _read(ProgramRow row) {
    final r = parseProgram(row.json);
    return r.isOk ? ActiveProgram(row, r.program!) : null;
  }

  /// Escolhas de correspondência já confirmadas (nome normalizado -> id do exercício).
  Future<Map<String, int>> aliases() async => {
    for (final a in await _db.select(_db.exerciseAliases).get())
      a.alias: a.exerciseId,
  };

  /// O mesmo arquivo já é o programa ativo (reimportar não muda nada).
  Future<bool> isActive(String json) async {
    final a = await active();
    return a != null && a.row.contentHash == contentHashOf(json);
  }

  /// Quantos programas arquivados existem.
  Future<int> archivedCount() async => (await (_db.select(
    _db.programs,
  )..where((p) => p.status.equals('archived'))).get()).length;

  /// Instala o programa: arquiva o ativo, cria um plano por sessão (com as prescrições)
  /// e não toca em séries, refeições, pesos nem medidas. [exerciseIds] mapeia o nome de
  /// cada exercício do arquivo para o exercício da biblioteca, **já confirmado pelo
  /// usuário**; falta de qualquer um é erro (nunca se cria ou associa em silêncio).
  /// Reimportar o mesmo arquivo, ainda ativo, devolve o id existente sem alterar nada.
  Future<int> install({
    required Program program,
    required String json,
    required String startDate,
    required Map<String, int> exerciseIds,
    Map<String, int> newAliases = const {},
  }) {
    final hash = contentHashOf(json);
    return _db.transaction(() async {
      final current = await (_db.select(
        _db.programs,
      )..where((p) => p.status.equals('active'))).getSingleOrNull();
      if (current != null && current.contentHash == hash) return current.id;

      final missing = [
        for (final s in program.sessions)
          for (final e in s.exercises)
            if (!exerciseIds.containsKey(e.exercise)) e.exercise,
      ];
      if (missing.isNotEmpty) {
        throw StateError(
          'Exercícios sem correspondência confirmada: ${missing.join(", ")}.',
        );
      }

      // Escolhas confirmadas pelo usuário (nome normalizado -> exercício), lembradas.
      for (final e in newAliases.entries) {
        await _db
            .into(_db.exerciseAliases)
            .insert(
              ExerciseAliasesCompanion.insert(
                alias: e.key,
                exerciseId: e.value,
              ),
              mode: InsertMode.insertOrReplace,
            );
      }

      await (_db.update(_db.programs)..where((p) => p.status.equals('active')))
          .write(const ProgramsCompanion(status: Value('archived')));
      final programId = await _db
          .into(_db.programs)
          .insert(
            ProgramsCompanion.insert(
              name: program.name,
              schema: programSchema,
              startDate: startDate,
              status: 'active',
              json: json,
              contentHash: hash,
              importedAt: _clock().toUtc().millisecondsSinceEpoch,
            ),
          );
      for (final b in program.blocks) {
        await _db
            .into(_db.programBlocks)
            .insert(
              ProgramBlocksCompanion.insert(
                programId: programId,
                blockId: b.id,
                weeks: b.weeks.join(','),
                focus: Value(b.focus),
              ),
            );
      }
      final c = _db.plans.ordem.max();
      var order =
          ((await (_db.selectOnly(
                _db.plans,
              )..addColumns([c])).map((r) => r.read(c)).getSingle()) ??
              -1) +
          1;
      for (final s in program.sessions) {
        final planId = await _db
            .into(_db.plans)
            .insert(
              PlansCompanion.insert(
                name: s.name,
                weekday: Value(s.weekday),
                ordem: order++,
                programId: Value(programId),
              ),
            );
        var i = 0;
        for (final e in s.exercises) {
          final first = e.prescriptions.first;
          final itemId = await _db
              .into(_db.planExercises)
              .insert(
                PlanExercisesCompanion.insert(
                  planId: planId,
                  exerciseId: exerciseIds[e.exercise]!,
                  ordem: i++,
                  sets: first.sets,
                  scheme: '${first.sets}x${first.reps}',
                  restSeconds: Value(e.restSeconds),
                  tempo: Value(e.tempo),
                  unilateral: Value(e.unilateral),
                  repsUnit: Value(e.repsUnit),
                ),
              );
          for (final p in e.prescriptions) {
            await _db
                .into(_db.programPrescriptions)
                .insert(
                  ProgramPrescriptionsCompanion.insert(
                    planExerciseId: itemId,
                    blockId: p.block,
                    sets: p.sets,
                    repsMin: p.reps.min,
                    repsMax: p.reps.max,
                    rir: p.rir.join(';'),
                  ),
                );
          }
        }
      }
      return programId;
    });
  }
}

/// Alvo da semana de cada item de plano do programa ativo (chave: id do vínculo
/// plano-exercício). O plano é a N-ésima sessão do programa e o item o M-ésimo exercício.
Map<int, ({ProgramExercise exercise, WeekTarget target})> weekTargetsByItem(
  ActiveProgram active,
  List<PlanWithItems> plans,
  DateTime today,
) {
  final week = programWeek(active.row.startDate, today);
  if (week < 1 || week > active.program.weeks) return const {};
  final mine = plans.where((p) => p.plan.programId == active.row.id).toList();
  final out = <int, ({ProgramExercise exercise, WeekTarget target})>{};
  for (
    var si = 0;
    si < mine.length && si < active.program.sessions.length;
    si++
  ) {
    final exs = active.program.sessions[si].exercises;
    final items = mine[si].items;
    for (var i = 0; i < items.length && i < exs.length; i++) {
      final t = targetFor(active.program, exs[i], week);
      if (t != null) out[items[i].link.id] = (exercise: exs[i], target: t);
    }
  }
  return out;
}
