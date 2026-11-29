import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show InsertMode;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/data/repo/plan_repo.dart';
import 'package:treino/data/repo/program_repo.dart';
import 'package:treino/data/repo/set_log_repo.dart';
import 'package:treino/data/sync/wear_events.dart';
import 'package:treino/data/sync/wear_sync.dart';
import 'package:treino/program/program.dart';

import 'wear_sync_test.dart' show FakeBridge;

String _ev(
  String uuid,
  int exerciseId, {
  Object? rir = _absent,
  Object? side = _absent,
}) => jsonEncode({
  'type': 'SetLogged',
  'uuid': uuid,
  'date': '2026-11-30',
  'exerciseId': exerciseId,
  'setIndex': 1,
  'reps': 8,
  'weightKg': 40.0,
  'loggedAt': 1700000000000,
  if (rir != _absent) 'rir': rir,
  if (side != _absent) 'side': side,
});

const _absent = Object();

void main() {
  late AppDatabase db;
  late FakeBridge bridge;
  late WearSync sync;
  late int exId;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    bridge = FakeBridge();
    sync = WearSync(
      db,
      SetLogRepo(db),
      PlanRepo(db),
      bridge,
      programs: ProgramRepo(db, DateTime.now),
    );
    exId = (await db.select(db.exercises).get()).first.id;
  });
  tearDown(() => db.close());

  group('evento SetLogged com rir e side opcionais', () {
    test('evento antigo (sem rir/side) continua válido', () {
      final e = WatchSetLogged.fromJson(_ev('a', 1));
      expect((e.rir, e.side), (null, null));
      expect(jsonDecode(e.toJson()), isNot(contains('rir')));
    });

    test(
      'com rir e lado: grava no banco e mantém a deduplicação por uuid',
      () async {
        bridge.inbox = [_ev('a', exId, rir: 2, side: 'left')];
        await sync.importInbox();
        bridge.inbox = [_ev('a', exId, rir: 2, side: 'left')];
        final r = await sync.importInbox();
        expect((r.imported, r.duplicates), (0, 1));
        final l = (await db.select(db.setLogs).get()).single;
        expect((l.rir, l.side, l.source), (2, 'left', 'watch'));
      },
    );

    test('sem rir/side grava nulos (relógio antigo)', () async {
      bridge.inbox = [_ev('b', exId)];
      await sync.importInbox();
      final l = (await db.select(db.setLogs).get()).single;
      expect((l.rir, l.side), (null, null));
    });

    test('rir fora de 0 a 4 ou lado inválido: evento rejeitado', () async {
      for (final bad in [
        _ev('c', exId, rir: 5),
        _ev('d', exId, rir: -1),
        _ev('e', exId, rir: '2'),
        _ev('f', exId, side: 'meio'),
      ]) {
        expect(() => WatchSetLogged.fromJson(bad), throwsFormatException);
      }
      bridge.inbox = [_ev('c', exId, rir: 9)];
      final r = await sync.importInbox();
      expect((r.imported, r.rejected), (0, 1));
      expect(await db.select(db.setLogs).get(), isEmpty);
    });
  });

  group('plano para o relógio com o alvo da semana', () {
    Future<void> install(String start) async {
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
          ids[e.exercise] =
              await (db.select(db.exercises)
                    ..where((x) => x.name.equals(e.exercise)))
                  .map((x) => x.id)
                  .getSingle();
        }
      }
      await ProgramRepo(
        db,
        DateTime.now,
      ).install(program: p, json: json, startDate: start, exerciseIds: ids);
    }

    Map<String, dynamic> exercise(Map<String, dynamic> json, String name) {
      for (final p in (json['plans'] as List).cast<Map<String, dynamic>>()) {
        for (final e in (p['exercises'] as List).cast<Map<String, dynamic>>()) {
          if (e['name'] == name && p['name'] == 'Superior A') return e;
        }
      }
      throw StateError(name);
    }

    test('semana normal: faixa e RIR; unilateral marcado', () async {
      await install('2026-11-25');
      await sync.pushPlans(now: DateTime(2026, 11, 30, 9)); // semana 2
      final json = jsonDecode(bridge.pushedPlans.last) as Map<String, dynamic>;
      final supino = exercise(json, 'Supino reto com halteres');
      expect(
        (supino['sets'], supino['targetReps'], supino['targetRir']),
        (3, '8-10', '2'),
      );
      final bulgaro = (json['plans'] as List)
          .expand((p) => (p['exercises'] as List).cast<Map<String, dynamic>>())
          .firstWhere(
            (e) => (e['name'] as String).startsWith('Agachamento búlgaro'),
          );
      expect(bulgaro['unilateral'], true);
      expect(supino.containsKey('unilateral'), isFalse);
    });

    test('semana de deload: menos séries e RIR 4+', () async {
      await install('2026-11-25');
      await sync.pushPlans(now: DateTime(2026, 12, 14, 9)); // semana 4
      final json = jsonDecode(bridge.pushedPlans.last) as Map<String, dynamic>;
      final supino = exercise(json, 'Supino reto com halteres');
      expect((supino['sets'], supino['targetRir']), (2, '4+'));
    });

    test(
      'sem programa: o plano segue como antes (sem campos de alvo)',
      () async {
        await sync.pushPlans(now: DateTime(2026, 11, 30));
        final json =
            jsonDecode(bridge.pushedPlans.last) as Map<String, dynamic>;
        for (final p in (json['plans'] as List).cast<Map<String, dynamic>>()) {
          for (final e
              in (p['exercises'] as List).cast<Map<String, dynamic>>()) {
            expect(e.containsKey('targetReps'), isFalse);
            expect(e['sets'], 3);
          }
        }
      },
    );

    test('com programa ativo, o plano do programa vem antes do avulso no mesmo dia', () async {
      await install('2026-11-25');
      await sync.pushPlans(now: DateTime(2026, 11, 30, 9));
      final json = jsonDecode(bridge.pushedPlans.last) as Map<String, dynamic>;
      final plans = (json['plans'] as List).cast<Map<String, dynamic>>();
      // O relógio usa o PRIMEIRO plano do dia: para a segunda (1) tem que ser o do programa.
      final firstMonday = plans.firstWhere((p) => p['weekday'] == 1);
      final exs = (firstMonday['exercises'] as List)
          .cast<Map<String, dynamic>>();
      expect(exs.length, 6); // Superior A do programa (o avulso inicial tem 5)
      expect(exs.first['targetReps'], isNotNull);
      // Os avulsos continuam na lista, depois.
      expect(plans.length, 8);
    });
  });
}
