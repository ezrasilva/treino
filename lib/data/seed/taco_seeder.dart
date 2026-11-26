import 'dart:convert';

import 'package:drift/drift.dart';

import '../db/app_database.dart';

const tacoJsonAsset = 'assets/seed/taco/taco.json';

/// Importa a TACO (carga embutida, ver `tool/extract_taco.py`) para `foods`.
/// Idempotente: um alimento já importado (mesmo número da TACO) é ignorado.
/// Retorna quantos alimentos novos entraram.
class TacoSeeder {
  TacoSeeder(this._db);

  final AppDatabase _db;

  Future<int> import(String jsonText) async {
    final data = jsonDecode(jsonText) as Map<String, dynamic>;
    final items = (data['foods'] as List).cast<Map<String, dynamic>>();
    var inserted = 0;

    await _db.transaction(() async {
      final existing =
          (await (_db.select(
                _db.foods,
              )..where((f) => f.source.equals('taco'))).get())
              .map((f) => f.sourceRef)
              .toSet();

      for (final item in items) {
        final ref = '${item['code']}';
        if (existing.contains(ref)) continue;
        await _db
            .into(_db.foods)
            .insert(
              FoodsCompanion.insert(
                name: item['name'] as String,
                kcal100g: (item['kcal100'] as num).toDouble(),
                protein100g: (item['protein100'] as num).toDouble(),
                source: 'taco',
                sourceRef: Value(ref),
                groupName: Value(item['group'] as String?),
                unit: const Value('g'),
              ),
            );
        inserted++;
      }
    });
    return inserted;
  }
}
