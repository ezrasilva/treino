import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino/data/db/app_database.dart';

/// Banco no esquema real da v2 (`test/fixtures/schema_v2.sql`) com dados do usuário.
AppDatabase _openV2WithData() {
  final ddl = File('test/fixtures/schema_v2.sql').readAsStringSync();
  return AppDatabase(
    NativeDatabase.memory(
      setup: (raw) {
        for (final stmt in ddl.split(';\n')) {
          raw.execute(stmt);
        }
        raw.execute(
          "INSERT INTO exercises (name, muscle_group) VALUES ('Supino reto', 'Peito'), ('Meu exercício', NULL)",
        );
        raw.execute(
          'INSERT INTO set_logs (uuid, date, exercise_id, set_index, reps, weight_kg, source) VALUES '
          "('u-1', '2026-11-26', 1, 1, 10, 60, 'phone'), ('u-2', '2026-11-26', 2, 1, 12, 20, 'watch')",
        );
        raw.execute(
          "INSERT INTO meals (date, name, kcal, protein_g, created_at) VALUES ('2026-11-26', 'Almoço', 800, 45, 1)",
        );
        raw.execute(
          "INSERT INTO weight_entries (date, kg) VALUES ('2026-11-26', 80.5)",
        );
        raw.execute('PRAGMA user_version = 2');
      },
    ),
  );
}

void main() {
  test('migração 2→4 adiciona colunas do wger, tabelas da dieta e preserva os dados', () async {
    final db = _openV2WithData();
    addTearDown(db.close);

    final exercises = await db.select(db.exercises).get();
    expect(exercises.map((e) => (e.name, e.muscleGroup)), [
      ('Supino reto', 'Peito'),
      ('Meu exercício', null),
    ]);
    expect(
      exercises.every((e) => e.wgerId == null && e.attribution == null),
      isTrue,
    );

    final logs = await db.select(db.setLogs).get();
    expect(logs.map((l) => (l.uuid, l.exerciseId, l.weightKg, l.source)), [
      ('u-1', 1, 60.0, 'phone'),
      ('u-2', 2, 20.0, 'watch'),
    ]);
    expect((await db.select(db.meals).get()).single.kcal, 800);
    expect((await db.select(db.weightEntries).get()).single.kg, 80.5);

    final fk = await db.customSelect('PRAGMA foreign_key_check').get();
    expect(fk, isEmpty);
    final v = await db.customSelect('PRAGMA user_version').getSingle();
    expect(v.read<int>('user_version'), 4);
  });
}
