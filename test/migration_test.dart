import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino/data/db/app_database.dart';

/// Abre um banco no esquema da v1 (DDL real, em `test/fixtures/schema_v1.sql`),
/// com dados de exemplo, e deixa o Drift migrar para a v2.
AppDatabase _openV1WithData() {
  final ddl = File('test/fixtures/schema_v1.sql').readAsStringSync();
  return AppDatabase(
    NativeDatabase.memory(
      setup: (raw) {
        for (final stmt in ddl.split(';\n')) {
          raw.execute(stmt);
        }
        raw.execute(
          'INSERT INTO meals (date, name, kcal, protein_g, created_at) VALUES '
          "('2026-11-25', 'Café', 400, 20.5, 1000), ('2026-11-26', 'Almoço', 800, 45, 2000)",
        );
        raw.execute(
          'INSERT INTO set_logs (uuid, date, exercise_name, set_index, reps, weight_kg, source) VALUES '
          "('u-1', '2026-11-25', 'Supino reto', 1, 10, 60, 'phone'), "
          "('u-2', '2026-11-25', 'Supino reto', 2, 8, 62.5, 'phone'), "
          "('u-3', '2026-11-26', 'Exercício livre', 1, 12, 20, 'watch')",
        );
        raw.execute(
          "INSERT INTO weight_entries (date, kg) VALUES ('2026-11-20', 81.0), ('2026-11-26', 80.5)",
        );
        raw.execute('PRAGMA user_version = 1');
      },
    ),
  );
}

void main() {
  test('migração 1→2 preserva refeições, séries e pesos', () async {
    final db = _openV1WithData();
    addTearDown(db.close);

    final meals = await db.select(db.meals).get();
    expect(meals.map((m) => (m.name, m.kcal, m.proteinG)), [
      ('Café', 400, 20.5),
      ('Almoço', 800, 45.0),
    ]);

    final weights = await db.select(db.weightEntries).get();
    expect(weights.map((w) => (w.date, w.kg)), [
      ('2026-11-20', 81.0),
      ('2026-11-26', 80.5),
    ]);

    final logs = await (db.select(
      db.setLogs,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    expect(logs.length, 3);
    expect(logs.map((l) => l.uuid), ['u-1', 'u-2', 'u-3']);
    expect(logs.map((l) => (l.setIndex, l.reps, l.weightKg, l.source)), [
      (1, 10, 60.0, 'phone'),
      (2, 8, 62.5, 'phone'),
      (1, 12, 20.0, 'watch'),
    ]);
  });

  test('migração 1→2 mapeia o nome em texto livre para exerciseId', () async {
    final db = _openV1WithData();
    addTearDown(db.close);

    final rows = await (db.select(db.setLogs).join([
      innerJoin(db.exercises, db.exercises.id.equalsExp(db.setLogs.exerciseId)),
    ])..orderBy([OrderingTerm.asc(db.setLogs.id)])).get();
    expect(rows.map((r) => r.readTable(db.exercises).name), [
      'Supino reto',
      'Supino reto',
      'Exercício livre',
    ]);

    // "Supino reto" já existia nos planos iniciais: reaproveita o mesmo exercício, sem duplicar.
    final all = await db.select(db.exercises).get();
    expect(all.where((e) => e.name == 'Supino reto').length, 1);
    expect(all.any((e) => e.name == 'Exercício livre'), isTrue);
    final supinoIds = rows
        .take(2)
        .map((r) => r.readTable(db.setLogs).exerciseId)
        .toSet();
    expect(supinoIds.length, 1);
  });

  test('migração 1→7 cria os planos iniciais e mantém a integridade', () async {
    final db = _openV1WithData();
    addTearDown(db.close);

    expect((await db.select(db.plans).get()).length, 4);
    expect((await db.select(db.planExercises).get()).length, 18);
    final fkProblems = await db.customSelect('PRAGMA foreign_key_check').get();
    expect(fkProblems, isEmpty);
    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.read<int>('user_version'), 7);
  });

  test('banco novo (v7) nasce completo e sem a coluna antiga', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final cols = await db.customSelect("PRAGMA table_info('set_logs')").get();
    final names = cols.map((c) => c.read<String>('name')).toList();
    expect(names, contains('exercise_id'));
    expect(names, isNot(contains('exercise_name')));
  });
}
