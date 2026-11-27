import 'package:drift/drift.dart';

import '../db/app_database.dart';
import '../health/health_models.dart';

class HealthRepo {
  HealthRepo(this._db, this._now);

  final AppDatabase _db;
  final DateTime Function() _now;

  /// Linhas de um intervalo de dias (inclusivo), do mais antigo ao mais novo.
  Stream<List<DailyHealthRow>> watchRange(String from, String to) {
    final q = _db.select(_db.dailyHealth)
      ..where((t) => t.date.isBetweenValues(from, to))
      ..orderBy([(t) => OrderingTerm.asc(t.date)]);
    return q.watch();
  }

  Stream<DailyHealthRow?> watchDay(String day) => (_db.select(
    _db.dailyHealth,
  )..where((t) => t.date.equals(day))).watchSingleOrNull();

  /// Grava (ou substitui) o resumo do dia.
  Future<void> upsert(DayHealth d) {
    return _db
        .into(_db.dailyHealth)
        .insertOnConflictUpdate(
          DailyHealthCompanion.insert(
            date: d.date,
            steps: Value(d.steps),
            sleepMinutes: Value(d.sleepMinutes),
            avgHr: Value(d.avgHr),
            syncedAt: _now().toUtc().millisecondsSinceEpoch,
          ),
        );
  }
}
