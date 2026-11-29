import 'package:drift/drift.dart';

/// Refeições lançadas. `date` = `yyyy-MM-dd`; `createdAt` = epoch millis (UTC).
class Meals extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get date => text()();
  TextColumn get name => text()();
  IntColumn get kcal => integer()();
  RealColumn get proteinG => real()();
  IntColumn get createdAt => integer()();
}

/// Biblioteca de exercícios (fase 2). `name` é único.
/// `muscleGroup`, `equipment`, `imageRef` (caminho de asset), `wgerId` e `attribution`
/// vêm da carga do wger (ver `data/seed/wger_seeder.dart`) e ficam nulos nos exercícios do usuário.
class Exercises extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
  TextColumn get muscleGroup => text().nullable()();
  TextColumn get equipment => text().nullable()();
  TextColumn get imageRef => text().nullable()();

  /// Id do exercício no wger (null para exercícios criados pelo usuário).
  IntColumn get wgerId => integer().nullable()();

  /// Crédito de autor e licença (CC-BY-SA) do texto e da imagem vindos do wger.
  TextColumn get attribution => text().nullable()();
}

/// Plano de treino. `weekday` segue `DateTime.weekday` (1 = segunda ... 7 = domingo); null = sem dia fixo.
class Plans extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get weekday => integer().nullable()();
  IntColumn get ordem => integer()();

  /// Programa a que este plano (sessão) pertence; nulo = plano avulso do usuário.
  IntColumn get programId => integer().nullable()();
}

/// Exercício dentro de um plano, com ordem e esquema (séries × repetições).
class PlanExercises extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get planId =>
      integer().references(Plans, #id, onDelete: KeyAction.cascade)();
  IntColumn get exerciseId => integer().references(Exercises, #id)();
  IntColumn get ordem => integer()();
  IntColumn get sets => integer()();

  /// Texto do esquema, ex.: "3x8-12".
  TextColumn get scheme => text()();

  /// Descanso entre séries deste exercício, em segundos. Nulo = usa o padrão dos Ajustes.
  IntColumn get restSeconds => integer().nullable()();

  /// Cadência `descida-pausa-subida-pausa` (ex.: `3-1-X-0`); nulo = sem cadência.
  TextColumn get tempo => text().nullable()();

  /// Exercício unilateral: o app pede o lado e sugere o lado fraco (esquerdo) primeiro.
  BoolColumn get unilateral => boolean().withDefault(const Constant(false))();

  /// `s` quando a "repetição" é em segundos (prancha); nulo = repetições.
  TextColumn get repsUnit => text().nullable()();
}

/// Séries registradas. `uuid` existe desde a fase 1 para o sync idempotente da fase 5.
/// Desde a v2 o exercício é referenciado por `exerciseId` (na v1 era o nome em texto).
class SetLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  TextColumn get date => text()();
  IntColumn get exerciseId => integer().references(Exercises, #id)();
  IntColumn get setIndex => integer()();
  IntColumn get reps => integer()();
  RealColumn get weightKg => real()();
  TextColumn get source => text().withDefault(const Constant('phone'))();

  /// Repetições em reserva (0 a 4); nulo = não informado (séries antigas ou do relógio).
  IntColumn get rir => integer().nullable()();

  /// `left`, `right` ou `both`; nulo = não informado.
  TextColumn get side => text().nullable()();
}

class WeightEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get date => text()();
  RealColumn get kg => real()();
}

/// Base de alimentos: valores **por 100 g**. `source`: 'taco' (carga embutida),
/// 'off' (Open Food Facts, em cache) ou 'user'. `sourceRef` = código na fonte
/// (nº na TACO ou código de barras). `barcode` só para itens do Open Food Facts.
class Foods extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  RealColumn get kcal100g => real()();
  RealColumn get protein100g => real()();
  TextColumn get source => text()();
  TextColumn get sourceRef => text().nullable()();
  TextColumn get barcode => text().nullable()();
  TextColumn get brand => text().nullable()();
  TextColumn get groupName => text().nullable()();

  /// Unidade da porção: 'g' (sólidos) ou 'ml' (líquidos, quando a fonte informa).
  /// Null = produto guardado antes de a unidade existir; vale 'g' até reconsultar.
  TextColumn get unit => text().nullable()();
}

/// Refeição favorita (ex.: "arroz + feijão + ovo"): totais prontos para relançar.
class FavoriteMeals extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get kcal => integer()();
  RealColumn get proteinG => real()();
}

/// Resumo diário vindo do Health Connect (somente leitura): passos, sono e FC média.
/// `date` = `yyyy-MM-dd`. O sono é atribuído ao dia em que a pessoa acordou.
/// Campos nulos = sem dado naquele dia. Nada daqui sai do aparelho.
@DataClassName('DailyHealthRow')
class DailyHealth extends Table {
  TextColumn get date => text()();
  IntColumn get steps => integer().nullable()();
  IntColumn get sleepMinutes => integer().nullable()();
  RealColumn get avgHr => real().nullable()();

  /// Epoch millis (UTC) da última sincronização desta linha.
  IntColumn get syncedAt => integer()();

  @override
  Set<Column> get primaryKey => {date};
}

/// Programa de treino periodizado importado de um arquivo `treino-program/1`.
/// `status`: `active` ou `archived` (no máximo um ativo). `json` guarda o arquivo
/// original inteiro (reimportar e ler os parâmetros do programa). `startDate` define a
/// semana atual (sempre calculada pela data). `contentHash` torna a reimportação idempotente.
@DataClassName('ProgramRow')
class Programs extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get schema => text()();
  TextColumn get startDate => text()();
  TextColumn get status => text()();
  TextColumn get json => text()();
  TextColumn get contentHash => text()();
  IntColumn get importedAt => integer()();
}

/// Blocos do programa (`weeks` = semanas do bloco, separadas por vírgula).
class ProgramBlocks extends Table {
  IntColumn get programId =>
      integer().references(Programs, #id, onDelete: KeyAction.cascade)();
  IntColumn get blockId => integer()();
  TextColumn get weeks => text()();
  TextColumn get focus => text().nullable()();

  @override
  Set<Column> get primaryKey => {programId, blockId};
}

/// Prescrição de um exercício do plano em um bloco: séries, faixa, RIR por semana ativa.
/// `rir` = lista de textos separados por `;` (ex.: `3;2;1-2`).
class ProgramPrescriptions extends Table {
  IntColumn get planExerciseId =>
      integer().references(PlanExercises, #id, onDelete: KeyAction.cascade)();
  IntColumn get blockId => integer()();
  IntColumn get sets => integer()();
  IntColumn get repsMin => integer()();
  IntColumn get repsMax => integer()();
  TextColumn get rir => text()();

  @override
  Set<Column> get primaryKey => {planExerciseId, blockId};
}

/// Medidas com fita (cm). `site`: braco, antebraco, coxa. `side`: left/right.
/// `state`: relaxed/contracted. `cm` nulo não é gravado.
class BodyMeasurements extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get date => text()();
  TextColumn get site => text()();
  TextColumn get side => text()();
  TextColumn get state => text()();
  RealColumn get cm => real()();
}

/// Escolhas confirmadas pelo usuário ao importar um programa: nome (normalizado, sem
/// acento e caixa) → exercício da biblioteca. Nada é associado sem confirmação.
class ExerciseAliases extends Table {
  TextColumn get alias => text()();
  IntColumn get exerciseId =>
      integer().references(Exercises, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column> get primaryKey => {alias};
}
