import 'package:drift/drift.dart';

import '../db/app_database.dart';

class FavoriteRepo {
  FavoriteRepo(this._db);

  final AppDatabase _db;

  Stream<List<FavoriteMeal>> watchAll() {
    final q = _db.select(_db.favoriteMeals)
      ..orderBy([(t) => OrderingTerm.asc(t.name.lower())]);
    return q.watch();
  }

  /// Salva a refeição como favorita. Se já existir uma com o mesmo nome (sem
  /// diferenciar maiúsculas), atualiza os totais em vez de duplicar.
  Future<void> save({
    required String name,
    required int kcal,
    required double proteinG,
  }) async {
    final clean = name.trim();
    final existing =
        await (_db.select(_db.favoriteMeals)
              ..where((t) => t.name.lower().equals(clean.toLowerCase())))
            .getSingleOrNull();
    if (existing != null) {
      await (_db.update(
        _db.favoriteMeals,
      )..where((t) => t.id.equals(existing.id))).write(
        FavoriteMealsCompanion(kcal: Value(kcal), proteinG: Value(proteinG)),
      );
      return;
    }
    await _db
        .into(_db.favoriteMeals)
        .insert(
          FavoriteMealsCompanion.insert(
            name: clean,
            kcal: kcal,
            proteinG: proteinG,
          ),
        );
  }

  Future<void> delete(int id) =>
      (_db.delete(_db.favoriteMeals)..where((t) => t.id.equals(id))).go();
}
