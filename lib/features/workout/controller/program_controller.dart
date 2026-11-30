import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/dates.dart';
import '../../../data/providers.dart';
import '../../../data/repo/plan_repo.dart';
import '../../../data/repo/program_repo.dart';
import '../../../program/program.dart';
import '../../../program/program_plan.dart';
import '../../../program/progression.dart';
import 'workout_controller.dart';

/// Programa ativo (nulo = o usuário treina só com planos avulsos).
final activeProgramProvider = StreamProvider<ActiveProgram?>(
  (ref) => ref.watch(programRepoProvider).watchActive(),
);

/// Onde o usuário está no programa hoje. A semana sai sempre da data de início.
class ProgramView {
  const ProgramView(this.active, this.week);
  final ActiveProgram active;

  /// 1 a `weeks` durante o programa; menor que 1 antes de começar; maior que `weeks` depois.
  final int week;

  Program get program => active.program;
  bool get started => week >= 1;
  bool get finished => week > program.weeks;
  bool get running => started && !finished;
  ProgramBlock? get block => running ? program.blockOfWeek(week) : null;

  /// "Semana 3 · Bloco 1" (ou o aviso de antes/depois).
  String get label {
    if (!started) {
      return 'O programa começa em ${shortDate(active.row.startDate)}';
    }
    if (finished) return 'Programa concluído (${program.weeks} semanas)';
    return 'Semana $week de ${program.weeks} · Bloco ${block!.id}';
  }
}

final programViewProvider = Provider<ProgramView?>((ref) {
  final a = ref.watch(activeProgramProvider).value;
  final day = ref.watch(todayProvider).value;
  if (a == null || day == null) return null;
  return ProgramView(a, programWeek(a.row.startDate, DateTime.parse(day)));
});

/// O exercício do programa e o alvo dele na semana atual.
class ExerciseProgram {
  const ExerciseProgram(this.exercise, this.target, {this.oneRmFactor});
  final ProgramExercise exercise;
  final WeekTarget? target;

  /// Fator da estimativa de 1RM (só na reavaliação).
  final double? oneRmFactor;

  /// 1RM estimado (carga × fator) a partir das séries pesadas do dia: a de maior carga
  /// com as repetições da série pesada. É uma estimativa; nulo se não houve a série.
  double? estimatedOneRm(Iterable<({double kg, int reps})> today) {
    final top = target?.topSet;
    final f = oneRmFactor;
    if (top == null || f == null) return null;
    final ok = today.where((s) => s.reps >= top.reps).map((s) => s.kg);
    if (ok.isEmpty) return null;
    return ok.reduce((a, b) => a > b ? a : b) * f;
  }
}

/// Liga um item do plano ao exercício do programa: o plano é a N-ésima sessão do
/// programa (planos em ordem) e o item o M-ésimo exercício dela (itens em ordem).
ExerciseProgram? exerciseProgramFor(
  ProgramView? view,
  List<PlanWithItems> plans,
  PlanWithItems plan,
  int itemIndex,
) {
  if (view == null || plan.plan.programId != view.active.row.id) return null;
  final sessions = plans
      .where((p) => p.plan.programId == view.active.row.id)
      .toList();
  final si = sessions.indexWhere((p) => p.plan.id == plan.plan.id);
  if (si < 0 || si >= view.program.sessions.length) return null;
  final exs = view.program.sessions[si].exercises;
  if (itemIndex >= exs.length) return null;
  final ex = exs[itemIndex];
  return ExerciseProgram(
    ex,
    view.running ? targetFor(view.program, ex, view.week) : null,
    oneRmFactor: view.program.reassessment?.estimated1RMFactor,
  );
}

