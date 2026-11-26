import 'package:flutter_test/flutter_test.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/features/diet/weekly_summary.dart';

Meal _m(int id, String date, int kcal, double p) =>
    Meal(id: id, date: date, name: 'x', kcal: kcal, proteinG: p, createdAt: id);

void main() {
  test('os 7 dias terminam no dia final, atravessando o mês', () {
    expect(lastSevenDays('2026-12-03'), [
      '2026-11-27',
      '2026-11-28',
      '2026-11-29',
      '2026-11-30',
      '2026-12-01',
      '2026-12-02',
      '2026-12-03',
    ]);
  });

  test('médias só dos dias registrados e dias que bateram a meta', () {
    final meals = [
      _m(1, '2026-11-26', 1500, 50),
      _m(2, '2026-11-26', 1200, 45), // dia 26: 2700 kcal, 95 g -> bateu as duas
      _m(3, '2026-11-25', 2000, 100), // 2000 kcal (não bateu), 100 g (bateu)
      _m(4, '2026-11-24', 2600, 60), // kcal bateu, proteína não
      _m(5, '2026-11-10', 9999, 999), // fora da janela
    ];
    final s = summarizeWeek(
      endDay: '2026-11-26',
      meals: meals,
      kcalGoal: 2600,
      proteinGoalG: 90,
    );
    expect(s.daysLogged, 3);
    expect(s.avgKcal, closeTo((2700 + 2000 + 2600) / 3, 1e-9));
    expect(s.avgProteinG, closeTo((95 + 100 + 60) / 3, 1e-9));
    expect((s.daysKcalGoal, s.daysProteinGoal, s.daysBothGoals), (2, 2, 1));
  });

  test('sem refeições: zeros, sem dividir por zero', () {
    final s = summarizeWeek(
      endDay: '2026-11-26',
      meals: [],
      kcalGoal: 2600,
      proteinGoalG: 90,
    );
    expect(
      (s.daysLogged, s.avgKcal, s.avgProteinG, s.daysBothGoals),
      (0, 0.0, 0.0, 0),
    );
  });

  test('a meta é o limite: exatamente igual conta como atingida', () {
    final s = summarizeWeek(
      endDay: '2026-11-26',
      meals: [_m(1, '2026-11-26', 2600, 90)],
      kcalGoal: 2600,
      proteinGoalG: 90,
    );
    expect(s.daysBothGoals, 1);
  });
}
