import '../core/dates.dart';
import '../data/db/app_database.dart';
import '../data/repo/health_repo.dart';
import '../data/repo/meal_repo.dart';
import '../data/repo/set_log_repo.dart';
import '../data/repo/weight_repo.dart';
import '../features/diet/weekly_summary.dart';
import 'week_report.dart';

/// Lê os 7 dias do banco e monta o [WeekReport]. Só leitura.
class WeekReportService {
  WeekReportService({
    required this.db,
    required this.meals,
    required this.sets,
    required this.weights,
    required this.health,
    required this.now,
  });

  final AppDatabase db;
  final MealRepo meals;
  final SetLogRepo sets;
  final WeightRepo weights;
  final HealthRepo health;
  final DateTime Function() now;

  Future<WeekReport> build({
    required int kcalGoal,
    required int proteinGoalG,
  }) async {
    final today = dayKey(now());
    final days = lastSevenDays(today);
    final names = {
      for (final e in await db.select(db.exercises).get()) e.id: e.name,
    };
    return buildWeekReport(
      endDay: today,
      meals: await meals.watchRange(days.first, days.last).first,
      sets: await sets.watchRange(days.first, days.last).first,
      exerciseNames: names,
      weights: await weights.watchHistory().first,
      health: await health.watchRange(days.first, days.last).first,
      kcalGoal: kcalGoal,
      proteinGoalG: proteinGoalG,
      partialDay: today, // hoje ainda está em andamento: os passos dele não entram na média
    );
  }
}
