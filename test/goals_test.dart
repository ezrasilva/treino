import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treino/core/constants.dart';
import 'package:treino/features/settings/controller/goals_controller.dart';
import 'package:treino/features/settings/controller/theme_controller.dart';

Future<ProviderContainer> _container() async {
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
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
}
