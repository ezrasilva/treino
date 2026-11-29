import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import 'db/app_database.dart';
import 'remote/off_client.dart';
import 'repo/barcode_lookup.dart';
import 'repo/exercise_repo.dart';
import 'health/health_connect_source.dart';
import 'health/health_models.dart';
import 'health/health_sync.dart';
import 'repo/favorite_repo.dart';
import 'repo/health_repo.dart';
import 'repo/food_repo.dart';
import 'repo/meal_repo.dart';
import 'repo/measurement_repo.dart';
import 'repo/plan_repo.dart';
import 'repo/program_repo.dart';
import 'repo/set_log_repo.dart';
import '../features/settings/controller/rest_controller.dart';
import '../report/report_service.dart';
import 'sync/wear_bridge.dart';
import 'sync/wear_sync.dart';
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
final measurementRepoProvider = Provider<MeasurementRepo>(
  (ref) => MeasurementRepo(ref.watch(databaseProvider)),
);
final programRepoProvider = Provider<ProgramRepo>(
  (ref) => ProgramRepo(ref.watch(databaseProvider), ref.watch(clockProvider)),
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

final healthRepoProvider = Provider<HealthRepo>(
  (ref) => HealthRepo(ref.watch(databaseProvider), ref.watch(clockProvider)),
);

/// Fonte de dados de saúde (testes sobrescrevem com uma falsa).
final healthSourceProvider = Provider<HealthSource>(
  (ref) => HealthConnectSource(),
);

final healthSyncProvider = Provider<HealthSync>(
  (ref) => HealthSync(
    ref.watch(healthSourceProvider),
    ref.watch(healthRepoProvider),
    ref.watch(clockProvider),
  ),
);

/// Ponte com o código nativo que fala com o relógio (testes sobrescrevem).
final wearBridgeProvider = Provider<WearBridge>((ref) => PlatformWearBridge());

final wearSyncProvider = Provider<WearSync>(
  (ref) => WearSync(
    ref.watch(databaseProvider),
    ref.watch(setLogRepoProvider),
    ref.watch(planRepoProvider),
    ref.watch(wearBridgeProvider),
    // Lido na hora de publicar (não observado): quem muda o padrão republica o plano.
    defaultRest: () => ref.read(defaultRestProvider),
    programs: ref.watch(programRepoProvider),
  ),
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

final reportServiceProvider = Provider<ReportService>(
  (ref) => ReportService(
    db: ref.watch(databaseProvider),
    meals: ref.watch(mealRepoProvider),
    sets: ref.watch(setLogRepoProvider),
    weights: ref.watch(weightRepoProvider),
    health: ref.watch(healthRepoProvider),
    measurements: ref.watch(measurementRepoProvider),
    plans: ref.watch(planRepoProvider),
    programs: ref.watch(programRepoProvider),
    now: ref.watch(clockProvider),
  ),
);
