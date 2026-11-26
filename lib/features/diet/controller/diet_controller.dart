import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/db/app_database.dart';
import '../../../core/dates.dart';
import '../../../data/providers.dart';
import '../../settings/controller/goals_controller.dart';
import '../weekly_summary.dart';
import 'day_totals.dart';

/// Refeições do dia atual; troca de fluxo sozinho na virada do dia.
final mealsTodayProvider = StreamProvider<List<Meal>>((ref) async* {
  final day = await ref.watch(todayProvider.future);
  yield* ref.watch(mealRepoProvider).watchByDate(day);
});

final totalsTodayProvider = Provider<DayTotals>((ref) {
  final meals = ref.watch(mealsTodayProvider).value ?? const <Meal>[];
  return sumMeals(meals);
});

/// Resumo dos últimos 7 dias, acompanhando a virada do dia e a mudança de metas.
final weeklySummaryProvider = StreamProvider<WeeklySummary>((ref) async* {
  final day = await ref.watch(todayProvider.future);
  final goals = ref.watch(goalsProvider);
  final days = lastSevenDays(day);
  yield* ref
      .watch(mealRepoProvider)
      .watchRange(days.first, days.last)
      .map(
        (meals) => summarizeWeek(
          endDay: day,
          meals: meals,
          kcalGoal: goals.kcal,
          proteinGoalG: goals.proteinG,
        ),
      );
});

/// Base de alimentos (TACO + produtos em cache + os do usuário).
final foodsProvider = StreamProvider<List<Food>>(
  (ref) => ref.watch(foodRepoProvider).watchAll(),
);

final favoritesProvider = StreamProvider<List<FavoriteMeal>>(
  (ref) => ref.watch(favoriteRepoProvider).watchAll(),
);

class DietActions {
  DietActions(this._ref);

  final Ref _ref;

  Future<void> addMeal({
    required String name,
    required int kcal,
    required double proteinG,
  }) async {
    final day = dayKey(_ref.read(clockProvider)());
    await _ref
        .read(mealRepoProvider)
        .add(date: day, name: name, kcal: kcal, proteinG: proteinG);
  }

  Future<void> deleteMeal(int id) => _ref.read(mealRepoProvider).delete(id);

  /// Salva uma refeição já lançada como favorita.
  Future<void> favoriteMeal(Meal m) => _ref
      .read(favoriteRepoProvider)
      .save(name: m.name, kcal: m.kcal, proteinG: m.proteinG);

  /// Relança uma favorita hoje com um toque.
  Future<void> addFavorite(FavoriteMeal f) =>
      addMeal(name: f.name, kcal: f.kcal, proteinG: f.proteinG);

  Future<void> deleteFavorite(int id) =>
      _ref.read(favoriteRepoProvider).delete(id);
}

final dietActionsProvider = Provider<DietActions>(DietActions.new);
