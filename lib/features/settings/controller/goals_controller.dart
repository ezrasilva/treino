import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import 'theme_controller.dart';

const _kcalKey = 'goal_kcal';
const _proteinKey = 'goal_protein_g';

class Goals {
  const Goals({required this.kcal, required this.proteinG});

  final int kcal;
  final int proteinG;
}

/// Metas diárias editáveis, salvas no aparelho. Valores de partida em `constants.dart`.
class GoalsController extends Notifier<Goals> {
  @override
  Goals build() {
    final prefs = ref.read(sharedPreferencesProvider);
    return Goals(
      kcal: prefs.getInt(_kcalKey) ?? dailyKcalGoal,
      proteinG: prefs.getInt(_proteinKey) ?? dailyProteinGoalG,
    );
  }

  Future<void> setKcal(int kcal) async {
    state = Goals(kcal: kcal, proteinG: state.proteinG);
    await ref.read(sharedPreferencesProvider).setInt(_kcalKey, kcal);
  }

  Future<void> setProteinG(int proteinG) async {
    state = Goals(kcal: state.kcal, proteinG: proteinG);
    await ref.read(sharedPreferencesProvider).setInt(_proteinKey, proteinG);
  }
}

final goalsProvider = NotifierProvider<GoalsController, Goals>(
  GoalsController.new,
);
