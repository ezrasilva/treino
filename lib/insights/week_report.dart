import '../data/db/app_database.dart';
import '../features/diet/weekly_summary.dart';

/// Carga de um exercício na semana.
class ExerciseWeek {
  const ExerciseWeek({
    required this.name,
    required this.sets,
    required this.maxKg,
    required this.repsAtMax,
    required this.volumeKg,
  });

  final String name;
  final int sets;
  final double maxKg;
  final int repsAtMax;

  /// Soma de carga × repetições (kg).
  final double volumeKg;
}

/// Resumo ESTRUTURADO dos últimos 7 dias, só com números que existem no banco.
/// É a única coisa que um provedor de IA recebe: nada é inventado nem estimado aqui;
/// o que não tem dado fica nulo e aparece como "sem dados".
class WeekReport {
  const WeekReport({
    required this.startDay,
    required this.endDay,
    required this.kcalGoal,
    required this.proteinGoalG,
    this.weightEntries = 0,
    this.weightStartKg,
    this.weightEndKg,
    this.trainingDays = 0,
    this.totalSets = 0,
    this.totalVolumeKg = 0,
    this.exercises = const [],
    this.dietDaysLogged = 0,
    this.avgKcal,
    this.avgProteinG,
    this.daysKcalGoal = 0,
    this.daysProteinGoal = 0,
    this.daysBothGoals = 0,
    this.sleepDays = 0,
    this.avgSleepMinutes,
    this.stepsDays = 0,
    this.avgSteps,
    this.hrDays = 0,
    this.avgHr,
  });

  final String startDay;
  final String endDay;
  final int kcalGoal;
  final int proteinGoalG;

  final int weightEntries;
  final double? weightStartKg;
  final double? weightEndKg;

  final int trainingDays;
  final int totalSets;
  final double totalVolumeKg;
  final List<ExerciseWeek> exercises;

  final int dietDaysLogged;
  final double? avgKcal;
  final double? avgProteinG;
  final int daysKcalGoal;
  final int daysProteinGoal;
  final int daysBothGoals;

  final int sleepDays;
  final double? avgSleepMinutes;
  final int stepsDays;
  final double? avgSteps;
  final int hrDays;
  final double? avgHr;

  /// Variação de peso na semana (kg), se houver ao menos 2 pesagens.
  double? get weightDeltaKg =>
      (weightEntries >= 2 && weightStartKg != null && weightEndKg != null)
      ? weightEndKg! - weightStartKg!
      : null;

  bool get hasAnyData =>
      weightEntries > 0 ||
      trainingDays > 0 ||
      dietDaysLogged > 0 ||
      sleepDays > 0 ||
      stepsDays > 0;
}

String _fmt(double v, [int decimals = 1]) =>
    (v == v.roundToDouble()
            ? v.toStringAsFixed(0)
            : v.toStringAsFixed(decimals))
        .replaceAll('.', ',');

String _sleep(double minutes) {
  final m = minutes.round();
  return '${m ~/ 60}h ${(m % 60).toString().padLeft(2, '0')}min';
}

/// Texto com os números da semana (em português). É EXATAMENTE o que vai para a IA e o
/// que o app mostra como "números em que as sugestões se baseiam".
extension WeekReportText on WeekReport {
  String toPromptText() {
    final b = StringBuffer()
      ..writeln('Período: $startDay a $endDay (7 dias).')
      ..writeln('Metas diárias: $kcalGoal kcal e $proteinGoalG g de proteína.')
      ..writeln();

    b.writeln('PESO');
    if (weightEntries == 0) {
      b.writeln('- sem pesagens na semana');
    } else if (weightDeltaKg != null) {
      final d = weightDeltaKg!;
      b.writeln(
        '- $weightEntries pesagens: de ${_fmt(weightStartKg!)} kg para ${_fmt(weightEndKg!)} kg '
        '(${d >= 0 ? '+' : '−'}${_fmt(d.abs())} kg)',
      );
    } else {
      b.writeln(
        '- 1 pesagem: ${_fmt(weightEndKg!)} kg (sem como medir variação)',
      );
    }

    b.writeln();
    b.writeln('TREINO');
    if (trainingDays == 0) {
      b.writeln('- nenhum treino registrado');
    } else {
      b.writeln(
        '- $trainingDays dias com treino, $totalSets séries, volume total ${_fmt(totalVolumeKg, 0)} kg (carga × repetições)',
      );
      for (final e in exercises) {
        b.writeln(
          '- ${e.name}: ${e.sets} séries, carga máxima ${_fmt(e.maxKg)} kg × ${e.repsAtMax}, volume ${_fmt(e.volumeKg, 0)} kg',
        );
      }
    }

    b.writeln();
    b.writeln('DIETA');
    if (dietDaysLogged == 0) {
      b.writeln('- nenhuma refeição registrada');
    } else {
      b.writeln(
        '- $dietDaysLogged de 7 dias com refeições registradas (as médias consideram só esses dias)',
      );
      b.writeln(
        '- média de ${_fmt(avgKcal!, 0)} kcal/dia e ${_fmt(avgProteinG!)} g de proteína/dia',
      );
      b.writeln(
        '- dias com a meta de calorias atingida: $daysKcalGoal; '
        'de proteína: $daysProteinGoal; das duas: $daysBothGoals',
      );
    }

    b.writeln();
    b.writeln('SAÚDE (Health Connect)');
    if (sleepDays == 0 && stepsDays == 0 && hrDays == 0) {
      b.writeln('- sem dados de saúde');
    } else {
      b.writeln(
        avgSleepMinutes == null
            ? '- sono: sem dados'
            : '- sono médio ${_sleep(avgSleepMinutes!)} ($sleepDays noites com dado)',
      );
      b.writeln(
        avgSteps == null
            ? '- passos: sem dados'
            : '- média de ${_fmt(avgSteps!, 0)} passos/dia ($stepsDays dias com dado)',
      );
      b.writeln(
        avgHr == null
            ? '- frequência cardíaca: sem dados'
            : '- frequência cardíaca média ${_fmt(avgHr!, 0)} bpm',
      );
    }
    return b.toString().trimRight();
  }
}

