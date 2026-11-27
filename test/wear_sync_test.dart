import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/data/repo/plan_repo.dart';
import 'package:treino/data/repo/set_log_repo.dart';
import 'package:treino/data/sync/wear_bridge.dart';
import 'package:treino/data/sync/wear_events.dart';
import 'package:drift/drift.dart' show Value;
import 'package:treino/data/sync/wear_sync.dart';
import 'package:treino/features/settings/controller/rest_controller.dart';

class FakeBridge implements WearBridge {
  List<String> inbox = [];
  final acked = <String>[];
  final pushedPlans = <String>[];
  void Function()? changed;

  @override
  Future<List<String>> pullInbox() async => List.of(inbox);

  @override
  Future<void> ackImported(List<String> uuids) async {
    acked.addAll(uuids);
    inbox.removeWhere((j) {
      try {
        return uuids.contains((jsonDecode(j) as Map)['uuid']);
      } catch (_) {
        return false;
      }
    });
  }

  @override
  Future<void> pushPlans(String json) async => pushedPlans.add(json);

  @override
  void listenInboxChanged(void Function() onChanged) => changed = onChanged;
}

String _event({
  String uuid = 'u-1',
  String date = '2026-11-26',
  int exerciseId = 1,
  int setIndex = 1,
  Object reps = 10,
  Object weightKg = 62.5,
  int loggedAt = 1700000000000,
  String type = 'SetLogged',
}) => jsonEncode({
  'type': type,
  'uuid': uuid,
  'date': date,
  'exerciseId': exerciseId,
  'setIndex': setIndex,
  'reps': reps,
  'weightKg': weightKg,
  'loggedAt': loggedAt,
});

