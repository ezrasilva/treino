import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/data/providers.dart';
import 'package:treino/data/repo/exercise_repo.dart';
import 'package:treino/data/repo/meal_repo.dart';
import 'package:treino/data/repo/set_log_repo.dart';
import 'package:treino/features/diet/controller/day_totals.dart';
import 'package:treino/features/diet/controller/diet_controller.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('soma diária de kcal e proteína', () async {
    final repo = MealRepo(db, DateTime.now);
    await repo.add(date: '2026-11-26', name: 'Café', kcal: 400, proteinG: 20);
    await repo.add(
      date: '2026-11-26',
      name: 'Almoço',
      kcal: 800,
      proteinG: 45.5,
    );
    await repo.add(date: '2026-11-25', name: 'Ontem', kcal: 999, proteinG: 99);

    final today = await repo.watchByDate('2026-11-26').first;
    final totals = sumMeals(today);
    expect(totals.kcal, 1200);
    expect(totals.proteinG, 65.5);
  });

  test('soma de lista vazia é zero', () {
    final t = sumMeals(const []);
    expect(t.kcal, 0);
    expect(t.proteinG, 0);
  });

  test('remover refeição atualiza a soma', () async {
    final repo = MealRepo(db, DateTime.now);
    await repo.add(date: '2026-11-26', name: 'A', kcal: 100, proteinG: 10);
    final meal = (await repo.watchByDate('2026-11-26').first).single;
    await repo.delete(meal.id);
    expect(sumMeals(await repo.watchByDate('2026-11-26').first).kcal, 0);
  });

  test('séries ganham uuid único e índice sequencial por exercício', () async {
    final exercises = ExerciseRepo(db);
    final supino = await exercises.add('Supino reto');
    final agacho = await exercises.add('Agachamento');
    final repo = SetLogRepo(db);
    await repo.add(
      date: '2026-11-26',
      exerciseId: supino,
      reps: 10,
      weightKg: 60,
    );
    await repo.add(
      date: '2026-11-26',
      exerciseId: supino,
      reps: 8,
      weightKg: 62.5,
    );
    await repo.add(
      date: '2026-11-26',
      exerciseId: agacho,
      reps: 10,
      weightKg: 80,
    );

    final sets = await repo.watchByDate('2026-11-26').first;
    expect(sets.map((s) => s.setIndex), [1, 2, 1]);
    expect(sets.map((s) => s.uuid).toSet().length, 3);
    expect((await repo.lastFor(supino))!.weightKg, 62.5);
  });

  test('"Hoje" acompanha a virada do dia', () async {
    var now = DateTime(2026, 11, 26, 23, 59, 50);
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => now),
        dayCheckIntervalProvider.overrideWithValue(
          const Duration(milliseconds: 10),
        ),
      ],
    );
    addTearDown(container.dispose);

    final daySub = container.listen(todayProvider, (_, _) {});
    expect(await container.read(todayProvider.future), '2026-11-26');
    final repo = container.read(mealRepoProvider);
    await repo.add(date: '2026-11-26', name: 'Ceia', kcal: 300, proteinG: 10);

    final sub = container.listen(totalsTodayProvider, (_, _) {});
    final mealsSub = container.listen(mealsTodayProvider, (_, _) {});
    await container.read(mealsTodayProvider.future);
    expect(container.read(totalsTodayProvider).kcal, 300);

    now = DateTime(2026, 11, 27, 0, 0, 10);
    // Espera o provider de dia reemitir e o fluxo de refeições trocar de dia.
    for (var i = 0; i < 100; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      if (container.read(todayProvider).value == '2026-11-27' &&
          container.read(mealsTodayProvider).hasValue &&
          container.read(totalsTodayProvider).kcal == 0) {
        break;
      }
    }
    expect(container.read(todayProvider).value, '2026-11-27');
    expect(container.read(totalsTodayProvider).kcal, 0);
    sub.close();
    mealsSub.close();
    daySub.close();
  });
}
