import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/db/app_database.dart';
import '../../../core/dates.dart';
import '../../../data/providers.dart';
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
}

final dietActionsProvider = Provider<DietActions>(DietActions.new);
