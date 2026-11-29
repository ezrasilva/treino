import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/data/providers.dart';
import 'package:treino/features/program/controller/program_import_controller.dart';
import 'package:treino/program/exercise_match.dart';

final _json = File('docs/programas/hipertrofia-12-semanas.json')
    .readAsStringSync();

void main() {
  late AppDatabase db;
  late ProviderContainer c;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 29, 10)),
      ],
    );
    c.listen(programImportProvider, (_, _) {});
  });
  tearDown(() async {
    c.dispose();
    await db.close();
  });

  ProgramImportController ctl() => c.read(programImportProvider.notifier);
  ProgramImportState st() => c.read(programImportProvider);
  Future<int> programs() async => (await db.select(db.programs).get()).length;

  /// Resolve os pendentes criando, para cada um, um exercício na biblioteca.
  Future<void> resolveAll() async {
    for (final m in st().matches.where((m) => st().resolved(m) == null)) {
      final id = await db
          .into(db.exercises)
          .insert(ExercisesCompanion.insert(name: 'Meu ${m.programName}'));
      ctl().choose(m.programName, id);
    }
  }

  test('prévia: contagens, início padrão hoje, nada gravado', () async {
    await ctl().loadText(_json);
    expect(st().errors, isEmpty);
    expect(
      (
        st().program!.sessions.length,
        st().program!.exerciseCount,
        st().program!.weeks,
      ),
      (4, 25, 12),
    );
    expect(st().startDate, '2026-11-29');
    expect(await programs(), 0);
    expect(st().canConfirm, isFalse); // há exercícios sem correspondência
  });

  test(
    'só casa sozinho o que tem o mesmo nome; o resto espera o usuário',
    () async {
      await ctl().loadText(_json);
      final auto = st().matches
          .where((m) => m.kind != MatchKind.unresolved)
          .map((m) => m.programName);
      expect(auto, contains('Prancha')); // exercício dos planos iniciais
      expect(st().unresolvedCount, greaterThan(15));
      expect(await ctl().confirm(), isNull); // confirmar bloqueado
      expect(await programs(), 0);
    },
  );

  test('resolvidos todos: confirma, grava e lembra as escolhas', () async {
    await ctl().loadText(_json);
    await resolveAll();
    expect(st().canConfirm, isTrue);
    final id = await ctl().confirm();
    expect(id, isNotNull);
    expect((await db.select(db.programs).getSingle()).status, 'active');
    final aliases = await db.select(db.exerciseAliases).get();
    expect(aliases.length, st().chosen.length);
    expect(
      aliases.map((a) => a.alias),
      contains(normalizeName('Mesa flexora')),
    );
  });

  test('reimportar o mesmo arquivo: avisa e não duplica', () async {
    await ctl().loadText(_json);
    await resolveAll();
    await ctl().confirm();
    ctl().reset();
    await ctl().loadText(_json);
    expect(st().alreadyActive, isTrue);
    expect(st().canConfirm, isFalse);
    expect(await ctl().confirm(), isNull);
    expect(await programs(), 1);
  });

  test('arquivo alterado: escolhas lembradas, programa antigo arquivado, histórico intacto', () async {
    await ctl().loadText(_json);
    await resolveAll();
    await ctl().confirm();
    final ex = (await db.select(db.exercises).get()).first;
    await db
        .into(db.setLogs)
        .insert(
          SetLogsCompanion.insert(
            uuid: 'h1',
            date: '2026-11-26',
            exerciseId: ex.id,
            setIndex: 1,
            reps: 8,
            weightKg: 10,
          ),
        );

    final changed = jsonEncode(
      (jsonDecode(_json) as Map)..['name'] = 'Programa 2',
    );
    ctl().reset();
    await ctl().loadText(changed);
    expect(st().unresolvedCount, 0); // tudo lembrado
    expect(st().matches.any((m) => m.kind == MatchKind.remembered), isTrue);
    await ctl().confirm();
    final all = await db.select(db.programs).get();
    expect(all.map((p) => p.status).toList()..sort(), ['active', 'archived']);
    expect((await db.select(db.setLogs).get()).length, 1);
  });

  test('arquivo inválido: lista erros e não grava nada', () async {
    final bad = jsonEncode((jsonDecode(_json) as Map)..['weeks'] = 99);
    await ctl().loadText(bad);
    expect(st().hasPreview, isFalse);
    expect(st().errors, isNotEmpty);
    expect(await programs(), 0);
  });

  test('versão futura do formato é recusada com mensagem clara', () async {
    final future = jsonEncode(
      (jsonDecode(_json) as Map)..['schema'] = 'treino-program/2',
    );
    await ctl().loadText(future);
    expect(st().errors.single, contains('Versão do formato não suportada'));
    expect(await programs(), 0);
  });

  test('arquivo grande demais ou fora de UTF-8 é recusado', () async {
    await ctl().loadBytes(Uint8List(300 * 1024));
    expect(st().errors.single, contains('256 KB'));
    await ctl().loadBytes(Uint8List.fromList([0xff, 0xfe, 0xfd]));
    expect(st().errors.single, contains('UTF-8'));
  });

  test('cancelar (reset) não altera nada', () async {
    await ctl().loadText(_json);
    await resolveAll();
    ctl().reset();
    expect(st().hasPreview, isFalse);
    expect(await programs(), 0);
    expect(await db.select(db.exerciseAliases).get(), isEmpty);
  });

  test('data de início escolhida define a semana atual', () async {
    await ctl().loadText(_json);
    ctl().setStartDate('2026-11-16');
    await resolveAll();
    await ctl().confirm();
    expect((await db.select(db.programs).getSingle()).startDate, '2026-11-16');
  });
}
