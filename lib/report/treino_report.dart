import 'dart:convert';

import '../data/db/app_database.dart';
import '../data/repo/plan_repo.dart';
import '../data/repo/program_repo.dart';
import '../insights/week_report.dart';
import '../program/program_plan.dart';
import '../program/progression.dart';

/// Formato `treino-report/1` (ver `docs/formatos/treino-report-1.md`).
/// SÓ números reais do banco; campo sem dado fica nulo, nunca se estima.
const reportSchema = 'treino-report/1';
const reportMaxBytes = 256 * 1024;

/// Semana ISO ("2026-W48") da segunda-feira [monday].
String isoWeekId(DateTime monday) {
  final d = DateTime.utc(monday.year, monday.month, monday.day);
  // A quinta-feira da semana decide o ano ISO.
  final thursday = d.add(Duration(days: 4 - d.weekday));
  final jan1 = DateTime.utc(thursday.year, 1, 1);
  final week = (thursday.difference(jan1).inDays ~/ 7) + 1;
  return '${thursday.year}-W${week.toString().padLeft(2, '0')}';
}

double? _round1(double? v) => v == null ? null : (v * 10).round() / 10;

/// Tudo que o relatório lê, já buscado (a função é pura e testável).
class ReportInput {
  const ReportInput({
    required this.monday,
    required this.sets,
    required this.exerciseNames,
    required this.previousSessions,
    required this.plans,
    required this.weights,
    required this.measurements,
    required this.meals,
    required this.health,
    required this.kcalGoal,
    required this.proteinGoalG,
    this.program,
    this.today,
  });

  /// Segunda-feira da semana (data local).
  final DateTime monday;

  /// Séries da semana (segunda a domingo).
  final List<SetLog> sets;
  final Map<int, String> exerciseNames;

  /// Sessões ANTERIORES à semana por exercício (da mais recente à mais antiga), para os alertas.
  final Map<int, List<List<SetResult>>> previousSessions;
  final List<PlanWithItems> plans;
  final ActiveProgram? program;
  final List<WeightEntry> weights;
  final List<BodyMeasurement> measurements;
  final List<Meal> meals;
  final List<DailyHealthRow> health;
  final int kcalGoal;
  final int proteinGoalG;

  /// Hoje, para não contar os passos de um dia em andamento.
  final DateTime? today;
}

