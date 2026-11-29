import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino/data/db/app_database.dart';

/// Banco no esquema real da v6 (`test/fixtures/schema_v6.sql`) com planos e séries do usuário.
AppDatabase _openV6WithData() {
  final ddl = File('test/fixtures/schema_v6.sql').readAsStringSync();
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
          "INSERT INTO plan_exercises (plan_id, exercise_id, ordem, sets, scheme) VALUES (1, 1, 0, 4, '4x6-8')",
        );
        raw.execute(
          "INSERT INTO set_logs (uuid, date, exercise_id, set_index, reps, weight_kg, source) VALUES ('u-1', '2026-11-26', 1, 1, 8, 80, 'watch')",
        );
        raw.execute(
          "INSERT INTO daily_health (date, steps, synced_at) VALUES ('2026-11-26', 5000, 1)",
        );
        raw.execute('PRAGMA user_version = 6');
      },
    ),
  );
}

void main() {
  test(
    'migração 6→7: descanso por exercício nasce nulo e nada é alterado',
    () async {
      final db = _openV6WithData();
      addTearDown(db.close);

      final item = await db.select(db.planExercises).getSingle();
      expect((item.sets, item.scheme, item.restSeconds), (4, '4x6-8', null));

      expect((await db.select(db.plans).getSingle()).name, 'Superior A');
      final log = await db.select(db.setLogs).getSingle();
      expect((log.uuid, log.source, log.weightKg), ('u-1', 'watch', 80.0));
      expect((await db.select(db.dailyHealth).getSingle()).steps, 5000);

      // A coluna nova é gravável.
      await (db.update(db.planExercises)).write(const PlanExercisesCompanion());
      await db.customStatement('UPDATE plan_exercises SET rest_seconds = 120');
      expect((await db.select(db.planExercises).getSingle()).restSeconds, 120);

      expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
      final v = await db.customSelect('PRAGMA user_version').getSingle();
      expect(v.read<int>('user_version'), 8);
    },
  );
}
