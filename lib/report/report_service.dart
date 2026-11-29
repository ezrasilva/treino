import '../core/dates.dart';
import '../data/db/app_database.dart';
import '../data/repo/measurement_repo.dart';
import '../data/repo/meal_repo.dart';
import '../data/repo/plan_repo.dart';
import '../data/repo/program_repo.dart';
import '../data/repo/set_log_repo.dart';
import '../data/repo/weight_repo.dart';
import '../data/repo/health_repo.dart';
import '../program/program_plan.dart';
import '../program/progression.dart';
import 'treino_report.dart';

/// Busca no banco o que o relatório da semana precisa e monta o `treino-report/1`. Só leitura.
class ReportService {
  ReportService({
    required this.db,
    required this.meals,
    required this.sets,
    required this.weights,
    required this.health,
    required this.measurements,
    required this.plans,
    required this.programs,
    required this.now,
  });

  final AppDatabase db;
  final MealRepo meals;
  final SetLogRepo sets;
  final WeightRepo weights;
  final HealthRepo health;
  final MeasurementRepo measurements;
  final PlanRepo plans;
  final ProgramRepo programs;
  final DateTime Function() now;

  /// Segunda-feira da semana que está [weeksAgo] semanas antes da atual.
  DateTime mondayOfWeek({int weeksAgo = 0}) {
    final m = mondayOf(now());
    return DateTime(m.year, m.month, m.day - 7 * weeksAgo);
  }

  Future<Map<String, dynamic>> build({
    required int kcalGoal,
    required int proteinGoalG,
    int weeksAgo = 0,
  }) async {
    final monday = mondayOfWeek(weeksAgo: weeksAgo);
    final sunday = DateTime(monday.year, monday.month, monday.day + 6);
    final from = dayKey(monday), to = dayKey(sunday);

    final weekSets = await sets.watchRange(from, to).first;
    final previous = <int, List<List<SetResult>>>{};
    for (final id in {for (final s in weekSets) s.exerciseId}) {
      final sessions = await sets.sessionsBefore(id, from, limit: 2);
      previous[id] = [
        for (final s in sessions)
          [for (final l in s) SetResult(l.weightKg, l.reps, rir: l.rir)],
      ];
    }
    return buildTreinoReport(
      ReportInput(
        monday: monday,
        sets: weekSets,
        exerciseNames: {
          for (final e in await db.select(db.exercises).get()) e.id: e.name,
        },
        previousSessions: previous,
        plans: await plans.watchAll().first,
        program: await programs.active(),
        weights: await weights.watchHistory().first,
        measurements: await measurements.between(from, to),
        meals: await meals.watchRange(from, to).first,
        health: await health.watchRange(from, to).first,
        kcalGoal: kcalGoal,
        proteinGoalG: proteinGoalG,
        today: now(),
      ),
    );
  }
}
