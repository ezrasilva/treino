import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino/data/db/app_database.dart';

/// Banco no esquema real da v4 (`test/fixtures/schema_v4.sql`) com dados do usuário.
AppDatabase _openV4WithData() {
  final ddl = File('test/fixtures/schema_v4.sql').readAsStringSync();
  return AppDatabase(
    NativeDatabase.memory(
      setup: (raw) {
        for (final stmt in ddl.split(';\n')) {
          raw.execute(stmt);
        }
        raw.execute(
          "INSERT INTO foods (name, kcal100g, protein100g, source, source_ref) VALUES ('Arroz, integral, cozido', 124, 2.6, 'taco', '1')",
        );
        raw.execute(
          "INSERT INTO foods (name, kcal100g, protein100g, source, source_ref, barcode, brand) VALUES ('YoPro', 68.8, 6, 'off', '7891000000000', '7891000000000', 'Danone')",
        );
        raw.execute(
          "INSERT INTO favorite_meals (name, kcal, protein_g) VALUES ('Arroz + feijão', 400, 15)",
        );
        raw.execute(
          "INSERT INTO meals (date, name, kcal, protein_g, created_at) VALUES ('2026-11-26', 'Almoço', 800, 45, 1)",
        );
        raw.execute('PRAGMA user_version = 4');
      },
    ),
  );
}

void main() {
  test('migração 4→5: TACO vira g, produto antigo fica sem unidade, dados intactos', () async {
    final db = _openV4WithData();
    addTearDown(db.close);

    final foods = {for (final f in await db.select(db.foods).get()) f.name: f};
    expect(foods['Arroz, integral, cozido']!.unit, 'g');
    expect(foods['YoPro']!.unit, isNull); // desconhecida até reconsultar
    expect(
      (foods['YoPro']!.kcal100g, foods['YoPro']!.protein100g),
      (68.8, 6.0),
    );
    expect(foods['YoPro']!.barcode, '7891000000000');

    expect(
      (await db.select(db.favoriteMeals).getSingle()).name,
      'Arroz + feijão',
    );
    expect((await db.select(db.meals).getSingle()).kcal, 800);
    expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
    final v = await db.customSelect('PRAGMA user_version').getSingle();
    expect(v.read<int>('user_version'), 8);
  });
}
