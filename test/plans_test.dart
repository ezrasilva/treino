import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/data/repo/exercise_repo.dart';
import 'package:treino/data/repo/plan_repo.dart';
import 'package:treino/data/repo/set_log_repo.dart';

void main() {
  late AppDatabase db;
  late PlanRepo plans;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    plans = PlanRepo(db);
  });
  tearDown(() => db.close());

  test('banco novo já vem com os 4 planos iniciais', () async {
    final all = await plans.watchAll().first;
    expect(all.map((p) => p.plan.name), [
      'Superior A',
      'Inferior A',
      'Superior B',
      'Inferior B',
    ]);
    expect(all.first.items.length, 5);
    expect(all.first.items.first.exercise.name, 'Supino reto');
    expect(all.first.totalSets, 15);
  });

  test('plano por dia da semana', () async {
    final all = await plans.watchAll().first;
    expect(planForWeekday(all, DateTime.monday)!.plan.name, 'Superior A');
    expect(planForWeekday(all, DateTime.tuesday)!.plan.name, 'Inferior A');
    expect(planForWeekday(all, DateTime.thursday)!.plan.name, 'Superior B');
    expect(planForWeekday(all, DateTime.friday)!.plan.name, 'Inferior B');
  });

  test('quarta, sábado e domingo são descanso', () async {
    final all = await plans.watchAll().first;
    expect(planForWeekday(all, DateTime.wednesday), isNull);
    expect(planForWeekday(all, DateTime.saturday), isNull);
    expect(planForWeekday(all, DateTime.sunday), isNull);
  });

  test('plano criado pelo usuário aparece no dia configurado', () async {
    final exercises = ExerciseRepo(db);
    final id = await plans.createPlan('Full body', weekday: DateTime.wednesday);
    await plans.addExercise(
      id,
      await exercises.add('Burpee'),
      sets: 4,
      scheme: '4x10',
    );

    final all = await plans.watchAll().first;
    final wed = planForWeekday(all, DateTime.wednesday)!;
    expect(wed.plan.name, 'Full body');
    expect(wed.items.single.exercise.name, 'Burpee');
    expect(wed.items.single.link.scheme, '4x10');
    expect(wed.totalSets, 4);
  });

  test('reordenar exercícios do plano grava a nova ordem', () async {
    final before = (await plans.watchAll().first).first;
    final ids = before.items.map((i) => i.link.id).toList();
    final reversed = ids.reversed.toList();
    await plans.reorder(reversed);

    final after = (await plans.watchAll().first).first;
    expect(after.items.map((i) => i.link.id), reversed);
  });

  test('editar e remover item do plano', () async {
    final first = (await plans.watchAll().first).first;
    final item = first.items.first;
    await plans.updateItem(item.link.id, sets: 5, scheme: '5x5');
    var again = (await plans.watchAll().first).first;
    expect(again.items.first.link.sets, 5);
    expect(again.items.first.link.scheme, '5x5');

    await plans.removeItem(item.link.id);
    again = (await plans.watchAll().first).first;
    expect(again.items.length, first.items.length - 1);
  });

  test(
    'apagar plano remove os vínculos mas mantém exercícios e séries',
    () async {
      final first = (await plans.watchAll().first).first;
      final exercise = first.items.first.exercise;
      await SetLogRepo(db).add(
        date: '2026-11-26',
        exerciseId: exercise.id,
        reps: 10,
        weightKg: 60,
      );

      await plans.deletePlan(first.plan.id);

      final all = await plans.watchAll().first;
      expect(all.any((p) => p.plan.id == first.plan.id), isFalse);
      final logs = await SetLogRepo(db).watchByDate('2026-11-26').first;
      expect(logs.length, 1);
      expect(
        (await db.select(db.exercises).get()).any((e) => e.id == exercise.id),
        isTrue,
      );
    },
  );

  test('exercício com série registrada não pode ser apagado', () async {
    final exercises = ExerciseRepo(db);
    final id = await exercises.add('Remo');
    await SetLogRepo(db)
        .add(date: '2026-11-26', exerciseId: id, reps: 8, weightKg: 40);
    expect(await exercises.delete(id), isFalse);
    expect(await exercises.logCount(id), 1);

    final sem = await exercises.add('Sem uso');
    expect(await exercises.delete(sem), isTrue);
  });

  test('criar exercício com nome repetido devolve o existente', () async {
    final exercises = ExerciseRepo(db);
    final a = await exercises.add('Supino reto');
    final b = await exercises.add('  supino RETO ');
    expect(a, b);
  });

  test('carga máxima por exercício', () async {
    final exercises = ExerciseRepo(db);
    final id = await exercises.add('Supino reto');
    final repo = SetLogRepo(db);
    await repo.add(date: '2026-11-20', exerciseId: id, reps: 10, weightKg: 60);
    await repo.add(date: '2026-11-22', exerciseId: id, reps: 6, weightKg: 80);
    await repo.add(date: '2026-11-24', exerciseId: id, reps: 8, weightKg: 70);

    final max = (await repo.watchMaxLoads().first).single;
    expect(max.exerciseName, 'Supino reto');
    expect(max.maxKg, 80);
    expect(max.reps, 6);
    expect(max.date, '2026-11-22');
  });
}
