import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../db/app_database.dart';
import '../sync/wear_events.dart';

/// Maior carga já usada em um exercício (para o histórico).
class MaxLoad {
  const MaxLoad(
    this.exerciseId,
    this.exerciseName,
    this.maxKg,
    this.reps,
    this.date,
  );

  final int exerciseId;
  final String exerciseName;
  final double maxKg;

  /// Repetições e dia da série em que a carga máxima foi registrada.
  final int reps;
  final String date;
}

class SetLogRepo {
  SetLogRepo(this._db, [Uuid? uuid]) : _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final Uuid _uuid;

  Stream<List<SetLog>> watchByDate(String date) {
    final q = _db.select(_db.setLogs)
      ..where((t) => t.date.equals(date))
      ..orderBy([(t) => OrderingTerm.asc(t.id)]);
    return q.watch();
  }

  /// Séries de um intervalo de dias (`yyyy-MM-dd`, inclusivo).
  Stream<List<SetLog>> watchRange(String from, String to) {
    final q = _db.select(_db.setLogs)
      ..where((t) => t.date.isBetweenValues(from, to))
      ..orderBy([(t) => OrderingTerm.asc(t.id)]);
    return q.watch();
  }

  /// Registra uma série; `setIndex` é a próxima posição do exercício no dia.
  Future<void> add({
    required String date,
    required int exerciseId,
    required int reps,
    required double weightKg,
    String source = 'phone',
    int? rir,
    String? side,
  }) {
    assert(rir == null || (rir >= 0 && rir <= 4), 'RIR de 0 a 4');
    assert(side == null || const {'left', 'right', 'both'}.contains(side));
    return _db.transaction(() async {
      final count =
          await (_db.selectOnly(_db.setLogs)
                ..addColumns([_db.setLogs.id.count()])
                ..where(
                  _db.setLogs.date.equals(date) &
                      _db.setLogs.exerciseId.equals(exerciseId),
                ))
              .map((r) => r.read(_db.setLogs.id.count()) ?? 0)
              .getSingle();
      await _db
          .into(_db.setLogs)
          .insert(
            SetLogsCompanion.insert(
              uuid: _uuid.v4(),
              date: date,
              exerciseId: exerciseId,
              setIndex: count + 1,
              reps: reps,
              weightKg: weightKg,
              source: Value(source),
              rir: Value(rir),
              side: Value(side),
            ),
          );
    });
  }

  /// Grava uma série vinda do relógio. IDEMPOTENTE: o mesmo `uuid` nunca vira duas séries.
  /// Devolve true se gravou, false se já existia (reenvio).
  Future<bool> addFromWatch(WatchSetLogged e) {
    return _db.transaction(() async {
      final exists = await (_db.select(
        _db.setLogs,
      )..where((t) => t.uuid.equals(e.uuid))).getSingleOrNull();
      if (exists != null) return false;
      await _db
          .into(_db.setLogs)
          .insert(
            SetLogsCompanion.insert(
              uuid: e.uuid,
              date: e.date,
              exerciseId: e.exerciseId,
              setIndex: e.setIndex,
              reps: e.reps,
              weightKg: e.weightKg,
              source: const Value('watch'),
              rir: Value(e.rir),
              side: Value(e.side),
            ),
          );
      return true;
    });
  }

  /// Sessões anteriores a [beforeDate] (exclusive) do exercício, da mais recente para a
  /// mais antiga, até [limit]; cada sessão são as séries de um dia, em ordem.
  Future<List<List<SetLog>>> sessionsBefore(
    int exerciseId,
    String beforeDate, {
    int limit = 2,
  }) async {
    final rows =
        await (_db.select(_db.setLogs)
              ..where(
                (t) =>
                    t.exerciseId.equals(exerciseId) &
                    t.date.isSmallerThanValue(beforeDate),
              )
              ..orderBy([
                (t) => OrderingTerm.desc(t.date),
                (t) => OrderingTerm.asc(t.id),
              ]))
            .get();
    final byDay = <String, List<SetLog>>{};
    for (final r in rows) {
      byDay.putIfAbsent(r.date, () => []).add(r);
    }
    return byDay.values.take(limit).toList();
  }

  Future<void> delete(int id) =>
      (_db.delete(_db.setLogs)..where((t) => t.id.equals(id))).go();

  /// Última série registrada do exercício (qualquer dia), para pré-preencher a carga.
  Future<SetLog?> lastFor(int exerciseId) {
    return _lastQuery(exerciseId).getSingleOrNull();
  }

  /// Igual a [lastFor], mas reemite quando uma série nova é registrada.
  Stream<SetLog?> watchLastFor(int exerciseId) {
    return _lastQuery(exerciseId).watchSingleOrNull();
  }

  SimpleSelectStatement<$SetLogsTable, SetLog> _lastQuery(int exerciseId) {
    return _db.select(_db.setLogs)
      ..where((t) => t.exerciseId.equals(exerciseId))
      ..orderBy([
        (t) => OrderingTerm.desc(t.date),
        (t) => OrderingTerm.desc(t.id),
      ])
      ..limit(1);
  }

  /// Maior carga por exercício, da maior para a menor. Em empate de carga, vale a série mais recente.
  Stream<List<MaxLoad>> watchMaxLoads() {
    final q =
        _db.select(_db.setLogs).join([
          innerJoin(
            _db.exercises,
            _db.exercises.id.equalsExp(_db.setLogs.exerciseId),
          ),
        ])..orderBy([
          OrderingTerm.desc(_db.setLogs.weightKg),
          OrderingTerm.desc(_db.setLogs.date),
          OrderingTerm.desc(_db.setLogs.id),
        ]);
    return q.watch().map((rows) {
      final best = <int, MaxLoad>{};
      for (final r in rows) {
        final s = r.readTable(_db.setLogs);
        final e = r.readTable(_db.exercises);
        // As linhas já vêm da maior carga para a menor: a primeira de cada exercício vence.
        best.putIfAbsent(
          e.id,
          () => MaxLoad(e.id, e.name, s.weightKg, s.reps, s.date),
        );
      }
      return best.values.toList();
    });
  }
}
