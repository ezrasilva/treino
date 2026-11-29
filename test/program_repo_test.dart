import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/data/repo/plan_repo.dart';
import 'package:treino/data/repo/program_repo.dart';
import 'package:treino/program/program.dart';

void main() {
  late AppDatabase db;
  late ProgramRepo repo;
  final json = File('docs/programas/hipertrofia-12-semanas.json')
      .readAsStringSync();
  final program = parseProgram(json).program!;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = ProgramRepo(db, () => DateTime.utc(2026, 11, 29));
  });
  tearDown(() => db.close());

  Future<Map<String, int>> mapAll(Program p) async {
    final m = <String, int>{};
    for (final s in p.sessions) {
      for (final e in s.exercises) {
        m[e.exercise] = await db
            .into(db.exercises)
            .insert(
              ExercisesCompanion.insert(name: 'lib:${e.exercise}'),
              onConflict: null,
            );
      }
    }
    return m;
  }

  test(
    'instala: um plano por sessão, prescrições por bloco, programa ativo',
    () async {
      final ids = await mapAll(program);
      final id = await repo.install(
        program: program,
        json: json,
        startDate: '2026-11-25',
        exerciseIds: ids,
      );
      final active = (await repo.active())!;
      expect(
        (active.row.id, active.row.status, active.row.startDate),
        (id, 'active', '2026-11-25'),
      );
      expect(active.program.name, program.name);
      expect(
        jsonDecode(active.row.json),
        isA<Map<String, dynamic>>(),
      ); // arquivo original guardado inteiro

      final plans = await (db.select(
        db.plans,
      )..where((p) => p.programId.equals(id))).get();
      expect(plans.map((p) => (p.name, p.weekday)), [
        ('Superior A', 1),
        ('Inferior A', 2),
        ('Superior B', 4),
        ('Inferior B', 5),
      ]);
      final progPlanIds = plans.map((p) => p.id).toSet();
      final items = (await db.select(db.planExercises).get())
          .where((r) => progPlanIds.contains(r.planId))
          .toList();
      expect(items.length, 25);
      expect(
        (await db.select(db.programPrescriptions).get()).length,
        75,
      ); // 25 × 3 blocos
      expect((await db.select(db.programBlocks).get()).length, 3);

      final rows = await db.select(db.planExercises).get();
      final bulgaro = rows.firstWhere((r) => r.unilateral);
      expect(bulgaro.restSeconds, isNotNull);
      expect(rows.where((r) => r.repsUnit == 's').length, 1); // prancha
      expect(
        rows.every((r) => r.tempo == null || r.tempo!.contains('-')),
        isTrue,
      );
    },
  );

  test('reimportar o mesmo arquivo não duplica nada', () async {
    final ids = await mapAll(program);
    final a = await repo.install(
      program: program,
      json: json,
      startDate: '2026-11-25',
      exerciseIds: ids,
    );
    final b = await repo.install(
      program: program,
      json: json,
      startDate: '2026-12-01',
      exerciseIds: ids,
    );
    expect(b, a);
    expect((await db.select(db.programs).get()).length, 1);
    final progPlans = await (db.select(
      db.plans,
    )..where((p) => p.programId.isNotNull())).get();
    expect(progPlans.length, 4);
    expect((await repo.active())!.row.startDate, '2026-11-25');
  });

  test(
    'exercício sem correspondência confirmada: erro e nada gravado',
    () async {
      final ids = await mapAll(program)
        ..remove('Prancha');
      await expectLater(
        repo.install(
          program: program,
          json: json,
          startDate: '2026-11-25',
          exerciseIds: ids,
        ),
        throwsA(isA<StateError>()),
      );
      expect(await db.select(db.programs).get(), isEmpty);
      expect(
        await db
            .select(db.plans)
            .get()
            .then((l) => l.where((p) => p.programId != null)),
        isEmpty,
      );
    },
  );

  test('novo programa arquiva o anterior, esconde seus planos e preserva o histórico', () async {
    final ids = await mapAll(program);
    await repo.install(
      program: program,
      json: json,
      startDate: '2026-11-25',
      exerciseIds: ids,
    );
    final ex = ids.values.first;
    await db
        .into(db.setLogs)
        .insert(
          SetLogsCompanion.insert(
            uuid: 'u1',
            date: '2026-11-26',
            exerciseId: ex,
            setIndex: 1,
            reps: 8,
            weightKg: 12,
            rir: const Value(2),
          ),
        );
    await db
        .into(db.weightEntries)
        .insert(WeightEntriesCompanion.insert(date: '2026-11-26', kg: 59.5));
    await db
        .into(db.bodyMeasurements)
        .insert(
          BodyMeasurementsCompanion.insert(
            date: '2026-11-29',
            site: 'braco',
            side: 'left',
            state: 'relaxed',
            cm: 30,
          ),
        );

    final j2 = jsonEncode((jsonDecode(json) as Map)..['name'] = 'Programa 2');
    final p2 = parseProgram(j2).program!;
    await repo.install(
      program: p2,
      json: j2,
      startDate: '2027-03-01',
      exerciseIds: ids,
    );

    final all = await db.select(db.programs).get();
    expect(all.map((p) => p.status).toList()..sort(), ['active', 'archived']);
    expect((await repo.active())!.program.name, 'Programa 2');

    final visible = await PlanRepo(db).watchAll().first;
    // Só os planos do programa ativo aparecem (e os avulsos).
    expect(visible.where((p) => p.plan.programId != null).length, 4);
    final stored = await (db.select(
      db.plans,
    )..where((p) => p.programId.isNotNull())).get();
    expect(stored.length, 8); // os do programa arquivado continuam guardados

    expect((await db.select(db.setLogs).getSingle()).rir, 2);
    expect((await db.select(db.weightEntries).get()).length, 1);
    expect((await db.select(db.bodyMeasurements).get()).length, 1);
  });

  test('planos avulsos do usuário continuam aparecendo', () async {
    final planId = await PlanRepo(db).createPlan('Meu treino');
    final ids = await mapAll(program);
    await repo.install(
      program: program,
      json: json,
      startDate: '2026-11-25',
      exerciseIds: ids,
    );
    final names = (await PlanRepo(db).watchAll().first).map((p) => p.plan.name);
    expect(names, contains('Meu treino'));
    expect(planId, isPositive);
  });
}