/// Sessões anteriores de um exercício (da mais recente para a mais antiga), para a dupla
/// progressão. Só olha dias antes de hoje.
final previousSessionsProvider = FutureProvider.autoDispose
    .family<List<List<SetResult>>, int>((ref, exerciseId) async {
      final day = dayKey(ref.read(clockProvider)());
      final sessions = await ref
          .read(setLogRepoProvider)
          .sessionsBefore(exerciseId, day, limit: 2);
      return [
        for (final s in sessions)
          [for (final l in s) SetResult(l.weightKg, l.reps, rir: l.rir)],
      ];
    });

/// Sugestão de carga para o alvo da semana, a partir da última sessão. Nulo quando não
/// se aplica (calibração não sugere carga; sem alvo).
String? loadHint(ExerciseProgram p, List<List<SetResult>> previous) {
  final t = p.target;
  if (t == null) return null;
  final last = previous.isEmpty ? null : previous.first;
  switch (t.kind) {
    case WeekKind.calibration:
      return 'Calibração: ache a carga que deixa RIR 3 (sem meta de carga).';
    case WeekKind.deload:
    case WeekKind.reassessment:
      if (last == null || last.isEmpty) return null;
      final top = last.map((s) => s.kg).reduce((a, b) => a > b ? a : b);
      return 'Deload: cerca de ${_kg(deloadKg(top, t.loadFactor))} kg '
          '(última ${_kg(top)} kg × ${t.loadFactor.toString().replaceAll('.', ',')}).';
    case WeekKind.normal:
      final rir = RirTarget.tryParse(t.rirText);
      if (rir == null) return null;
      final advice = suggestLoad(
        last: last ?? const [],
        reps: t.reps,
        rir: rir,
        plannedSets: t.sets,
      );
      final kg = advice.fromKg == null
          ? ''
          : ' (última: ${_kg(advice.fromKg!)} kg)';
      return '${advice.message}$kg';
  }
}

String _kg(double v) => v == v.roundToDouble()
    ? v.toStringAsFixed(0)
    : v.toStringAsFixed(1).replaceAll('.', ',');

/// Avisos de deload antecipado detectáveis pelo app (dor articular é o usuário quem informa).
final earlyDeloadWarningsProvider = FutureProvider.autoDispose<List<String>>((
  ref,
) async {
  final view = ref.watch(programViewProvider);
  final plans = ref.watch(plansProvider).value;
  if (view == null || !view.running || plans == null) return const [];
  final day = dayKey(ref.read(clockProvider)());
  final warnings = <String>[];

  for (final plan in plans.where(
    (p) => p.plan.programId == view.active.row.id,
  )) {
    for (var i = 0; i < plan.items.length; i++) {
      final ep = exerciseProgramFor(view, plans, plan, i);
      final t = ep?.target;
      if (t == null ||
          t.kind == WeekKind.deload ||
          t.kind == WeekKind.calibration) {
        continue;
      }
      final sessions = await ref
          .read(setLogRepoProvider)
          .sessionsBefore(plan.items[i].exercise.id, day, limit: 2);
      final asc = [
        for (final s in sessions.reversed)
          [for (final l in s) SetResult(l.weightKg, l.reps, rir: l.rir)],
      ];
      if (failedFloorTwice(asc, t.reps)) {
        warnings.add(
          'Piso de repetições (${t.reps.min}) não atingido em 2 sessões seguidas: '
          '${plan.items[i].exercise.name}.',
        );
      }
    }
  }

  final today = DateTime.parse(day);
  final from = dayKey(today.subtract(const Duration(days: 6)));
  final db = ref.read(databaseProvider);
  final rows = await (db.select(
    db.dailyHealth,
  )..where((t) => t.date.isBetweenValues(from, day))).get();
  final byDay = {for (final r in rows) r.date: r.sleepMinutes};
  final minutes = [
    for (var d = 6; d >= 0; d--)
      byDay[dayKey(today.subtract(Duration(days: d)))],
  ];
  if (shortSleepStreak(minutes)) {
    warnings.add('Sono abaixo de 5 h por 3 noites seguidas.');
  }
  return warnings;
});
