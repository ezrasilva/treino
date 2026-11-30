import 'dart:io';

import 'package:drift/drift.dart' show InsertMode;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino/core/dates.dart';
import 'package:treino/core/theme.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/data/providers.dart';
import 'package:treino/data/repo/program_repo.dart';
import 'package:treino/features/workout/ui/set_entry_dialog.dart';
import 'package:treino/features/workout/ui/workout_page.dart';
import 'package:treino/program/program.dart';

Future<void> _install(AppDatabase db, String start) async {
  final json = File('docs/programas/hipertrofia-12-semanas.json')
      .readAsStringSync();
  final program = parseProgram(json).program!;
  final ids = <String, int>{};
  for (final s in program.sessions) {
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
  ).install(program: program, json: json, startDate: start, exerciseIds: ids);
}

Future<(AppDatabase, Widget)> _page(
  WidgetTester t,
  DateTime now,
  String start,
) async {
  final db = AppDatabase(NativeDatabase.memory());
  await t.runAsync(() => _install(db, start));
  final app = ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
      clockProvider.overrideWithValue(() => now),
      todayProvider.overrideWith((ref) => Stream.value(dayKey(now))),
    ],
    child: MaterialApp(
      theme: buildTheme(Brightness.light),
      home: const WorkoutPage(),
    ),
  );
  return (db, app);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await t.pump();
  }
}

Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await t.pump(const Duration(milliseconds: 10));
}

void main() {
  test('lado sugerido: esquerdo primeiro, depois o direito', () {
    expect(nextSide(const []), 'left');
    expect(nextSide(const ['left']), 'right');
    expect(nextSide(const ['left', 'right']), 'left');
    expect(nextSide(const [null]), 'left');
  });

  testWidgets('semana 2: mostra semana, bloco e o alvo do exercício', (
    t,
  ) async {
    // Segunda 30/11/2026; início em 25/11 → semana 2 (RIR 2 no bloco 1).
    final (db, app) = await _page(t, DateTime(2026, 11, 30, 9), '2026-11-25');
    addTearDown(db.close);
    await t.pumpWidget(app);
    await _settle(t);
    expect(find.text('Semana 2 de 12 · Bloco 1'), findsOneWidget);
    expect(find.text('Readaptação e volume base'), findsOneWidget);
    expect(find.textContaining('3×8-10, RIR 2, tempo 3-1-X-0'), findsOneWidget);
    expect(
      find.text(
        'Calibração: ache a carga que deixa RIR 3 (sem meta de carga).',
      ),
      findsNothing,
    );
    await _close(t);
  });

  testWidgets('semana 1 é calibração: sem sugestão de carga', (t) async {
    final (db, app) = await _page(t, DateTime(2026, 11, 26, 9), '2026-11-25');
    addTearDown(db.close);
    await t.pumpWidget(app);
    await _settle(t);
    expect(find.text('Semana 1 de 12 · Bloco 1'), findsOneWidget);
    expect(
      find.textContaining('Calibração: ache a carga que deixa RIR 3'),
      findsWidgets,
    );
    await _close(t);
  });

  testWidgets('semana de deload avisa e reduz as séries', (t) async {
    // 22/12/2026 (terça) com início em 25/11: semana 5 (início do bloco 2)? calcula abaixo.
    // Semana 4 = 14 a 20/12; usa segunda 14/12.
    final (db, app) = await _page(t, DateTime(2026, 12, 14, 9), '2026-11-25');
    addTearDown(db.close);
    await t.pumpWidget(app);
    await _settle(t);
    expect(find.text('Semana 4 de 12 · Bloco 1'), findsOneWidget);
    expect(find.textContaining('Semana de deload'), findsOneWidget);
    expect(find.textContaining('2×8-10, RIR 4+'), findsWidgets);
    expect(find.textContaining('3×8-10'), findsNothing);
    await _close(t);
  });

  testWidgets('registrar série com RIR grava e mostra no chip', (t) async {
    final (db, app) = await _page(t, DateTime(2026, 11, 30, 9), '2026-11-25');
    addTearDown(db.close);
    await t.pumpWidget(app);
    await _settle(t);
    await t.tap(find.byIcon(Icons.add_rounded).first);
    await t.pumpAndSettle();
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), '12');
    await t.enterText(fields.at(1), '9');
    await t.enterText(fields.at(2), '2');
    await t.tap(find.text('Salvar'));
    await _settle(t);
    final log = (await t.runAsync(() => db.select(db.setLogs).get()))!.single;
    expect((log.weightKg, log.reps, log.rir, log.side), (12.0, 9, 2, null));
    expect(find.textContaining('12 kg × 9 · RIR 2'), findsOneWidget);
    await _close(t);
  });

  testWidgets('RIR fora de 0 a 4 não salva', (t) async {
    final (db, app) = await _page(t, DateTime(2026, 11, 30, 9), '2026-11-25');
    addTearDown(db.close);
    await t.pumpWidget(app);
    await _settle(t);
    await t.tap(find.byIcon(Icons.add_rounded).first);
    await t.pumpAndSettle();
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), '12');
    await t.enterText(fields.at(1), '9');
    await t.enterText(fields.at(2), '7');
    await t.tap(find.text('Salvar'));
    await t.pump();
    expect(find.text('Confira os valores digitados.'), findsOneWidget);
    expect(await t.runAsync(() => db.select(db.setLogs).get()), isEmpty);
    await _close(t);
  });

  testWidgets('semana 12: série pesada de 5 e 1RM estimado ×1,2', (t) async {
    // Semana 12 = 08 a 14/02/2027 (início em 25/11/2026). Segunda 08/02: Superior A.
    final (db, app) = await _page(t, DateTime(2027, 2, 8, 9), '2026-11-25');
    addTearDown(db.close);
    await t.pumpWidget(app);
    await _settle(t);
    expect(find.text('Semana 12 de 12 · Bloco 3'), findsOneWidget);
    expect(
      find.textContaining('série pesada: 5, RIR 1'),
      findsOneWidget,
    ); // só o supino
    await t.tap(find.byIcon(Icons.add_rounded).first);
    await t.pumpAndSettle();
    final f = find.byType(TextField);
    await t.enterText(f.at(0), '30');
    await t.enterText(f.at(1), '5');
    await t.enterText(f.at(2), '1');
    await t.tap(find.text('Salvar'));
    await _settle(t);
    expect(find.textContaining('1RM estimado: 36 kg'), findsOneWidget);
    await _close(t);
  });

  testWidgets('antes do início, a data aparece como dd/MM', (t) async {
    // Início em 30/11 (segunda); hoje é domingo 29/11: o programa ainda não começou.
    final (db, app) = await _page(t, DateTime(2026, 11, 29, 9), '2026-11-30');
    addTearDown(db.close);
    await t.pumpWidget(app);
    await _settle(t);
    expect(find.text('O programa começa em 30/11'), findsOneWidget);
    await _close(t);
  });
}
