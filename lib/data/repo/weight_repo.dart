import 'package:drift/drift.dart';

import '../db/app_database.dart';

class WeightRepo {
  WeightRepo(this._db);

  final AppDatabase _db;

  /// Último peso registrado (data mais recente; empate resolvido pelo último lançamento).
  Stream<WeightEntry?> watchLatest() {
    final q = _db.select(_db.weightEntries)
      ..orderBy([
        (t) => OrderingTerm.desc(t.date),
        (t) => OrderingTerm.desc(t.id),
      ])
      ..limit(1);
    return q.watchSingleOrNull();
  }

  /// Histórico de peso em ordem cronológica. Com mais de um lançamento no mesmo dia, vale o último.
  Stream<List<WeightEntry>> watchHistory() {
    final q = _db.select(_db.weightEntries)
      ..orderBy([
        (t) => OrderingTerm.asc(t.date),
        (t) => OrderingTerm.asc(t.id),
      ]);
    return q.watch().map((rows) {
      final byDay = <String, WeightEntry>{};
      for (final r in rows) {
        byDay[r.date] = r;
      }
      return byDay.values.toList();
    });
  }

  Future<void> add({required String date, required double kg}) async {
    await _db
        .into(_db.weightEntries)
        .insert(WeightEntriesCompanion.insert(date: date, kg: kg));
  }
}
