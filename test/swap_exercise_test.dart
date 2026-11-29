import 'dart:io';

import 'package:drift/drift.dart' show InsertMode;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treino/core/theme.dart';
import 'package:treino/features/settings/controller/theme_controller.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/data/providers.dart';
import 'package:treino/data/repo/exercise_repo.dart';
import 'package:treino/data/repo/plan_repo.dart';
import 'package:treino/data/repo/program_repo.dart';
import 'package:treino/features/plans/ui/plan_edit_page.dart';
import 'package:treino/program/program.dart';

Future<void> _install(AppDatabase db) async {
  final json = File('docs/programas/hipertrofia-12-semanas.json')
      .readAsStringSync();
  final p = parseProgram(json).program!;
  final ids = <String, int>{};
  for (final s in p.sessions) {
    for (final e in s.exercises) {
      await db
          .into(db.exercises)
          .insert(
            ExercisesCompanion.insert(name: e.exercise),
            mode: InsertMode.insertOrIgnore,
          );
      ids[e.exercise] = await (db.select(
        db.exercises,
      )..where((x) => x.name.equals(e.exercise))).map((x) => x.id).getSingle();
    }
  }
  await ProgramRepo(
    db,
    DateTime.now,
  ).install(program: p, json: json, startDate: '2026-11-30', exerciseIds: ids);
}

void main() {
  late AppDatabase db;
  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = AppDatabase(NativeDatabase.memory());
    await _install(db);
  });
  tearDown(() => db.close());

  Future<PlanWithItems> superiorA() async =>
      (await PlanRepo(db).watchAll().first).firstWhere(
        (p) => p.plan.programId != null && p.plan.name == 'Superior A',
      );

  test(
    'trocar mantém posição, séries, descanso e a prescrição por bloco',
    () async {
      final before = await superiorA();
      final item = before.items[3]; // Elevação lateral
      final novo = await ExerciseRepo(db).add('Elevação lateral na polia');
      expect(await PlanRepo(db).swapExercise(item.link.id, novo), isTrue);

      final after = await superiorA();
      final swapped = after.items[3];
      expect(swapped.link.id, item.link.id);
      expect(swapped.exercise.name, 'Elevação lateral na polia');
      expect(
        (
          swapped.link.ordem,
          swapped.link.sets,
          swapped.link.restSeconds,
          swapped.link.tempo,
        ),
        (
          item.link.ordem,
          item.link.sets,
          item.link.restSeconds,
          item.link.tempo,
        ),
      );
      expect(
        after.items.map((i) => i.link.id),
        before.items.map((i) => i.link.id),
      );

      // As 3 prescrições (uma por bloco) continuam ligadas ao item.
      final presc = await (db.select(
        db.programPrescriptions,
      )..where((p) => p.planExerciseId.equals(item.link.id))).get();
      expect(presc.length, 3);

      // E o alvo da semana continua alinhado com o exercício do programa.
      final active = (await ProgramRepo(db, DateTime.now).active())!;
      final plans = await PlanRepo(db).watchAll().first;
      final t = weekTargetsByItem(
        active,
        plans,
        DateTime(2026, 12, 2),
      )[item.link.id]!;
      expect(
        t.exercise.exercise,
        'Elevação lateral com halteres',
      ); // nome do arquivo
      expect(t.target.week, 1);
    },
  );

  test('não troca por um exercício que já está no plano', () async {
    final a = await superiorA();
    expect(
      await PlanRepo(db)
          .swapExercise(a.items[0].link.id, a.items[1].exercise.id),
      isFalse,
    );
    expect((await superiorA()).items[0].exercise.id, a.items[0].exercise.id);
  });

  test('item inexistente devolve false', () async {
    expect(await PlanRepo(db).swapExercise(999999, 1), isFalse);
  });

  test(
    'exercício do programa ativo não pode ser apagado; o de fora pode',
    () async {
      final repo = ExerciseRepo(db);
      final inProgram = (await superiorA()).items[0].exercise.id;
      expect(await repo.usedInActiveProgram(inProgram), isTrue);
      expect(await repo.delete(inProgram), isFalse);
      expect((await superiorA()).items.length, 6); // nada saiu do plano

      final solto = await repo.add('Exercício solto');
      expect(await repo.usedInActiveProgram(solto), isFalse);
      expect(await repo.delete(solto), isTrue);
    },
  );

  test(
    'depois de trocar, o exercício antigo deixa de travar a exclusão',
    () async {
      final repo = ExerciseRepo(db);
      final a = await superiorA();
      final velho = a.items[3].exercise.id;
      final novo = await repo.add('Outro');
      await PlanRepo(db).swapExercise(a.items[3].link.id, novo);
      expect(await repo.usedInActiveProgram(velho), isFalse);
      expect(await repo.usedInActiveProgram(novo), isTrue);
    },
  );

  testWidgets('plano de programa: estrutura travada, troca liberada', (
    t,
  ) async {
    final plan = (await t.runAsync(superiorA))!;
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          home: PlanEditPage(planId: plan.plan.id),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump();
    }
    expect(find.byTooltip('Trocar exercício'), findsNWidgets(6));
    expect(find.byTooltip('Remover do plano'), findsNothing);
    expect(find.byTooltip('Apagar plano'), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.textContaining('Este plano vem do programa'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await t.pump(const Duration(milliseconds: 10));
  });

  testWidgets('plano avulso continua com remover, apagar e adicionar', (
    t,
  ) async {
    final loose = (await t.runAsync(() => PlanRepo(db).watchAll().first))!
        .firstWhere((p) => p.plan.programId == null);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          home: PlanEditPage(planId: loose.plan.id),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump();
    }
    expect(find.byTooltip('Remover do plano'), findsWidgets);
    expect(find.byTooltip('Apagar plano'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await t.pump(const Duration(milliseconds: 10));
  });
}
