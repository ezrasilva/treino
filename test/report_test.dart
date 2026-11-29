import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show InsertMode, Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/data/health/health_models.dart';
import 'package:treino/data/repo/health_repo.dart';
import 'package:treino/data/repo/meal_repo.dart';
import 'package:treino/data/repo/measurement_repo.dart';
import 'package:treino/data/repo/plan_repo.dart';
import 'package:treino/data/repo/program_repo.dart';
import 'package:treino/data/repo/set_log_repo.dart';
import 'package:treino/data/repo/weight_repo.dart';
import 'package:treino/program/program.dart';
import 'package:treino/report/report_service.dart';
import 'package:treino/report/treino_report.dart';

void main() {
  test('semana ISO: virada de ano e semana 53', () {
    expect(isoWeekId(DateTime(2026, 11, 23)), '2026-W48');
    expect(isoWeekId(DateTime(2026, 12, 28)), '2026-W53');
    expect(isoWeekId(DateTime(2027, 1, 4)), '2027-W01');
    expect(isoWeekId(DateTime(2024, 12, 30)), '2025-W01');
    expect(isoWeekId(DateTime(2020, 12, 28)), '2020-W53');
  });

  group('relatório gerado do banco', () {
    late AppDatabase db;
    late ReportService svc;
    // Quarta 02/12/2026: a semana atual é 2026-W49 (30/11 a 06/12).
    final now = DateTime(2026, 12, 2, 20);

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      svc = ReportService(
        db: db,
        meals: MealRepo(db, () => now),
        sets: SetLogRepo(db),
        weights: WeightRepo(db),
        health: HealthRepo(db, () => now),
        measurements: MeasurementRepo(db),
        plans: PlanRepo(db),
        programs: ProgramRepo(db, () => now),
        now: () => now,
      );
    });
    tearDown(() => db.close());

    Future<void> installProgram() async {
      final json = File('docs/programas/hipertrofia-12-semanas.json')
          .readAsStringSync();
      final p = parseProgram(json).program!;
      final ids = <String, int>{};
      for (final s in p.sessions) {
        for (final e in s.exercises) {
          await db
              .into(db.exercises)
              .insert(
                ExercisesCompanion.insert(name: e.exercise),
                mode: InsertMode.insertOrIgnore,
              );
          ids[e.exercise] =
              await (db.select(db.exercises)
                    ..where((x) => x.name.equals(e.exercise)))
                  .map((x) => x.id)
                  .getSingle();
        }
      }
      // Início em 25/11: a semana de 30/11 é a semana 2.
      await ProgramRepo(db, () => now).install(
        program: p,
        json: json,
        startDate: '2026-11-25',
        exerciseIds: ids,
      );
    }

    Future<int> exId(String name) => (db.select(
      db.exercises,
    )..where((x) => x.name.equals(name))).map((x) => x.id).getSingle();

    Future<void> logSet(
      String date,
      int ex,
      int i,
      double kg,
      int reps, {
      int? rir,
      String? side,
    }) => db
        .into(db.setLogs)
        .insert(
          SetLogsCompanion.insert(
            uuid: '$date-$ex-$i',
            date: date,
            exerciseId: ex,
            setIndex: i,
            reps: reps,
            weightKg: kg,
            rir: Value(rir),
            side: Value(side),
          ),
        )
        .then((_) {});

    test('sem nada registrado: válido, vazio e sem inventar números', () async {
      final r = await svc.build(kcalGoal: 2600, proteinGoalG: 90);
      expect(validateReport(r), isEmpty);
      expect(r['weekId'], '2026-W49');
      expect(r['program'], isNull);
      expect((r['adherence'] as Map)['plannedSessions'], isNull);
      expect((r['adherence'] as Map)['doneSessions'], 0);
      expect(r['sessions'], isEmpty);
      final n = r['nutrition'] as Map;
      expect(
        (n['avgKcal'], n['avgProteinG'], n['daysLogged']),
        (null, null, 0),
      );
      expect((n['kcalGoal'], n['proteinGoalG']), (2600, 90));
      expect(r['health'], {
        'avgSleepHours': null,
        'nightsUnder5h': null,
        'avgSteps': null,
      });
      expect((r['bodyweight'] as Map)['weeklyChangeKg'], isNull);
      expect(r['flags'], isEmpty);
    });

    test('com programa e dados: sessões, alvo, RIR, lado, peso, medidas, dieta e saúde', () async {
      await installProgram();
      final supino = await exId('Supino reto com halteres');
      await logSet('2026-11-30', supino, 1, 12, 10, rir: 3);
      await logSet('2026-11-30', supino, 2, 12, 9, rir: 2, side: null);
      final bulgaro = await exId('Agachamento búlgaro (ou afundo)');
      await logSet('2026-12-02', bulgaro, 1, 10, 8, rir: 2, side: 'left');
      await logSet(
        '2026-11-27',
        supino,
        1,
        10,
        10,
      ); // semana anterior: fora do relatório
      await db
          .into(db.weightEntries)
          .insert(WeightEntriesCompanion.insert(date: '2026-11-30', kg: 59.5));
      await db
          .into(db.weightEntries)
          .insert(WeightEntriesCompanion.insert(date: '2026-12-02', kg: 59.9));
      await MeasurementRepo(db).add(
        date: '2026-12-01',
        site: 'braco',
        side: 'left',
        state: 'relaxed',
        cm: 31,
      );
      await MeasurementRepo(db).add(
        date: '2026-11-20',
        site: 'braco',
        side: 'left',
        state: 'relaxed',
        cm: 30,
      );
      await db
          .into(db.meals)
          .insert(
            MealsCompanion.insert(
              date: '2026-12-01',
              name: 'Almoço',
              kcal: 700,
              proteinG: 40,
              createdAt: 1,
            ),
          );
      await db
          .into(db.meals)
          .insert(
            MealsCompanion.insert(
              date: '2026-12-01',
              name: 'Jantar',
              kcal: 500,
              proteinG: 30,
              createdAt: 2,
            ),
          );
      await HealthRepo(db, () => now).upsert(
        const DayHealth(date: '2026-12-01', sleepMinutes: 420, steps: 8000),
      );

      final r = await svc.build(kcalGoal: 2600, proteinGoalG: 90);
      expect(validateReport(r), isEmpty, reason: validateReport(r).join('; '));
      expect(r['program'], {
        'name': 'Hipertrofia, definição e força — 12 semanas',
        'week': 2,
        'block': 1,
        'isDeload': false,
      });
      expect((r['adherence'] as Map), {
        'plannedSessions': 4,
        'doneSessions': 2,
      });

      final sessions = (r['sessions'] as List).cast<Map<String, dynamic>>();
      expect(sessions.map((s) => s['date']), ['2026-11-30', '2026-12-02']);
      expect(sessions.first['name'], 'Superior A');
      final ex = (sessions.first['exercises'] as List).single as Map;
      expect(ex['exercise'], 'Supino reto com halteres');
      expect(ex['target'], {'sets': 3, 'reps': '8-10', 'rir': '2'});
      expect((ex['sets'] as List).map((s) => (s as Map)['rir']), [3, 2]);
      final bs =
          ((sessions.last['exercises'] as List).single as Map)['sets'] as List;
      expect((bs.single as Map)['side'], 'left');

      final bw = r['bodyweight'] as Map;
      expect((bw['entries'] as List).length, 2);
      expect(bw['weeklyChangeKg'], 0.4);
      expect((r['measurements'] as List).single, {
        'date': '2026-12-01',
        'site': 'braco',
        'side': 'left',
        'state': 'relaxed',
        'cm': 31.0,
      });
      final n = r['nutrition'] as Map;
      expect(
        (n['avgKcal'], n['avgProteinG'], n['daysLogged']),
        (1200, 70.0, 1),
      );
      final h = r['health'] as Map;
      expect(
        (h['avgSleepHours'], h['nightsUnder5h'], h['avgSteps']),
        (7.0, 0, 8000),
      );
    });

    test('série sem RIR (ex.: relógio antigo) sai com rir nulo', () async {
      final ex = (await db.select(db.exercises).get()).first.id;
      await logSet('2026-12-01', ex, 1, 20, 10);
      final r = await svc.build(kcalGoal: 2600, proteinGoalG: 90);
      final set =
          ((((r['sessions'] as List).single as Map)['exercises'] as List).single
                  as Map)['sets']
              as List;
      expect((set.single as Map)['rir'], isNull);
      expect((set.single as Map)['side'], isNull);
      expect(validateReport(r), isEmpty);
    });

    test('alerta: piso de repetições falhado em 2 sessões seguidas', () async {
      await installProgram();
      final supino = await exId('Supino reto com halteres');
      await logSet('2026-11-26', supino, 1, 12, 6); // anterior à semana
      await logSet('2026-11-26', supino, 2, 12, 6);
      await logSet('2026-11-26', supino, 3, 12, 7);
      await logSet('2026-11-30', supino, 1, 12, 6);
      await logSet('2026-11-30', supino, 2, 12, 7);
      await logSet('2026-11-30', supino, 3, 12, 6);
      final r = await svc.build(kcalGoal: 2600, proteinGoalG: 90);
      expect(r['flags'], ['failedRepFloorTwiceInRow:Supino reto com halteres']);
    });

    test('semana passada usa as datas e o weekId dela', () async {
      final r = await svc.build(kcalGoal: 2600, proteinGoalG: 90, weeksAgo: 1);
      expect(r['weekId'], '2026-W48');
      expect(r['period'], {'from': '2026-11-23', 'to': '2026-11-29'});
    });

    test('o JSON gerado é estável e cabe no limite', () async {
      final r = await svc.build(kcalGoal: 2600, proteinGoalG: 90);
      final text = reportToJson(r);
      expect(jsonDecode(text), r);
      expect(utf8.encode(text).length, lessThan(reportMaxBytes));
    });
  });

  group('validador do formato', () {
    Map<String, dynamic> ok() => {
      'schema': 'treino-report/1',
      'weekId': '2026-W48',
      'period': {'from': '2026-11-23', 'to': '2026-11-29'},
      'program': null,
      'adherence': {'plannedSessions': null, 'doneSessions': 0},
      'sessions': [],
      'bodyweight': {'entries': [], 'weeklyChangeKg': null},
      'measurements': [],
      'nutrition': {},
      'health': {},
      'flags': [],
    };
    test('aceita o mínimo válido', () => expect(validateReport(ok()), isEmpty));
    test('recusa schema errado, weekId ruim e período incoerente', () {
      expect(validateReport(ok()..['schema'] = 'treino-report/2'), isNotEmpty);
      expect(validateReport(ok()..['weekId'] = '2026-48'), isNotEmpty);
      expect(validateReport(ok()..['weekId'] = '2026-W47'), isNotEmpty);
    });
    test('recusa RIR e lado inválidos e medida fora do formato', () {
      final bad = ok()
        ..['sessions'] = [
          {
            'date': '2026-11-23',
            'name': 'A',
            'exercises': [
              {
                'exercise': 'X',
                'sets': [
                  {'index': 1, 'kg': 10, 'reps': 8, 'rir': 5, 'side': null},
                ],
              },
              {
                'exercise': 'Y',
                'sets': [
                  {
                    'index': 1,
                    'kg': 10,
                    'reps': 8,
                    'rir': null,
                    'side': 'meio',
                  },
                ],
              },
            ],
          },
        ]
        ..['measurements'] = [
          {
            'date': '2026-11-23',
            'site': 'pescoco',
            'side': 'left',
            'state': 'relaxed',
            'cm': 1,
          },
        ];
      expect(validateReport(bad).length, 3);
    });
    test('recusa o que não é objeto', () {
      expect(validateReport([]), isNotEmpty);
      expect(validateReport(null), isNotEmpty);
    });
  });
}
