import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino/data/db/app_database.dart';

/// Banco no esquema real da v5 (`test/fixtures/schema_v5.sql`) com dados do usuário.
AppDatabase _openV5WithData() {
  final ddl = File('test/fixtures/schema_v5.sql').readAsStringSync();
  return AppDatabase(
    NativeDatabase.memory(
      setup: (raw) {
        for (final stmt in ddl.split(';\n')) {
          raw.execute(stmt);
        }
        raw.execute(
          "INSERT INTO foods (name, kcal100g, protein100g, source, unit) VALUES ('YoPro', 68.8, 6, 'off', 'ml')",
        );
        raw.execute(
          "INSERT INTO meals (date, name, kcal, protein_g, created_at) VALUES ('2026-11-26', 'Almoço', 800, 45, 1)",
        );
        raw.execute(
          "INSERT INTO weight_entries (date, kg) VALUES ('2026-11-26', 80.5)",
        );
        raw.execute('PRAGMA user_version = 5');
      },
    ),
  );
}

void main() {
  test('migração 5→6 cria daily_health sem tocar nos dados', () async {
    final db = _openV5WithData();
    addTearDown(db.close);

    expect((await db.select(db.foods).getSingle()).unit, 'ml');
    expect((await db.select(db.meals).getSingle()).kcal, 800);
    expect((await db.select(db.weightEntries).getSingle()).kg, 80.5);

    // Tabela nova, vazia e utilizável (chave = data).
    expect(await db.select(db.dailyHealth).get(), isEmpty);
    await db
        .into(db.dailyHealth)
        .insert(DailyHealthCompanion.insert(date: '2026-11-26', syncedAt: 1));
    final row = await db.select(db.dailyHealth).getSingle();
    expect(
      (row.date, row.steps, row.sleepMinutes, row.avgHr),
      ('2026-11-26', null, null, null),
    );

    expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
    final v = await db.customSelect('PRAGMA user_version').getSingle();
    expect(v.read<int>('user_version'), 6);
  });
}