void main() {
  late AppDatabase db;
  late FakeBridge bridge;
  late WearSync sync;
  late SetLogRepo sets;
  late int exId;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    bridge = FakeBridge();
    sets = SetLogRepo(db);
    sync = WearSync(db, sets, PlanRepo(db), bridge);
    // Os planos iniciais já criam exercícios; pega um id real.
    exId = (await db.select(db.exercises).get()).first.id;
  });
  tearDown(() => db.close());

  Future<List<SetLog>> logs() => db.select(db.setLogs).get();

  group('importação das séries do relógio', () {
    test(
      'grava a série com origem "watch", mesmo uuid, e confirma ao relógio',
      () async {
        bridge.inbox = [
          _event(
            uuid: 'a',
            exerciseId: exId,
            setIndex: 2,
            reps: 8,
            weightKg: 62.5,
          ),
        ];
        final r = await sync.importInbox();
        expect((r.imported, r.duplicates, r.rejected, r.waiting), (1, 0, 0, 0));
        final l = (await logs()).single;
        expect(
          (
            l.uuid,
            l.source,
            l.exerciseId,
            l.setIndex,
            l.reps,
            l.weightKg,
            l.date,
          ),
          ('a', 'watch', exId, 2, 8, 62.5, '2026-11-26'),
        );
        expect(bridge.acked, ['a']);
      },
    );

    test(
      'REENVIO do mesmo evento não duplica (critério de aceite da fase)',
      () async {
        final e = _event(uuid: 'a', exerciseId: exId);
        bridge.inbox = [e];
        await sync.importInbox();
        bridge.inbox = [e]; // o relógio reenviou (ack perdido)
        final r = await sync.importInbox();
        expect((r.imported, r.duplicates), (0, 1));
        expect((await logs()).length, 1);
        expect(bridge.acked, [
          'a',
          'a',
        ]); // reconfirma, para o relógio parar de reenviar
      },
    );

    test('o mesmo evento duas vezes no mesmo lote vira uma série só', () async {
      final e = _event(uuid: 'a', exerciseId: exId);
      bridge.inbox = [e, e, e];
      final r = await sync.importInbox();
      expect((r.imported, r.duplicates), (1, 2));
      expect((await logs()).length, 1);
    });

    test('3 séries registradas offline chegam juntas e sem duplicar', () async {
      bridge.inbox = [
        _event(uuid: 's1', exerciseId: exId, setIndex: 1, loggedAt: 1000),
        _event(uuid: 's2', exerciseId: exId, setIndex: 2, loggedAt: 2000),
        _event(uuid: 's3', exerciseId: exId, setIndex: 3, loggedAt: 3000),
      ];
      final r = await sync.importInbox();
      expect(r.imported, 3);
      bridge.inbox = [_event(uuid: 's2', exerciseId: exId, setIndex: 2)];
      await sync.importInbox();
      expect((await logs()).map((l) => l.uuid).toList()..sort(), [
        's1',
        's2',
        's3',
      ]);
    });

    test(
      'evento malformado é descartado e não trava os bons do mesmo lote',
      () async {
        bridge.inbox = [
          'isso não é json',
          _event(uuid: 'ok', exerciseId: exId),
        ];
        final r = await sync.importInbox();
        expect((r.imported, r.rejected), (1, 1));
        expect((await logs()).single.uuid, 'ok');
      },
    );

    test(
      'valores absurdos ou tipo errado são rejeitados, mas o uuid é confirmado',
      () async {
        bridge.inbox = [
          _event(uuid: 'r0', exerciseId: exId, reps: 0),
          _event(uuid: 'w1', exerciseId: exId, weightKg: -5),
          _event(uuid: 'w2', exerciseId: exId, weightKg: 99999),
          _event(uuid: 'd1', exerciseId: exId, date: '26/11/2026'),
          _event(uuid: 't1', exerciseId: exId, type: 'Outro'),
          _event(uuid: 'x', exerciseId: exId, reps: 'dez'),
        ];
        final r = await sync.importInbox();
        expect((r.imported, r.rejected), (0, 6));
        expect(await logs(), isEmpty);
        expect(bridge.acked.toSet(), {'r0', 'w1', 'w2', 'd1', 't1', 'x'});
      },
    );

    test(
      'exercício que não existe: espera na caixa e NÃO confirma ao relógio',
      () async {
        bridge.inbox = [_event(uuid: 'a', exerciseId: 999999)];
        final r = await sync.importInbox();
        expect((r.imported, r.waiting), (0, 1));
        expect(bridge.acked, isEmpty);
        expect(bridge.inbox.length, 1); // continua lá
        expect(await logs(), isEmpty);
      },
    );

    test(
      'quando o exercício passa a existir, a série espera é importada',
      () async {
        final id = await db
            .into(db.exercises)
            .insert(ExercisesCompanion.insert(name: 'Novo exercício'));
        bridge.inbox = [_event(uuid: 'a', exerciseId: id + 1)];
        expect((await sync.importInbox()).waiting, 1);
        final created = await db
            .into(db.exercises)
            .insert(ExercisesCompanion.insert(name: 'Outro'));
        expect(created, id + 1);
        expect((await sync.importInbox()).imported, 1);
      },
    );

    test('não mexe nas séries registradas no próprio celular', () async {
      await sets.add(
        date: '2026-11-26',
        exerciseId: exId,
        reps: 10,
        weightKg: 60,
      );
      bridge.inbox = [_event(uuid: 'w', exerciseId: exId, setIndex: 2)];
      await sync.importInbox();
      final l = await logs();
      expect(l.length, 2);
      expect(l.map((e) => e.source).toSet(), {'phone', 'watch'});
    });

    test('caixa vazia não faz nada', () async {
      final r = await sync.importInbox();
      expect((r.imported, r.duplicates, r.rejected, r.waiting), (0, 0, 0, 0));
      expect(bridge.acked, isEmpty);
    });
  });

  group('contrato do evento', () {
    test('ida e volta preserva tudo, inclusive carga decimal', () {
      final e = WatchSetLogged.fromJson(_event(uuid: 'a', weightKg: 34.5));
      final back = WatchSetLogged.fromJson(e.toJson());
      expect(
        (back.uuid, back.weightKg, back.reps, back.loggedAt),
        ('a', 34.5, 10, 1700000000000),
      );
    });

    test(
      'tem exatamente os campos do SPEC (os mesmos do Kotlin do relógio)',
      () {
        final keys = (jsonDecode(
          WatchSetLogged.fromJson(_event()).toJson(),
        ) as Map).keys.toSet();
        expect(keys, {
          'type',
          'uuid',
          'date',
          'exerciseId',
          'setIndex',
          'reps',
          'weightKg',
          'loggedAt',
        });
      },
    );

    test('carga inteira no JSON (60 em vez de 60.0) é aceita', () {
      expect(WatchSetLogged.fromJson(_event(weightKg: 60)).weightKg, 60.0);
    });
  });

  group('plano para o relógio', () {
    test('leva todos os planos com os ids reais dos exercícios', () async {
      await sync.pushPlans(now: DateTime.utc(2026, 11, 26));
      final json =
          jsonDecode(bridge.pushedPlans.single) as Map<String, dynamic>;
      expect((json['type'], json['version']), ('Plans', 1));
      final plans = (json['plans'] as List).cast<Map<String, dynamic>>();
      expect(plans.map((p) => p['name']), [
        'Superior A',
        'Inferior A',
        'Superior B',
        'Inferior B',
      ]);
      expect(plans.map((p) => p['weekday']), [1, 2, 4, 5]);

      final dbIds = {
        for (final e in await db.select(db.exercises).get()) e.id: e.name,
      };
      for (final p in plans) {
        for (final ex
            in (p['exercises'] as List).cast<Map<String, dynamic>>()) {
          expect(
            dbIds[ex['exerciseId']],
            ex['name'],
            reason: 'id ${ex['exerciseId']} tem que ser o do banco',
          );
          expect(ex['sets'], 3);
        }
      }
    });

    test(
      'inclui a última carga de cada exercício, e nulo quando nunca treinou',
      () async {
        final firstId = (await PlanRepo(
          db,
        ).watchAll().first).first.items.first.exercise.id;
        await sets.add(
          date: '2026-11-25',
          exerciseId: firstId,
          reps: 8,
          weightKg: 77.5,
        );
        await sync.pushPlans();
        final plans =
            ((jsonDecode(bridge.pushedPlans.single) as Map)['plans'] as List)
                .cast<Map<String, dynamic>>();
        final exs = plans
            .expand(
              (p) => (p['exercises'] as List).cast<Map<String, dynamic>>(),
            )
            .toList();
        final trained = exs.firstWhere((e) => e['exerciseId'] == firstId);
        expect((trained['lastKg'], trained['lastReps']), (77.5, 8));
        expect(exs.any((e) => e['lastKg'] == null), isTrue);
      },
    );

    test('plano editado no celular muda o que vai ao relógio', () async {
      final repo = PlanRepo(db);
      final id = await repo.createPlan('Treino de teste', weekday: 3);
      await sync.pushPlans();
      final plans =
          ((jsonDecode(bridge.pushedPlans.single) as Map)['plans'] as List)
              .cast<Map<String, dynamic>>();
      expect(
        plans.any((p) => p['name'] == 'Treino de teste' && p['weekday'] == 3),
        isTrue,
      );
      expect(id, greaterThan(0));
    });
  });

  group('descanso entre séries', () {
    Future<List<Map<String, dynamic>>> pushedExercises(WearSync s) async {
      await s.pushPlans();
      final json = jsonDecode(bridge.pushedPlans.last) as Map<String, dynamic>;
      return [
        for (final p in (json['plans'] as List).cast<Map<String, dynamic>>())
          ...(p['exercises'] as List).cast<Map<String, dynamic>>(),
      ];
    }

    test('sem exceção, todo exercício leva o padrão dos Ajustes', () async {
      final custom = WearSync(
        db,
        sets,
        PlanRepo(db),
        bridge,
        defaultRest: () => 75,
      );
      final exs = await pushedExercises(custom);
      expect(exs.every((e) => e['restSeconds'] == 75), isTrue);
      final json = jsonDecode(bridge.pushedPlans.last) as Map<String, dynamic>;
      expect(json['defaultRestSeconds'], 75);
    });

    test(
      'o descanso do exercício vence o padrão, e os outros seguem o padrão',
      () async {
        final repo = PlanRepo(db);
        final first = (await repo.watchAll().first).first.items.first;
        await repo.updateItem(
          first.link.id,
          sets: first.link.sets,
          scheme: first.link.scheme,
          restSeconds: const Value(150),
        );
        final s = WearSync(db, sets, repo, bridge, defaultRest: () => 60);
        final exs = await pushedExercises(s);
        expect(exs.where((e) => e['restSeconds'] == 150).length, 1);
        expect(exs.where((e) => e['restSeconds'] == 60).length, exs.length - 1);
      },
    );

    test('apagar a exceção (Value(null)) volta ao padrão', () async {
      final repo = PlanRepo(db);
      final first = (await repo.watchAll().first).first.items.first;
      await repo.updateItem(
        first.link.id,
        sets: 3,
        scheme: '3x8',
        restSeconds: const Value(150),
      );
      await repo.updateItem(
        first.link.id,
        sets: 3,
        scheme: '3x8',
        restSeconds: const Value(null),
      );
      final item = (await repo.watchAll().first).first.items.first;
      expect(item.link.restSeconds, isNull);
    });

    test(
      'editar séries/esquema sem passar o descanso NÃO apaga a exceção',
      () async {
        final repo = PlanRepo(db);
        final first = (await repo.watchAll().first).first.items.first;
        await repo.updateItem(
          first.link.id,
          sets: 3,
          scheme: '3x8',
          restSeconds: const Value(150),
        );
        await repo.updateItem(
          first.link.id,
          sets: 4,
          scheme: '4x6',
        ); // sem mexer no descanso
        final item = (await repo.watchAll().first).first.items.first;
        expect((item.link.sets, item.link.restSeconds), (4, 150));
      },
    );

    test('limites e formato do valor', () {
      expect(clampRest(5), minRestSeconds);
      expect(clampRest(9999), maxRestSeconds);
      expect(clampRest(90), 90);
      expect(formatRest(90), '1:30');
      expect(formatRest(120), '2:00');
      expect(formatRest(65), '1:05');
      expect(formatRest(45), '0:45');
    });
  });
}
