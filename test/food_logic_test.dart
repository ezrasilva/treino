import 'package:flutter_test/flutter_test.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/features/diet/food_logic.dart';

Food _food(
  int id,
  String name, {
  double kcal = 100,
  double protein = 10,
  String? brand,
}) => Food(
  id: id,
  name: name,
  kcal100g: kcal,
  protein100g: protein,
  source: 'taco',
  brand: brand,
);

void main() {
  group('porção', () {
    test('100 g devolve os valores da fonte', () {
      final p = portionFor(kcal100g: 146, protein100g: 13.3, grams: 100);
      expect((p.kcal, p.proteinG), (146, 13.3));
    });

    test('50 g de ovo cozido (TACO 146 kcal e 13,3 g)', () {
      final p = portionFor(kcal100g: 146, protein100g: 13.3, grams: 50);
      expect(p.kcal, 73);
      expect(p.proteinG, 6.7); // 6,65 arredondado a 1 casa
    });

    test('porção maior que 100 g e decimais', () {
      final p = portionFor(kcal100g: 124, protein100g: 2.6, grams: 250);
      expect((p.kcal, p.proteinG), (310, 6.5));
      final q = portionFor(kcal100g: 539, protein100g: 6.3, grams: 15.5);
      expect(q.kcal, 84);
    });

    test('nome da refeição', () {
      expect(
        mealNameFor('Arroz, integral, cozido', 150),
        'Arroz, integral, cozido (150 g)',
      );
      expect(mealNameFor('Pão', 37.5), 'Pão (37,5 g)');
      expect(mealNameFor('YoPro', 250, unit: 'ml'), 'YoPro (250 ml)');
      expect(unitOf(_food(1, 'x')), 'g'); // sem unidade informada vale g
    });
  });

  group('busca', () {
    final all = [
      _food(1, 'Feijão, carioca, cozido'),
      _food(2, 'Feijão, preto, cru'),
      _food(3, 'Arroz, tipo 1, cozido'),
      _food(4, 'Ovo, de galinha, inteiro, cozido/10minutos'),
      _food(5, 'Ovo, de galinha, inteiro, frito'),
      _food(6, 'Biscoito cozido de algo'),
      _food(7, 'Nutella', brand: 'Ferrero'),
    ];

    test('ignora acentos e maiúsculas', () {
      expect(searchFoods(all, 'FEIJAO').map((f) => f.id), containsAll([1, 2]));
      expect(searchFoods(all, 'feijão').length, 2);
    });

    test('todos os termos precisam aparecer', () {
      final r = searchFoods(all, 'ovo cozido');
      expect(r.map((f) => f.id), [4]);
    });

    test('quem começa com o termo vem primeiro', () {
      final r = searchFoods(all, 'cozido');
      // "Biscoito cozido..." contém o termo mas não começa com ele; nenhum começa,
      // então vale o nome mais curto primeiro.
      expect(r.first.id, 3);
    });

    test('acha pela marca', () {
      expect(searchFoods(all, 'ferrero').single.id, 7);
    });

    test('busca vazia ou só espaços não devolve nada', () {
      expect(searchFoods(all, ''), isEmpty);
      expect(searchFoods(all, '   '), isEmpty);
    });
  });
}
