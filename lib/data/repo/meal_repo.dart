import 'package:drift/drift.dart';

import '../db/app_database.dart';

class MealRepo {
  MealRepo(this._db, this._now);

  final AppDatabase _db;
  final DateTime Function() _now;

  Stream<List<Meal>> watchByDate(String date) {
    final q = _db.select(_db.meals)
      ..where((t) => t.date.equals(date))
      ..orderBy([
        (t) => OrderingTerm.asc(t.createdAt),
        (t) => OrderingTerm.asc(t.id),
      ]);
    return q.watch();
  }

  /// Refeições de um intervalo de dias (`yyyy-MM-dd`, inclusivo nas duas pontas).
  Stream<List<Meal>> watchRange(String from, String to) {
    final q = _db.select(_db.meals)
      ..where((t) => t.date.isBetweenValues(from, to))
      ..orderBy([
        (t) => OrderingTerm.asc(t.date),
        (t) => OrderingTerm.asc(t.id),
      ]);
    return q.watch();
  }

  Future<void> add({
    required String date,
    required String name,
    required int kcal,
    required double proteinG,
  }) async {
    await _db
        .into(_db.meals)
        .insert(
          MealsCompanion.insert(
            date: date,
            name: name,
            kcal: kcal,
            proteinG: proteinG,
            createdAt: _now().toUtc().millisecondsSinceEpoch,
          ),
        );
  }

  Future<void> delete(int id) =>
      (_db.delete(_db.meals)..where((t) => t.id.equals(id))).go();
}
