import 'package:drift/drift.dart';

import '../db/app_database.dart';

/// Um exercício dentro de um plano (vínculo + dados do exercício).
class PlanItem {
  const PlanItem(this.link, this.exercise);

  final PlanExercise link;
  final Exercise exercise;
}

/// Plano com seus exercícios, já em ordem.
class PlanWithItems {
  const PlanWithItems(this.plan, this.items);

  final Plan plan;
  final List<PlanItem> items;

  int get totalSets => items.fold(0, (sum, i) => sum + i.link.sets);
}

/// Plano do dia: o primeiro plano configurado para o dia da semana.
/// [weekday] segue [DateTime.weekday] (1 = segunda ... 7 = domingo). Null = descanso.
///
/// Planos do programa ativo têm prioridade sobre os avulsos no mesmo dia.
PlanWithItems? planForWeekday(List<PlanWithItems> plans, int weekday) {
  PlanWithItems? loose;
  for (final p in plans) {
    if (p.plan.weekday != weekday) continue;
    if (p.plan.programId != null) return p;
    loose ??= p;
  }
  return loose;
}

/// Planos do programa ativo primeiro, depois os avulsos (a ordem relativa de cada grupo
/// se mantém). Quem escolhe "o primeiro plano do dia" (como o relógio) passa a preferir o
/// do programa, e as listas mostram o programa no topo.
List<PlanWithItems> programFirst(List<PlanWithItems> plans) => [
  ...plans.where((p) => p.plan.programId != null),
  ...plans.where((p) => p.plan.programId == null),
];

class PlanRepo {
  PlanRepo(this._db);

  final AppDatabase _db;

  /// Todos os planos com exercícios, em ordem. Reemite quando qualquer tabela envolvida muda.
  Stream<List<PlanWithItems>> watchAll() {
    final q =
        _db.select(_db.plans).join([
            leftOuterJoin(
              _db.planExercises,
              _db.planExercises.planId.equalsExp(_db.plans.id),
            ),
            leftOuterJoin(
              _db.exercises,
              _db.exercises.id.equalsExp(_db.planExercises.exerciseId),
            ),
            leftOuterJoin(
              _db.programs,
              _db.programs.id.equalsExp(_db.plans.programId),
            ),
          ])
          // Planos de programas arquivados ficam guardados, mas fora da lista.
          ..where(
            _db.plans.programId.isNull() | _db.programs.status.equals('active'),
          )
          ..orderBy([
            OrderingTerm.asc(_db.plans.ordem),
            OrderingTerm.asc(_db.plans.id),
            OrderingTerm.asc(_db.planExercises.ordem),
            OrderingTerm.asc(_db.planExercises.id),
          ]);
    return q.watch().map((rows) {
      final byPlan = <int, PlanWithItems>{};
      final items = <int, List<PlanItem>>{};
      for (final row in rows) {
        final plan = row.readTable(_db.plans);
        final link = row.readTableOrNull(_db.planExercises);
        final exercise = row.readTableOrNull(_db.exercises);
        final list = items.putIfAbsent(plan.id, () => <PlanItem>[]);
        byPlan.putIfAbsent(plan.id, () => PlanWithItems(plan, list));
        if (link != null && exercise != null) {
          list.add(PlanItem(link, exercise));
        }
      }
      return byPlan.values.toList();
    });
  }

  Future<int> createPlan(String name, {int? weekday}) async {
    final c = _db.plans.ordem.max();
    final maxOrder =
        await (_db.selectOnly(
          _db.plans,
        )..addColumns([c])).map((r) => r.read(c)).getSingle() ??
        -1;
    return _db
        .into(_db.plans)
        .insert(
          PlansCompanion.insert(
            name: name.trim(),
            weekday: Value(weekday),
            ordem: maxOrder + 1,
          ),
        );
  }

  Future<void> updatePlan(int id, {String? name, Value<int?>? weekday}) {
    return (_db.update(_db.plans)..where((t) => t.id.equals(id))).write(
      PlansCompanion(
        name: name == null ? const Value.absent() : Value(name.trim()),
        weekday: weekday ?? const Value.absent(),
      ),
    );
  }

  Future<void> deletePlan(int id) =>
      (_db.delete(_db.plans)..where((t) => t.id.equals(id))).go();

  Future<void> addExercise(
    int planId,
    int exerciseId, {
    int sets = 3,
    String scheme = '3x8-12',
  }) async {
    final c = _db.planExercises.ordem.max();
    final maxOrder =
        await (_db.selectOnly(_db.planExercises)
              ..addColumns([c])
              ..where(_db.planExercises.planId.equals(planId)))
            .map((r) => r.read(c))
            .getSingle() ??
        -1;
    await _db
        .into(_db.planExercises)
        .insert(
          PlanExercisesCompanion.insert(
            planId: planId,
            exerciseId: exerciseId,
            ordem: maxOrder + 1,
            sets: sets,
            scheme: scheme,
          ),
        );
  }

  /// [restSeconds]: ausente = não mexe; `Value(null)` = volta ao padrão dos Ajustes.
  Future<void> updateItem(
    int itemId, {
    required int sets,
    required String scheme,
    Value<int?> restSeconds = const Value.absent(),
  }) {
    return (_db.update(
      _db.planExercises,
    )..where((t) => t.id.equals(itemId))).write(
      PlanExercisesCompanion(
        sets: Value(sets),
        scheme: Value(scheme.trim()),
        restSeconds: restSeconds,
      ),
    );
  }

  /// Troca o exercício de um item MANTENDO o resto (posição, séries, descanso e, nos planos
  /// de programa, a prescrição por bloco). Devolve false se o novo exercício já está no
  /// mesmo plano (ficaria duplicado) ou se o item não existe.
  Future<bool> swapExercise(int itemId, int newExerciseId) {
    return _db.transaction(() async {
      final item = await (_db.select(
        _db.planExercises,
      )..where((t) => t.id.equals(itemId))).getSingleOrNull();
      if (item == null) return false;
      final dup =
          await (_db.select(_db.planExercises)..where(
                (t) =>
                    t.planId.equals(item.planId) &
                    t.exerciseId.equals(newExerciseId) &
                    t.id.isNotValue(itemId),
              ))
              .getSingleOrNull();
      if (dup != null) return false;
      await (_db.update(_db.planExercises)..where((t) => t.id.equals(itemId)))
          .write(PlanExercisesCompanion(exerciseId: Value(newExerciseId)));
      return true;
    });
  }

  Future<void> removeItem(int itemId) =>
      (_db.delete(_db.planExercises)..where((t) => t.id.equals(itemId))).go();

  /// Grava a nova ordem dos exercícios de um plano (ids dos vínculos, na ordem desejada).
  Future<void> reorder(List<int> itemIdsInOrder) {
    return _db.transaction(() async {
      for (var i = 0; i < itemIdsInOrder.length; i++) {
        await (_db.update(_db.planExercises)
              ..where((t) => t.id.equals(itemIdsInOrder[i])))
            .write(PlanExercisesCompanion(ordem: Value(i)));
      }
    });
  }
}
