import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../seed/default_plans.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Meals,
    Exercises,
    Plans,
    PlanExercises,
    SetLogs,
    WeightEntries,
    Foods,
    FavoriteMeals,
    DailyHealth,
    Programs,
    ProgramBlocks,
    ProgramPrescriptions,
    BodyMeasurements,
    ExerciseAliases,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// Sem argumento abre o banco real do aparelho; testes passam um executor em memória.
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'treino'));

  @override
  int get schemaVersion => 8;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _seedDefaultPlans();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) await _migrate1to2(m);
      // Na v1→v2, `createTable(exercises)` já cria a tabela no formato atual
      // (com as colunas da v3); por isso o passo 2→3 só vale para quem estava na v2.
      if (from == 2) await _migrate2to3(m);
      // As tabelas da dieta são novas na v4: toda versão anterior precisa delas.
      if (from < 4) await _migrate3to4(m);
      // Quem veio da v3 ou menos já recebe `foods` no formato atual (com `unit`).
      if (from == 4) await _migrate4to5(m);
      // `daily_health` é nova na v6 (nenhuma migração anterior a cria).
      if (from < 6) await _migrate5to6(m);
      // `rest_seconds` entra em quem tem `plan_exercises` de antes da v7 (idempotente).
      if (from < 7) await _migrate6to7(m);
      if (from < 8) await _migrate7to8(m);
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// v1 → v2: cria exercícios/planos, carrega os planos iniciais e troca
  /// `set_logs.exercise_name` (texto livre) por `exercise_id`.
  ///
  /// Mapeamento dos nomes em texto livre: cada nome distinto vira um exercício
  /// (por nome exato). Nomes que coincidem com os dos planos iniciais reaproveitam
  /// o mesmo exercício. Nenhuma série, refeição ou peso é descartado.
  Future<void> _migrate1to2(Migrator m) async {
    await m.createTable(exercises);
    await m.createTable(plans);
    await m.createTable(planExercises);
    await _seedDefaultPlans();
    await customStatement(
      'INSERT OR IGNORE INTO exercises (name) '
      'SELECT DISTINCT exercise_name FROM set_logs',
    );
    await m.alterTable(
      TableMigration(
        setLogs,
        newColumns: [setLogs.exerciseId, setLogs.rir, setLogs.side],
        columnTransformer: {
          setLogs.exerciseId: const CustomExpression(
            '(SELECT e.id FROM exercises e WHERE e.name = exercise_name)',
          ),
        },
      ),
    );
  }

  /// v2 → v3: colunas de origem/atribuição dos exercícios (carga do wger).
  /// Só adiciona colunas nulas; nenhum dado existente é alterado.
  Future<void> _migrate2to3(Migrator m) async {
    await m.addColumn(exercises, exercises.wgerId);
    await m.addColumn(exercises, exercises.attribution);
  }

  /// v3 → v4: tabelas da dieta (base de alimentos e favoritos). Só cria tabelas
  /// novas; nenhum dado existente é tocado.
  Future<void> _migrate3to4(Migrator m) async {
    await m.createTable(foods);
    await m.createTable(favoriteMeals);
  }

  /// v4 → v5: unidade da porção (g ou ml). Alimentos da TACO são sempre 'g';
  /// os de produtos já consultados ficam sem unidade (null) até serem reconsultados.
  Future<void> _migrate4to5(Migrator m) async {
    await m.addColumn(foods, foods.unit);
    await customStatement("UPDATE foods SET unit = 'g' WHERE source = 'taco'");
  }

  /// v5 → v6: resumo diário de saúde (Health Connect). Só cria a tabela nova.
  Future<void> _migrate5to6(Migrator m) async {
    await m.createTable(dailyHealth);
  }

  /// v6 → v7: descanso por exercício do plano (nulo = padrão dos Ajustes).
  /// Só adiciona uma coluna nula; nenhum dado existente é alterado.
  Future<void> _migrate6to7(Migrator m) async {
    await _addColumnIfMissing(
      m,
      planExercises,
      'rest_seconds',
      planExercises.restSeconds,
    );
  }

  /// v7 → v8 (fase 7): RIR e lado nas séries, programa periodizado, medidas com fita e
  /// memória de correspondência de exercícios. Só adiciona colunas nulas/com padrão e
  /// tabelas novas; nenhuma linha existente é alterada.
  Future<void> _migrate7to8(Migrator m) async {
    await _addColumnIfMissing(m, setLogs, 'rir', setLogs.rir);
    await _addColumnIfMissing(m, setLogs, 'side', setLogs.side);
    await _addColumnIfMissing(m, plans, 'program_id', plans.programId);
    await _addColumnIfMissing(m, planExercises, 'tempo', planExercises.tempo);
    await _addColumnIfMissing(
      m,
      planExercises,
      'unilateral',
      planExercises.unilateral,
    );
    await _addColumnIfMissing(
      m,
      planExercises,
      'reps_unit',
      planExercises.repsUnit,
    );
    await m.createTable(programs);
    await m.createTable(programBlocks);
    await m.createTable(programPrescriptions);
    await m.createTable(bodyMeasurements);
    await m.createTable(exerciseAliases);
  }

  /// Evita falhar quando a tabela já nasceu no formato atual numa migração anterior.
  Future<void> _addColumnIfMissing(
    Migrator m,
    TableInfo<Table, dynamic> table,
    String column,
    GeneratedColumn col,
  ) async {
    final info = await customSelect(
      'PRAGMA table_info(${table.actualTableName})',
    ).get();
    if (info.any((r) => r.read<String>('name') == column)) return;
    await m.addColumn(table, col);
  }

  Future<void> _seedDefaultPlans() async {
    var planOrder = 0;
    for (final plan in defaultPlans) {
      final planId = await into(plans).insert(
        PlansCompanion.insert(
          name: plan.name,
          weekday: Value(plan.weekday),
          ordem: planOrder++,
        ),
      );
      var itemOrder = 0;
      for (final item in plan.items) {
        await into(exercises).insert(
          ExercisesCompanion.insert(name: item.name),
          mode: InsertMode.insertOrIgnore,
        );
        final exerciseId = await (select(
          exercises,
        )..where((e) => e.name.equals(item.name))).map((e) => e.id).getSingle();
        await into(planExercises).insert(
          PlanExercisesCompanion.insert(
            planId: planId,
            exerciseId: exerciseId,
            ordem: itemOrder++,
            sets: item.sets,
            scheme: item.scheme,
          ),
        );
      }
    }
  }
}
