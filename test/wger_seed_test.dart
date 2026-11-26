import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/data/seed/wger_seeder.dart';

String _json(List<Map<String, Object?>> items) =>
    jsonEncode({'source': 'wger.de', 'seedVersion': 1, 'exercises': items});

Map<String, Object?> _item(
  int id,
  String name, {
  String? image,
  String? muscle,
}) => {
  'wgerId': id,
  'name': name,
  'muscleGroup': muscle,
  'equipment': 'Halteres',
  'image': image,
  'attribution':
      'Texto: Fulano — CC-BY-SA 4 (https://x). Fonte: wger.de (exercício nº $id).',
};

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('insere novos, mescla com exercício do usuário sem renomear', () async {
    // "Supino reto" já existe (planos iniciais) com grupo muscular definido pelo usuário.
    await (db.update(db.exercises)..where((e) => e.name.equals('Supino reto')))
        .write(const ExercisesCompanion(muscleGroup: Value('Meu peitoral')));
    final before = (await db.select(db.exercises).get()).length;

    final r = await WgerSeeder(db).import(
      _json([
        _item(1, 'supino RETO', image: '1.png', muscle: 'Peito'),
        _item(2, 'Rosca martelo', image: '2.png', muscle: 'Braços'),
      ]),
    );
    expect((r.inserted, r.merged, r.skipped), (1, 1, 0));
    expect((await db.select(db.exercises).get()).length, before + 1);

    final supino = await (db.select(
      db.exercises,
    )..where((e) => e.name.equals('Supino reto'))).getSingle();
    expect(supino.name, 'Supino reto'); // não renomeado
    expect(supino.muscleGroup, 'Meu peitoral'); // valor do usuário preservado
    expect(supino.equipment, 'Halteres'); // vazio, preenchido
    expect(supino.wgerId, 1);
    expect(supino.imageRef, 'assets/seed/wger/img/1.png');
    expect(supino.attribution, contains('Fulano'));

    final novo = await (db.select(
      db.exercises,
    )..where((e) => e.wgerId.equals(2))).getSingle();
    expect(novo.name, 'Rosca martelo');
  });

  test('é idempotente: importar de novo não duplica', () async {
    final seeder = WgerSeeder(db);
    final json = _json([_item(10, 'Elevação frontal'), _item(11, 'Crucifixo')]);
    await seeder.import(json);
    final count = (await db.select(db.exercises).get()).length;
    final again = await seeder.import(json);
    expect((again.inserted, again.merged, again.skipped), (0, 0, 2));
    expect((await db.select(db.exercises).get()).length, count);
  });

  test(
    'séries já registradas continuam ligadas ao exercício após a importação',
    () async {
      final id =
          await (db.select(db.exercises)
                ..where((e) => e.name.equals('Agachamento')))
              .map((e) => e.id)
              .getSingle();
      await db
          .into(db.setLogs)
          .insert(
            SetLogsCompanion.insert(
              uuid: 'u-x',
              date: '2026-11-26',
              exerciseId: id,
              setIndex: 1,
              reps: 8,
              weightKg: 100,
            ),
          );
      await WgerSeeder(db)
          .import(_json([_item(5, 'Agachamento', muscle: 'Pernas')]));
      final log = await db.select(db.setLogs).getSingle();
      expect(log.exerciseId, id);
    },
  );

  group('carga embutida (assets/seed/wger)', () {
    final data = jsonDecode(
      File('assets/seed/wger/exercises.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final items = (data['exercises'] as List).cast<Map<String, dynamic>>();

    test('tem exercícios, nomes únicos e atribuição em todos', () {
      expect(items.length, greaterThan(100));
      final names = items
          .map((e) => (e['name'] as String).toLowerCase())
          .toList();
      expect(names.toSet().length, names.length);
      expect(items.map((e) => e['wgerId']).toSet().length, items.length);
      for (final e in items) {
        final a = e['attribution'] as String;
        expect(a, contains('CC'), reason: 'sem licença: ${e['name']}');
        expect(a, contains('wger.de'));
        expect(a, isNot(contains('@')), reason: 'e-mail exposto: ${e['name']}');
      }
    });

    test('toda imagem referenciada existe no disco', () {
      for (final e in items.where((e) => e['image'] != null)) {
        expect(
          File('assets/seed/wger/img/${e['image']}').existsSync(),
          isTrue,
          reason: '${e['image']}',
        );
      }
    });

    test('a carga completa importa sem erro e sem duplicar', () async {
      final text = File('assets/seed/wger/exercises.json').readAsStringSync();
      final r = await WgerSeeder(db).import(text);
      expect(r.inserted + r.merged, items.length);
      final again = await WgerSeeder(db).import(text);
      expect(again.skipped, items.length);
    });
  });
}
