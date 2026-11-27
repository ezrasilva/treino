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
