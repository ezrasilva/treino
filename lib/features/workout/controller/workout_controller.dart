import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/dates.dart';
import '../../../data/db/app_database.dart';
import '../../../data/providers.dart';
import '../../../data/repo/plan_repo.dart';

/// Séries do dia atual; troca de fluxo sozinha na virada do dia.
final setsTodayProvider = StreamProvider<List<SetLog>>((ref) async* {
  final day = await ref.watch(todayProvider.future);
  yield* ref.watch(setLogRepoProvider).watchByDate(day);
});

/// Todos os planos (com exercícios), em ordem.
final plansProvider = StreamProvider<List<PlanWithItems>>(
  (ref) => ref.watch(planRepoProvider).watchAll(),
);

/// Plano do dia (null = descanso ou nenhum plano nesse dia da semana).
final todayPlanProvider = Provider<PlanWithItems?>((ref) {
  final day = ref.watch(todayProvider).value;
  final plans = ref.watch(plansProvider).value;
  if (day == null || plans == null) return null;
  return planForWeekday(plans, DateTime.parse(day).weekday);
});

/// Plano escolhido manualmente na tela Treino (null = seguir o do dia).
class SelectedPlanId extends Notifier<int?> {
  @override
  int? build() => null;

  void select(int id) => state = id;
}

final selectedPlanIdProvider = NotifierProvider<SelectedPlanId, int?>(
  SelectedPlanId.new,
);

/// Plano exibido na tela Treino: o escolhido, senão o do dia, senão o primeiro.
/// Null se não houver nenhum plano.
final activePlanProvider = Provider<PlanWithItems?>((ref) {
  final plans = ref.watch(plansProvider).value ?? const <PlanWithItems>[];
  if (plans.isEmpty) return null;
  final id = ref.watch(selectedPlanIdProvider);
  if (id != null) {
    for (final p in plans) {
      if (p.plan.id == id) return p;
    }
  }
  return ref.watch(todayPlanProvider) ?? plans.first;
});

/// Última série registrada de cada exercício (reativa), para mostrar "última carga".
final lastSetProvider = StreamProvider.family<SetLog?, int>(
  (ref, exerciseId) => ref.watch(setLogRepoProvider).watchLastFor(exerciseId),
);

class WorkoutActions {
  WorkoutActions(this._ref);

  final Ref _ref;

  /// Última série do exercício, para sugerir carga e repetições.
  Future<SetLog?> lastFor(int exerciseId) =>
      _ref.read(setLogRepoProvider).lastFor(exerciseId);

  Future<void> addSet({
    required int exerciseId,
    required int reps,
    required double weightKg,
    int? rir,
    String? side,
  }) async {
    final day = dayKey(_ref.read(clockProvider)());
    await _ref
        .read(setLogRepoProvider)
        .add(
          date: day,
          exerciseId: exerciseId,
          reps: reps,
          weightKg: weightKg,
          rir: rir,
          side: side,
        );
  }

  Future<void> deleteSet(int id) => _ref.read(setLogRepoProvider).delete(id);
}

final workoutActionsProvider = Provider<WorkoutActions>(WorkoutActions.new);