/// Monta o resumo dos 7 dias terminando em [endDay]. Função pura: só junta o que recebe.
///
/// [partialDay]: dia ainda em andamento (hoje). Os passos dele ficam fora da média, porque
/// o dia está incompleto e puxaria a média para baixo.
WeekReport buildWeekReport({
  required String endDay,
  required List<Meal> meals,
  required List<SetLog> sets,
  required Map<int, String> exerciseNames,
  required List<WeightEntry> weights,
  required List<DailyHealthRow> health,
  required int kcalGoal,
  required int proteinGoalG,
  String? partialDay,
}) {
  final days = lastSevenDays(endDay);
  final inWindow = days.toSet();

  // Peso.
  final w = weights.where((e) => inWindow.contains(e.date)).toList()
    ..sort((a, b) => a.date.compareTo(b.date));

  // Treino.
  final s = sets.where((e) => inWindow.contains(e.date)).toList();
  final trainingDays = s.map((e) => e.date).toSet().length;
  var volume = 0.0;
  final byExercise = <int, List<SetLog>>{};
  for (final e in s) {
    volume += e.weightKg * e.reps;
    byExercise.putIfAbsent(e.exerciseId, () => []).add(e);
  }
  final exercises = <ExerciseWeek>[
    for (final entry in byExercise.entries)
      () {
        final list = entry.value;
        final best = list.reduce((a, b) => b.weightKg > a.weightKg ? b : a);
        return ExerciseWeek(
          name: exerciseNames[entry.key] ?? 'Exercício ${entry.key}',
          sets: list.length,
          maxKg: best.weightKg,
          repsAtMax: best.reps,
          volumeKg: list.fold(0.0, (sum, e) => sum + e.weightKg * e.reps),
        );
      }(),
  ]..sort((a, b) => b.volumeKg.compareTo(a.volumeKg));

  // Dieta (reaproveita a mesma regra do cartão "Últimos 7 dias").
  final diet = summarizeWeek(
    endDay: endDay,
    meals: meals,
    kcalGoal: kcalGoal,
    proteinGoalG: proteinGoalG,
  );

  // Saúde.
  final h = health.where((e) => inWindow.contains(e.date)).toList();
  double? avg(Iterable<num> v) =>
      v.isEmpty ? null : v.fold<double>(0, (sum, e) => sum + e) / v.length;
  final sleeps = h
      .where((e) => e.sleepMinutes != null)
      .map((e) => e.sleepMinutes!)
      .toList();
  final steps = h
      .where((e) => e.steps != null && e.date != partialDay)
      .map((e) => e.steps!)
      .toList();
  final hrs = h.where((e) => e.avgHr != null).map((e) => e.avgHr!).toList();

  return WeekReport(
    startDay: days.first,
    endDay: days.last,
    kcalGoal: kcalGoal,
    proteinGoalG: proteinGoalG,
    weightEntries: w.length,
    weightStartKg: w.isEmpty ? null : w.first.kg,
    weightEndKg: w.isEmpty ? null : w.last.kg,
    trainingDays: trainingDays,
    totalSets: s.length,
    totalVolumeKg: volume,
    exercises: exercises.take(8).toList(),
    dietDaysLogged: diet.daysLogged,
    avgKcal: diet.daysLogged == 0 ? null : diet.avgKcal,
    avgProteinG: diet.daysLogged == 0 ? null : diet.avgProteinG,
    daysKcalGoal: diet.daysKcalGoal,
    daysProteinGoal: diet.daysProteinGoal,
    daysBothGoals: diet.daysBothGoals,
    sleepDays: sleeps.length,
    avgSleepMinutes: avg(sleeps),
    stepsDays: steps.length,
    avgSteps: avg(steps),
    hrDays: hrs.length,
    avgHr: avg(hrs),
  );
}
