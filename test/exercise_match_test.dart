import 'package:flutter_test/flutter_test.dart';
import 'package:treino/program/exercise_match.dart';

const _lib = [
  LibraryExercise(1, 'Cadeira extensora'),
  LibraryExercise(2, 'Agachamento búlgaro com halteres'),
  LibraryExercise(3, 'Flexora'),
  LibraryExercise(4, 'Supino no chão com halteres'),
  LibraryExercise(5, 'Terra romeno com barra'),
  LibraryExercise(6, 'Agachamento hack com barra'),
];

void main() {
  test('normaliza caixa, acento e pontuação', () {
    expect(
      normalizeName('  Agachamento BÚLGARO (ou afundo) '),
      'agachamento bulgaro ou afundo',
    );
    expect(normalizeName('Leg press 45°'), 'leg press 45');
    expect(normalizeName('Elevação pélvica'), 'elevacao pelvica');
  });

  test('casa sozinho só quando o nome é igual (sem caixa nem acento)', () {
    final r = matchExercises(['cadeira EXTENSORA', 'Mesa flexora'], _lib, {});
    expect((r[0].kind, r[0].exerciseId), (MatchKind.exact, 1));
    expect(r[1].kind, MatchKind.unresolved);
    expect(r[1].exerciseId, isNull); // nunca associa em silêncio
  });

  test('sugere o candidato mais próximo, sem aplicar', () {
    final r = matchExercises(['Agachamento búlgaro (ou afundo)'], _lib, {});
    expect(r.single.kind, MatchKind.unresolved);
    expect(r.single.candidates.first.id, 2);
    final s = matchExercises(['Stiff (romeno) com barra'], _lib, {}).single;
    expect(s.candidates.first.id, 5);
  });

  test('sem nenhum parecido: lista vazia (o usuário escolhe ou cria)', () {
    final r = matchExercises(
      ['Voador (crucifixo) na máquina ou cabo'],
      _lib,
      {},
    );
    expect(r.single.candidates, isEmpty);
    expect(r.single.kind, MatchKind.unresolved);
  });

  test('lembra a escolha já confirmada (alias)', () {
    final r = matchExercises(
      ['Mesa flexora'],
      _lib,
      {normalizeName('Mesa flexora'): 3},
    );
    expect((r.single.kind, r.single.exerciseId), (MatchKind.remembered, 3));
  });

  test('alias de exercício que não existe mais é ignorado', () {
    final r = matchExercises(
      ['Mesa flexora'],
      _lib,
      {normalizeName('Mesa flexora'): 999},
    );
    expect(r.single.kind, MatchKind.unresolved);
  });

  test('similaridade é simétrica e vai de 0 a 1', () {
    expect(nameSimilarity('Supino reto', 'supino  RETO'), 1);
    expect(nameSimilarity('abc', 'xyz'), 0);
    expect(
      nameSimilarity('Terra romeno', 'Romeno terra com barra'),
      nameSimilarity('Romeno terra com barra', 'Terra romeno'),
    );
  });
}
