import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/data/repo/favorite_repo.dart';
import 'package:treino/data/repo/meal_repo.dart';
import 'package:treino/data/seed/taco_seeder.dart';
import 'package:treino/features/diet/food_logic.dart';

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  group('TACO embutida', () {
    final text = File('assets/seed/taco/taco.json').readAsStringSync();
    final data = jsonDecode(text) as Map<String, dynamic>;
    final foods = (data['foods'] as List).cast<Map<String, dynamic>>();

    test('traz a citação da fonte e valores numéricos válidos em todos os alimentos', () {
      expect(data['citation'], contains('NEPA'));
      expect(data['citation'], contains('TACO'));
      expect(foods.length, greaterThan(500));
      for (final f in foods) {
        expect(f['kcal100'], isA<num>(), reason: '${f['name']}');
        expect(f['protein100'], isA<num>(), reason: '${f['name']}');
        expect(
          (f['kcal100'] as num) >= 0 && (f['kcal100'] as num) <= 900,
          isTrue,
          reason: '${f['name']}',
        );
        expect(
          (f['protein100'] as num) >= 0 && (f['protein100'] as num) <= 100,
          isTrue,
          reason: '${f['name']}',
        );
      }
      expect(foods.map((f) => f['code']).toSet().length, foods.length);
    });

    test('valores conferidos à mão na Tabela 1 do PDF oficial', () {
      Map<String, dynamic> byCode(int c) =>
          foods.firstWhere((f) => f['code'] == c);
      expect(
        (byCode(1)['name'], byCode(1)['kcal100'], byCode(1)['protein100']),
        ('Arroz, integral, cozido', 124, 2.6),
      );
      expect(
        (
          byCode(488)['name'],
          byCode(488)['kcal100'],
          byCode(488)['protein100'],
        ),
        ('Ovo, de galinha, inteiro, cozido/10minutos', 146, 13.3),
      );
      expect(
        (byCode(8)['kcal100'], byCode(8)['protein100']),
        (443, 8.1),
      ); // Biscoito, doce, maisena
    });

    test(
      'importa tudo, é idempotente e "ovo cozido" é achado pela busca',
      () async {
        final seeder = TacoSeeder(db);
        expect(await seeder.import(text), foods.length);
        expect(await seeder.import(text), 0);
        final all = await db.select(db.foods).get();
        expect(all.length, foods.length);
        expect(
          all.every((f) => f.source == 'taco' && f.sourceRef != null),
          isTrue,
        );

        final r = searchFoods(all, 'ovo cozido');
        expect(r.first.name, 'Ovo, de galinha, inteiro, cozido/10minutos');
        final p = portionFor(
          kcal100g: r.first.kcal100g,
          protein100g: r.first.protein100g,
          grams: 100,
        );
        expect((p.kcal, p.proteinG), (146, 13.3));
      },
    );

    test('não traz valores que a TACO não publica (leite integral, óleos)', () {
      final names = foods.map((f) => f['name'] as String).toList();
      expect(names, isNot(contains('Leite, de vaca, integral')));
      expect(names.where((n) => n.startsWith('Óleo,')), isEmpty);
    });
  });

  group('favoritas', () {
    test('salvar, relançar e remover', () async {
      final repo = FavoriteRepo(db);
      await repo.save(name: 'Arroz + feijão + ovo', kcal: 520, proteinG: 24.5);
      final fav = (await repo.watchAll().first).single;
      expect(
        (fav.name, fav.kcal, fav.proteinG),
        ('Arroz + feijão + ovo', 520, 24.5),
      );

      final meals = MealRepo(db, DateTime.now);
      await meals.add(
        date: '2026-11-26',
        name: fav.name,
        kcal: fav.kcal,
        proteinG: fav.proteinG,
      );
      final today = await meals.watchByDate('2026-11-26').first;
      expect((today.single.kcal, today.single.proteinG), (520, 24.5));

      await repo.delete(fav.id);
      expect(await repo.watchAll().first, isEmpty);
      expect(
        (await meals.watchByDate('2026-11-26').first).length,
        1,
      ); // refeição lançada permanece
    });

    test('salvar de novo com o mesmo nome atualiza, não duplica', () async {
      final repo = FavoriteRepo(db);
      await repo.save(name: 'Vitamina', kcal: 300, proteinG: 20);
      await repo.save(name: 'vitamina', kcal: 350, proteinG: 25);
      final all = await repo.watchAll().first;
      expect(all.length, 1);
      expect((all.single.kcal, all.single.proteinG), (350, 25.0));
    });
  });
}
