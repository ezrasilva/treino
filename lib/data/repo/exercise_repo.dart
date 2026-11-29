import 'package:drift/drift.dart';

import '../db/app_database.dart';

class ExerciseRepo {
  ExerciseRepo(this._db);

  final AppDatabase _db;

  Stream<List<Exercise>> watchAll() {
    final q = _db.select(_db.exercises)
      ..orderBy([(t) => OrderingTerm.asc(t.name.lower())]);
    return q.watch();
  }

  /// Cria um exercício e devolve o id. Se já existir um com o mesmo nome
  /// (sem diferenciar maiúsculas), devolve o id do existente.
  Future<int> add(String name, {String? muscleGroup, String? equipment}) async {
    final clean = name.trim();
    final existing =
        await (_db.select(_db.exercises)
              ..where((t) => t.name.lower().equals(clean.toLowerCase())))
            .getSingleOrNull();
    if (existing != null) return existing.id;
    return _db
        .into(_db.exercises)
        .insert(
          ExercisesCompanion.insert(
            name: clean,
            muscleGroup: Value(_blankToNull(muscleGroup)),
            equipment: Value(_blankToNull(equipment)),
          ),
        );
  }

  Future<void> update(
    int id, {
    required String name,
    String? muscleGroup,
    String? equipment,
  }) {
    return (_db.update(_db.exercises)..where((t) => t.id.equals(id))).write(
      ExercisesCompanion(
        name: Value(name.trim()),
        muscleGroup: Value(_blankToNull(muscleGroup)),
        equipment: Value(_blankToNull(equipment)),
      ),
    );
  }

  /// Quantas séries já foram registradas com o exercício.
  Future<int> logCount(int id) async {
    final c = _db.setLogs.id.count();
    final q = _db.selectOnly(_db.setLogs)
      ..addColumns([c])
      ..where(_db.setLogs.exerciseId.equals(id));
    return q.map((r) => r.read(c) ?? 0).getSingle();
  }

  /// O exercício está em um plano de programa ARQUIVADO ou ATIVO? Só o ativo trava a
  /// remoção: apagá-lo tiraria o item do plano e desalinharia os alvos da semana.
  Future<bool> usedInActiveProgram(int id) async {
    final q =
        _db.select(_db.planExercises).join([
          innerJoin(
            _db.plans,
            _db.plans.id.equalsExp(_db.planExercises.planId),
          ),
          innerJoin(
            _db.programs,
            _db.programs.id.equalsExp(_db.plans.programId),
          ),
        ])..where(
          _db.planExercises.exerciseId.equals(id) &
              _db.programs.status.equals('active'),
        );
    return (await q.get()).isNotEmpty;
  }

  /// Remove o exercício (e o tira dos planos). Recusa se houver séries registradas,
  /// para não apagar histórico: devolve false nesse caso.
  Future<bool> delete(int id) {
    return _db.transaction(() async {
      if (await logCount(id) > 0) return false;
      if (await usedInActiveProgram(id)) return false;
      await (_db.delete(
        _db.planExercises,
      )..where((t) => t.exerciseId.equals(id))).go();
      await (_db.delete(_db.exercises)..where((t) => t.id.equals(id))).go();
      return true;
    });
  }

  static String? _blankToNull(String? s) {
    final t = s?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }
}