Map<String, dynamic> buildTreinoReport(ReportInput i) {
  final monday = DateTime(i.monday.year, i.monday.month, i.monday.day);
  final sunday = monday.add(const Duration(days: 6));
  String key(DateTime d) => dayString(DateTime.utc(d.year, d.month, d.day));
  final from = key(monday), to = key(sunday);
  bool inWeek(String d) => d.compareTo(from) >= 0 && d.compareTo(to) <= 0;

  // Programa e alvos da semana.
  final active = i.program;
  final week = active == null ? 0 : programWeek(active.row.startDate, monday);
  final running = active != null && week >= 1 && week <= active.program.weeks;
  final targets = running
      ? weekTargetsByItem(active, i.plans, monday)
      : const <int, ({dynamic exercise, WeekTarget target})>{};
  final targetByExercise = <int, WeekTarget>{};
  final planNameByWeekday = <int, String>{};
  if (running) {
    for (final p in i.plans.where((p) => p.plan.programId == active.row.id)) {
      if (p.plan.weekday != null) {
        planNameByWeekday[p.plan.weekday!] = p.plan.name;
      }
      for (final it in p.items) {
        final t = targets[it.link.id];
        if (t != null) targetByExercise[it.exercise.id] = t.target;
      }
    }
  }

  // Sessões (um dia com séries = uma sessão feita).
  final weekSets = i.sets.where((s) => inWeek(s.date)).toList()
    ..sort(
      (a, b) =>
          a.date != b.date ? a.date.compareTo(b.date) : a.id.compareTo(b.id),
    );
  final byDate = <String, List<SetLog>>{};
  for (final s in weekSets) {
    byDate.putIfAbsent(s.date, () => []).add(s);
  }
  final sessions = <Map<String, dynamic>>[];
  for (final e in byDate.entries) {
    final weekday = DateTime.parse(e.key).weekday;
    final byEx = <int, List<SetLog>>{};
    for (final s in e.value) {
      byEx.putIfAbsent(s.exerciseId, () => []).add(s);
    }
    sessions.add({
      'date': e.key,
      'name': planNameByWeekday[weekday] ?? _planNameFor(i.plans, weekday),
      'exercises': [
        for (final x in byEx.entries)
          {
            'exercise': i.exerciseNames[x.key] ?? 'Exercício ${x.key}',
            'target': targetByExercise[x.key] == null
                ? null
                : {
                    'sets': targetByExercise[x.key]!.sets,
                    'reps': targetByExercise[x.key]!.reps.toString(),
                    'rir': targetByExercise[x.key]!.rirText,
                  },
            'sets': [
              for (final s in x.value)
                {
                  'index': s.setIndex,
                  'kg': s.weightKg,
                  'reps': s.reps,
                  'rir': s.rir,
                  'side': s.side,
                },
            ],
          },
      ],
    });
  }

  // Peso.
  final w = i.weights.where((e) => inWeek(e.date)).toList()
    ..sort(
      (a, b) =>
          a.date != b.date ? a.date.compareTo(b.date) : a.id.compareTo(b.id),
    );
  final weightEntries = [
    for (final e in w) {'date': e.date, 'kg': e.kg},
  ];
  final weeklyChange = w.length >= 2 ? _round1(w.last.kg - w.first.kg) : null;

  // Dieta e saúde: mesma conta do resumo da semana (segunda a domingo).
  final base = buildWeekReport(
    endDay: to,
    meals: i.meals,
    sets: const [],
    exerciseNames: const {},
    weights: const [],
    health: i.health,
    kcalGoal: i.kcalGoal,
    proteinGoalG: i.proteinGoalG,
    partialDay: i.today == null ? null : key(i.today!),
  );
  final healthRows = i.health.where((h) => inWeek(h.date)).toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  final sleepRows = healthRows.where((h) => h.sleepMinutes != null).toList();

  // Alertas objetivos (dor e sensações não entram).
  final flags = <String>[];
  if (running) {
    for (final entry in targetByExercise.entries) {
      final id = entry.key;
      final t = entry.value;
      if (t.kind == WeekKind.deload || t.kind == WeekKind.calibration) continue;
      final inThis = [
        for (final d in byDate.entries)
          [
            for (final s in d.value.where((s) => s.exerciseId == id))
              SetResult(s.weightKg, s.reps, rir: s.rir),
          ],
      ].where((l) => l.isNotEmpty).toList();
      final prev = (i.previousSessions[id] ?? const []).reversed.toList();
      if (failedFloorTwice([...prev, ...inThis], t.reps) && inThis.isNotEmpty) {
        flags.add('failedRepFloorTwiceInRow:${i.exerciseNames[id] ?? id}');
      }
    }
  }
  if (shortSleepStreak([for (final h in healthRows) h.sleepMinutes])) {
    flags.add('sleepUnder5hThreeNights');
  }

  return {
    'schema': reportSchema,
    'weekId': isoWeekId(monday),
    'period': {'from': from, 'to': to},
    'program': running
        ? {
            'name': active.program.name,
            'week': week,
            'block': active.program.blockOfWeek(week)?.id,
            'isDeload': active.program.isDeloadWeek(week),
          }
        : null,
    'adherence': {
      'plannedSessions': running ? active.program.sessions.length : null,
      'doneSessions': byDate.length,
    },
    'sessions': sessions,
    'bodyweight': {'entries': weightEntries, 'weeklyChangeKg': weeklyChange},
    'measurements': [
      for (final m in i.measurements.where((m) => inWeek(m.date)))
        {
          'date': m.date,
          'site': m.site,
          'side': m.side,
          'state': m.state,
          'cm': m.cm,
        },
    ],
    'nutrition': {
      'avgKcal': base.avgKcal?.round(),
      'avgProteinG': _round1(base.avgProteinG),
      'daysLogged': base.dietDaysLogged,
      'kcalGoal': i.kcalGoal,
      'proteinGoalG': i.proteinGoalG,
    },
    'health': {
      'avgSleepHours': _round1(
        base.avgSleepMinutes == null ? null : base.avgSleepMinutes! / 60,
      ),
      'nightsUnder5h': sleepRows.isEmpty
          ? null
          : sleepRows.where((h) => h.sleepMinutes! < 300).length,
      'avgSteps': base.avgSteps?.round(),
    },
    'flags': flags,
  };
}

