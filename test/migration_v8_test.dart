import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino/data/db/app_database.dart';

/// Banco no esquema real da v7 (`test/fixtures/schema_v7.sql`) com dados do usuário.
AppDatabase _openV7WithData() {
  final ddl = File('test/fixtures/schema_v7.sql').readAsStringSync();
  return AppDatabase(
    NativeDatabase.memory(
      setup: (raw) {
        for (final stmt in ddl.split(';\n')) {
          raw.execute(stmt);
        }
        raw.execute("INSERT INTO exercises (name) VALUES ('Supino reto')");
        raw.execute(
          "INSERT INTO plans (name, weekday, ordem) VALUES ('Superior A', 1, 0)",
        );
        raw.execute(
          "INSERT INTO plan_exercises (plan_id, exercise_id, ordem, sets, scheme, rest_seconds) VALUES (1, 1, 0, 4, '4x6-8', 120)",
        );
        raw.execute(
          "INSERT INTO set_logs (uuid, date, exercise_id, set_index, reps, weight_kg, source) VALUES ('u-1', '2026-11-26', 1, 1, 8, 80, 'watch')",
        );
        raw.execute(
          "INSERT INTO weight_entries (date, kg) VALUES ('2026-11-26', 59.5)",
        );
        raw.execute(
          "INSERT INTO meals (date, name, kcal, protein_g, created_at) VALUES ('2026-11-26', 'Almoço', 700, 40, 1)",
        );
        raw.execute('PRAGMA user_version = 7');
      },
    ),
  );
}

void main() {
  test(
    'migração 7→8: colunas novas nulas, tabelas novas vazias, dados intactos',
    () async {
      final db = _openV7WithData();
      addTearDown(db.close);

      final log = await db.select(db.setLogs).getSingle();
      expect((log.uuid, log.source, log.weightKg), ('u-1', 'watch', 80.0));
      expect((log.rir, log.side), (null, null));

      final item = await db.select(db.planExercises).getSingle();
      expect((item.sets, item.scheme, item.restSeconds), (4, '4x6-8', 120));
      expect((item.tempo, item.unilateral, item.repsUnit), (null, false, null));
      expect((await db.select(db.plans).getSingle()).programId, null);
      expect((await db.select(db.weightEntries).getSingle()).kg, 59.5);
      expect((await db.select(db.meals).getSingle()).kcal, 700);

      expect(await db.select(db.programs).get(), isEmpty);
      expect(await db.select(db.programBlocks).get(), isEmpty);
      expect(await db.select(db.programPrescriptions).get(), isEmpty);
      expect(await db.select(db.bodyMeasurements).get(), isEmpty);
      expect(await db.select(db.exerciseAliases).get(), isEmpty);

      // Colunas e tabelas novas são graváveis.
      await db.customStatement(
        "UPDATE set_logs SET rir = 2, side = 'left' WHERE id = 1",
      );
      final after = await db.select(db.setLogs).getSingle();
      expect((after.rir, after.side), (2, 'left'));
      await db
          .into(db.bodyMeasurements)
          .insert(
            BodyMeasurementsCompanion.insert(
              date: '2026-11-29',
              site: 'braco',
              side: 'left',
              state: 'relaxed',
              cm: 32.5,
            ),
          );
      expect((await db.select(db.bodyMeasurements).getSingle()).cm, 32.5);

      expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
      final v = await db.customSelect('PRAGMA user_version').getSingle();
      expect(v.read<int>('user_version'), 8);
    },
  );

  test('banco novo já nasce na v8 com as colunas novas', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final cols = await db.customSelect('PRAGMA table_info(set_logs)').get();
    expect(
      cols.map((r) => r.read<String>('name')),
      containsAll(['rir', 'side']),
    );
    final v = await db.customSelect('PRAGMA user_version').getSingle();
    expect(v.read<int>('user_version'), 8);
  });
}
