import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino/data/db/app_database.dart';

/// Banco no esquema real da v3 (`test/fixtures/schema_v3.sql`) com dados do usuário.
AppDatabase _openV3WithData() {
  final ddl = File('test/fixtures/schema_v3.sql').readAsStringSync();
  return AppDatabase(
    NativeDatabase.memory(
      setup: (raw) {
        for (final stmt in ddl.split(';\n')) {
          raw.execute(stmt);
        }
        raw.execute(
          "INSERT INTO exercises (name, wger_id, attribution) VALUES ('Supino reto', 1, 'Texto: X')",
        );
        raw.execute(
          'INSERT INTO set_logs (uuid, date, exercise_id, set_index, reps, weight_kg, source) VALUES '
          "('u-1', '2026-11-26', 1, 1, 10, 60, 'phone')",
        );
        raw.execute(
          "INSERT INTO meals (date, name, kcal, protein_g, created_at) VALUES ('2026-11-26', 'Almoço', 800, 45, 1)",
        );
        raw.execute(
          "INSERT INTO weight_entries (date, kg) VALUES ('2026-11-26', 80.5)",
        );
        raw.execute('PRAGMA user_version = 3');
      },
    ),
  );
}

void main() {
  test(
    'migração 3→5 cria foods e favorite_meals sem tocar nos dados',
    () async {
      final db = _openV3WithData();
      addTearDown(db.close);

      expect((await db.select(db.meals).get()).single.kcal, 800);
      expect((await db.select(db.weightEntries).get()).single.kg, 80.5);
      final ex = await db.select(db.exercises).getSingle();
      expect(
        (ex.name, ex.wgerId, ex.attribution),
        ('Supino reto', 1, 'Texto: X'),
      );
      expect((await db.select(db.setLogs).getSingle()).uuid, 'u-1');

      // Tabelas novas existem, vazias e utilizáveis.
      expect(await db.select(db.foods).get(), isEmpty);
      expect(await db.select(db.favoriteMeals).get(), isEmpty);
      await db
          .into(db.favoriteMeals)
          .insert(
            FavoriteMealsCompanion.insert(
              name: 'Arroz + feijão',
              kcal: 400,
              proteinG: 15,
            ),
          );
      expect(
        (await db.select(db.favoriteMeals).getSingle()).name,
        'Arroz + feijão',
      );

      expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
      final v = await db.customSelect('PRAGMA user_version').getSingle();
      expect(v.read<int>('user_version'), 5);
    },
  );
}
