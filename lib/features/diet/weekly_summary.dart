import '../../core/dates.dart';
import '../../data/db/app_database.dart';

/// Resumo dos últimos 7 dias (incluindo o dia final).
class WeeklySummary {
  const WeeklySummary({
    required this.daysLogged,
    required this.avgKcal,
    required this.avgProteinG,
    required this.daysKcalGoal,
    required this.daysProteinGoal,
    required this.daysBothGoals,
  });

  /// Dias (de 7) com ao menos uma refeição registrada.
  final int daysLogged;

  /// Médias só sobre os dias registrados (dia sem registro não puxa a média para 0).
  final double avgKcal;
  final double avgProteinG;

  /// Dias em que a meta foi atingida (total do dia >= meta).
  final int daysKcalGoal;
  final int daysProteinGoal;
  final int daysBothGoals;
}

/// Os 7 dias terminando em [endDay] (`yyyy-MM-dd`), do mais antigo ao mais novo.
List<String> lastSevenDays(String endDay) {
  final end = DateTime.parse(endDay);
  return [
    for (var i = 6; i >= 0; i--)
      dayKey(DateTime(end.year, end.month, end.day - i)),
  ];
}

WeeklySummary summarizeWeek({
  required String endDay,
  required List<Meal> meals,
  required int kcalGoal,
  required int proteinGoalG,
}) {
  final days = lastSevenDays(endDay);
  final kcalByDay = <String, int>{};
  final proteinByDay = <String, double>{};
  for (final m in meals) {
    if (!days.contains(m.date)) continue;
    kcalByDay[m.date] = (kcalByDay[m.date] ?? 0) + m.kcal;
    proteinByDay[m.date] = (proteinByDay[m.date] ?? 0) + m.proteinG;
  }

  final logged = kcalByDay.keys.toList();
  var kcalHit = 0, proteinHit = 0, bothHit = 0;
  var kcalSum = 0;
  var proteinSum = 0.0;
  for (final d in logged) {
    final k = kcalByDay[d]!;
    final p = proteinByDay[d]!;
    kcalSum += k;
    proteinSum += p;
    final kOk = k >= kcalGoal;
    final pOk = p >= proteinGoalG;
    if (kOk) kcalHit++;
    if (pOk) proteinHit++;
    if (kOk && pOk) bothHit++;
  }

  return WeeklySummary(
    daysLogged: logged.length,
    avgKcal: logged.isEmpty ? 0 : kcalSum / logged.length,
    avgProteinG: logged.isEmpty ? 0 : proteinSum / logged.length,
    daysKcalGoal: kcalHit,
    daysProteinGoal: proteinHit,
    daysBothGoals: bothHit,
  );
}