String? _planNameFor(List<PlanWithItems> plans, int weekday) {
  for (final p in plans) {
    if (p.plan.weekday == weekday) return p.plan.name;
  }
  return null;
}

String reportToJson(Map<String, dynamic> r) =>
    const JsonEncoder.withIndent('  ').convert(r);

/// Valida um relatório contra `treino-report/1`. Devolve a lista de erros (vazia = válido).
List<String> validateReport(Object? raw) {
  final errors = <String>[];
  if (raw is! Map<String, dynamic>) return ['o relatório deve ser um objeto'];
  if (utf8.encode(jsonEncode(raw)).length > reportMaxBytes) {
    errors.add('passa de 256 KB');
  }
  if (raw['schema'] != reportSchema) {
    errors.add('schema deve ser "$reportSchema"');
  }
  final weekId = raw['weekId'];
  if (weekId is! String ||
      !RegExp(r'^\d{4}-W(0[1-9]|[1-4]\d|5[0-3])$').hasMatch(weekId)) {
    errors.add('weekId inválido');
  }
  final dateRe = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  bool isDate(Object? v) => v is String && dateRe.hasMatch(v);
  final period = raw['period'];
  if (period is! Map || !isDate(period['from']) || !isDate(period['to'])) {
    errors.add('period.from/to devem ser datas AAAA-MM-DD');
  } else if (weekId is String &&
      weekId != isoWeekId(DateTime.parse(period['from'] as String))) {
    errors.add('weekId não corresponde a period.from');
  }
  final program = raw['program'];
  if (program != null &&
      (program is! Map ||
          program['name'] is! String ||
          program['week'] is! int ||
          program['isDeload'] is! bool)) {
    errors.add('program inválido');
  }
  final adherence = raw['adherence'];
  if (adherence is! Map || adherence['doneSessions'] is! int) {
    errors.add('adherence.doneSessions deve ser inteiro');
  }
  final sessions = raw['sessions'];
  if (sessions is! List) {
    errors.add('sessions deve ser uma lista');
  } else {
    for (final s in sessions) {
      if (s is! Map || !isDate(s['date']) || s['exercises'] is! List) {
        errors.add('sessão inválida');
        continue;
      }
      for (final e in s['exercises'] as List) {
        if (e is! Map || e['exercise'] is! String || e['sets'] is! List) {
          errors.add('exercício inválido na sessão ${s['date']}');
          continue;
        }
        for (final set in e['sets'] as List) {
          final ok =
              set is Map &&
              set['index'] is int &&
              set['kg'] is num &&
              set['reps'] is int &&
              (set['rir'] == null ||
                  (set['rir'] is int &&
                      (set['rir'] as int) >= 0 &&
                      (set['rir'] as int) <= 4)) &&
              (set['side'] == null ||
                  const {'left', 'right', 'both'}.contains(set['side']));
          if (!ok) errors.add('série inválida em ${e['exercise']}');
        }
      }
    }
  }
  final bw = raw['bodyweight'];
  if (bw is! Map || bw['entries'] is! List) {
    errors.add('bodyweight.entries deve ser uma lista');
  }
  final ms = raw['measurements'];
  if (ms is! List) {
    errors.add('measurements deve ser uma lista');
  } else {
    for (final m in ms) {
      final ok =
          m is Map &&
          isDate(m['date']) &&
          const {'braco', 'antebraco', 'coxa'}.contains(m['site']) &&
          const {'left', 'right'}.contains(m['side']) &&
          const {'relaxed', 'contracted'}.contains(m['state']) &&
          (m['cm'] == null || m['cm'] is num);
      if (!ok) errors.add('medida inválida');
    }
  }
  for (final k in ['nutrition', 'health']) {
    if (raw[k] is! Map) errors.add('$k deve ser um objeto');
  }
  final flags = raw['flags'];
  if (flags is! List || flags.any((f) => f is! String)) {
    errors.add('flags deve ser lista de textos');
  }
  return errors;
}
