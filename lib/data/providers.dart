import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import 'db/app_database.dart';
import 'remote/off_client.dart';
import 'repo/barcode_lookup.dart';
import 'repo/exercise_repo.dart';
import 'repo/favorite_repo.dart';
import 'repo/food_repo.dart';
import 'repo/meal_repo.dart';
import 'repo/plan_repo.dart';
import 'repo/set_log_repo.dart';
import 'repo/weight_repo.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// Relógio injetável (testes sobrescrevem).
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final mealRepoProvider = Provider<MealRepo>(
  (ref) => MealRepo(ref.watch(databaseProvider), ref.watch(clockProvider)),
);
final setLogRepoProvider = Provider<SetLogRepo>(
  (ref) => SetLogRepo(ref.watch(databaseProvider)),
);
final exerciseRepoProvider = Provider<ExerciseRepo>(
  (ref) => ExerciseRepo(ref.watch(databaseProvider)),
);
final planRepoProvider = Provider<PlanRepo>(
  (ref) => PlanRepo(ref.watch(databaseProvider)),
);
final weightRepoProvider = Provider<WeightRepo>(
  (ref) => WeightRepo(ref.watch(databaseProvider)),
);

final foodRepoProvider = Provider<FoodRepo>(
  (ref) => FoodRepo(ref.watch(databaseProvider)),
);
final favoriteRepoProvider = Provider<FavoriteRepo>(
  (ref) => FavoriteRepo(ref.watch(databaseProvider)),
);

/// Cliente do Open Food Facts (testes sobrescrevem com um cliente HTTP falso).
final offClientProvider = Provider<OffClient>((ref) {
  final client = OffClient();
  ref.onDispose(client.close);
  return client;
});

final barcodeLookupProvider = Provider<BarcodeLookup>(
  (ref) =>
      BarcodeLookup(ref.watch(foodRepoProvider), ref.watch(offClientProvider)),
);

/// Intervalo com que o dia atual é reavaliado (testes sobrescrevem).
final dayCheckIntervalProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 20),
);

/// Dia atual (`yyyy-MM-dd`). Reemite quando a data vira, sem fixar o dia na criação.
final todayProvider = StreamProvider<String>((ref) async* {
  final clock = ref.watch(clockProvider);
  final interval = ref.watch(dayCheckIntervalProvider);
  var last = dayKey(clock());
  yield last;
  await for (final _ in Stream<void>.periodic(interval)) {
    final now = dayKey(clock());
    if (now != last) {
      last = now;
      yield now;
    }
  }
});
