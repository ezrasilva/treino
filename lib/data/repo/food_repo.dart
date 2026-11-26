import 'package:drift/drift.dart';

import '../db/app_database.dart';
import '../remote/off_client.dart';

class FoodRepo {
  FoodRepo(this._db);

  final AppDatabase _db;

  /// Todos os alimentos (a busca filtra em memória, sem diferenciar acentos).
  Stream<List<Food>> watchAll() => _db.select(_db.foods).watch();

  Future<Food?> byBarcode(String barcode) => (_db.select(
    _db.foods,
  )..where((f) => f.barcode.equals(barcode))).getSingleOrNull();

  /// Guarda (ou atualiza) um produto do Open Food Facts para uso offline.
  Future<Food> cacheOffProduct(OffProduct p) async {
    final existing = await byBarcode(p.barcode);
    if (existing != null) {
      await (_db.update(
        _db.foods,
      )..where((f) => f.id.equals(existing.id))).write(
        FoodsCompanion(
          name: Value(p.name),
          brand: Value(p.brand),
          kcal100g: Value(p.kcal100g),
          protein100g: Value(p.protein100g),
          unit: Value(p.unit),
        ),
      );
      return (await byBarcode(p.barcode))!;
    }
    final id = await _db
        .into(_db.foods)
        .insert(
          FoodsCompanion.insert(
            name: p.name,
            kcal100g: p.kcal100g,
            protein100g: p.protein100g,
            source: 'off',
            sourceRef: Value(p.barcode),
            barcode: Value(p.barcode),
            brand: Value(p.brand),
            unit: Value(p.unit),
          ),
        );
    return (_db.select(_db.foods)..where((f) => f.id.equals(id))).getSingle();
  }
}
