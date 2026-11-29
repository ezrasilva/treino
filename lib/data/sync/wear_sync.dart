import 'dart:convert';

import '../db/app_database.dart';
import '../repo/plan_repo.dart';
import '../repo/program_repo.dart';
import '../../program/program_plan.dart';
import '../repo/set_log_repo.dart';
import 'wear_bridge.dart';
import 'wear_events.dart';

/// Resultado de uma importação da caixa de entrada do relógio.
class ImportResult {
  const ImportResult({
    this.imported = 0,
    this.duplicates = 0,
    this.rejected = 0,
    this.waiting = 0,
  });

  /// Séries novas gravadas.
  final int imported;

  /// Eventos que já estavam no banco (reenvio): ignorados, sem duplicar.
  final int duplicates;

  /// Eventos malformados, descartados.
  final int rejected;

  /// Eventos válidos que ainda não puderam ser gravados (o exercício não existe aqui);
  /// ficam na caixa de entrada, e o relógio NÃO recebe confirmação.
  final int waiting;

  @override
  String toString() =>
      'ImportResult(importadas: $imported, repetidas: $duplicates, '
      'rejeitadas: $rejected, aguardando: $waiting)';
}

/// Importa as séries do relógio para o banco e publica o plano para o relógio.
class WearSync {
  WearSync(
    this._db,
    this._sets,
    this._plans,
    this._bridge, {
    int Function()? defaultRest,
    ProgramRepo? programs,
  }) : _defaultRest = defaultRest ?? (() => 90),
       // ignore: prefer_initializing_formals
       _programs = programs;

  final AppDatabase _db;
  final SetLogRepo _sets;
  final PlanRepo _plans;
  final WearBridge _bridge;
  final ProgramRepo? _programs;

  /// Descanso padrão (segundos), lido na hora de publicar o plano.
  final int Function() _defaultRest;

  /// Passa as séries recebidas para o banco (idempotente por `uuid`) e confirma ao nativo
  /// só o que ficou gravado, para o relógio parar de reenviar.
  Future<ImportResult> importInbox() async {
    final raw = await _bridge.pullInbox();
    var imported = 0, duplicates = 0, rejected = 0, waiting = 0;
    final toAck = <String>[];

    for (final text in raw) {
      final WatchSetLogged e;
      try {
        e = WatchSetLogged.fromJson(text);
      } on FormatException {
        // Nunca vai ficar válido: descarta para não travar a fila. O uuid, se der,
        // é extraído só para confirmar ao relógio.
        rejected++;
        final id = _tryUuid(text);
        if (id != null) toAck.add(id);
        continue;
      }

      if (!await _exerciseExists(e.exerciseId)) {
        waiting++; // exercício apagado ou ainda não sincronizado: espera
        continue;
      }

      if (await _sets.addFromWatch(e)) {
        imported++;
      } else {
        duplicates++;
      }
      toAck.add(e.uuid);
    }

    await _bridge.ackImported(toAck);
    return ImportResult(
      imported: imported,
      duplicates: duplicates,
      rejected: rejected,
      waiting: waiting,
    );
  }

  /// Monta o plano (todos os planos, com ids reais dos exercícios e a última carga de
  /// cada um) e entrega ao nativo para ir ao relógio.
  Future<void> pushPlans({DateTime? now}) async {
    final plans = programFirst(await _plans.watchAll().first);
    final last = <int, SetLog?>{};
    for (final p in plans) {
      for (final i in p.items) {
        last[i.exercise.id] ??= await _sets.lastFor(i.exercise.id);
      }
    }
    final clock = now ?? DateTime.now();
    final active = await _programs?.active();
    final targets = active == null
        ? const <int, WeekTarget>{}
        : {
            for (final e in weekTargetsByItem(active, plans, clock).entries)
              e.key: e.value.target,
          };
    final unilateral = active == null
        ? const <int>{}
        : {
            for (final e in weekTargetsByItem(active, plans, clock).entries)
              if (e.value.exercise.unilateral) e.key,
          };
    await _bridge.pushPlans(
      buildPlansJson(
        plans,
        last,
        clock,
        defaultRestSeconds: _defaultRest(),
        targets: targets,
        unilateralItems: unilateral,
      ),
    );
  }

  Future<bool> _exerciseExists(int id) async {
    final row = await (_db.select(
      _db.exercises,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row != null;
  }

  String? _tryUuid(String text) {
    try {
      final o = jsonDecode(text);
      if (o is Map && o['uuid'] is String && (o['uuid'] as String).isNotEmpty) {
        return o['uuid'] as String;
      }
    } catch (_) {}
    return null;
  }
}

/// JSON do plano para o relógio. `weekday` segue `DateTime.weekday` (1 = segunda ...
/// 7 = domingo); null = plano sem dia fixo.
String buildPlansJson(
  List<PlanWithItems> plans,
  Map<int, SetLog?> lastByExercise,
  DateTime now, {
  int defaultRestSeconds = 90,
  Map<int, WeekTarget> targets = const {},
  Set<int> unilateralItems = const {},
}) {
  return jsonEncode({
    'type': 'Plans',
    'version': 1,
    'generatedAt': now.toUtc().millisecondsSinceEpoch,
    'defaultRestSeconds': defaultRestSeconds,
    'plans': [
      for (final p in plans)
        {
          'name': p.plan.name,
          'weekday': p.plan.weekday,
          'exercises': [
            for (final i in p.items)
              {
                'exerciseId': i.exercise.id,
                'name': i.exercise.name,
                // Com programa em andamento, as séries da semana (deload reduz).
                'sets': targets[i.link.id]?.sets ?? i.link.sets,
                'scheme': i.link.scheme,
                // Já resolvido: o do exercício, ou o padrão dos Ajustes.
                'restSeconds': i.link.restSeconds ?? defaultRestSeconds,
                'lastKg': lastByExercise[i.exercise.id]?.weightKg,
                'lastReps': lastByExercise[i.exercise.id]?.reps,
                // Opcionais (v0.7): relógio antigo ignora.
                if (targets[i.link.id] != null) ...{
                  'targetReps': targets[i.link.id]!.reps.toString(),
                  'targetRir': targets[i.link.id]!.rirText,
                },
                if (unilateralItems.contains(i.link.id)) 'unilateral': true,
              },
          ],
        },
    ],
  });
}
