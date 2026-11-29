import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drift/native.dart';
import 'package:treino/core/constants.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/data/providers.dart';
import 'package:treino/features/today/controller/today_controller.dart';
import 'package:treino/features/settings/controller/goals_controller.dart';
import 'package:treino/features/settings/controller/theme_controller.dart';

late AppDatabase _db;

Future<ProviderContainer> _container() async {
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      databaseProvider.overrideWithValue(_db),
    ],
  );
  addTearDown(c.dispose);
  // Providers sem ouvinte ficam pausados: escuta o peso como a tela faria.
  c.listen(latestWeightProvider, (_, _) {});
  c.listen(goalsProvider, (_, _) {});
  return c;
}

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  setUp(() => _db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => _db.close());

  test('metas começam nos valores iniciais', () async {
    SharedPreferences.setMockInitialValues({});
    final c = await _container();
    expect(c.read(goalsProvider).kcal, dailyKcalGoal);
    expect(c.read(goalsProvider).proteinG, dailyProteinGoalG);
  });

  test('mudar a meta atualiza o estado e persiste', () async {
    SharedPreferences.setMockInitialValues({});
    final c = await _container();
    await c.read(goalsProvider.notifier).setKcal(3000);
    await c.read(goalsProvider.notifier).setProteinG(120);
    expect(c.read(goalsProvider).kcal, 3000);
    expect(c.read(goalsProvider).proteinG, 120);

    // Novo container (como reabrir o app) lê o que foi salvo.
    final c2 = await _container();
    expect(c2.read(goalsProvider).kcal, 3000);
    expect(c2.read(goalsProvider).proteinG, 120);
  });

  test('proteína em g/kg acompanha o último peso registrado', () async {
    SharedPreferences.setMockInitialValues({});
    final c = await _container();
    await _db
        .into(_db.weightEntries)
        .insert(WeightEntriesCompanion.insert(date: '2026-11-26', kg: 60));
    await _settle();
    await c.read(goalsProvider.notifier).setProteinPerKg(1.8);
    expect(c.read(goalsProvider).proteinG, 108);
    expect(c.read(goalsProvider).proteinFromWeight, isTrue);

    // Peso novo: a meta em gramas se recalcula sozinha.
    await _db
        .into(_db.weightEntries)
        .insert(WeightEntriesCompanion.insert(date: '2026-11-29', kg: 62));
    await _settle();
    expect(c.read(goalsProvider).proteinG, 112); // 1,8 × 62 = 111,6

    // Reabrir o app mantém o g/kg.
    final c2 = await _container();
    await _settle();
    expect(c2.read(goalsProvider).proteinPerKg, 1.8);
    expect(c2.read(goalsProvider).proteinG, 112);
  });

  test(
    'g/kg sem peso mantém a meta fixa; gramas fixas desligam o g/kg',
    () async {
      SharedPreferences.setMockInitialValues({});
      final c = await _container();
      await c.read(goalsProvider.notifier).setProteinPerKg(1.8);
      expect(c.read(goalsProvider).proteinG, dailyProteinGoalG);
      expect(c.read(goalsProvider).proteinFromWeight, isFalse);
      await c.read(goalsProvider.notifier).setProteinG(100);
      expect(c.read(goalsProvider).proteinPerKg, isNull);
      expect(c.read(goalsProvider).proteinG, 100);
    },
  );
}
