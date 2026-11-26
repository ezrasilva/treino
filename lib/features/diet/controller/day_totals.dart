import '../../../data/db/app_database.dart';

class DayTotals {
  const DayTotals(this.kcal, this.proteinG);

  final int kcal;
  final double proteinG;
}

/// Soma de kcal e proteína de uma lista de refeições.
DayTotals sumMeals(Iterable<Meal> meals) {
  var kcal = 0;
  var protein = 0.0;
  for (final m in meals) {
    kcal += m.kcal;
    protein += m.proteinG;
  }
  return DayTotals(kcal, protein);
}
