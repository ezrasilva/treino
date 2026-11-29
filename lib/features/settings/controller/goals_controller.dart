import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../today/controller/today_controller.dart';
import 'theme_controller.dart';

const _kcalKey = 'goal_kcal';
const _proteinKey = 'goal_protein_g';
const _proteinPerKgKey = 'goal_protein_per_kg';

/// Faixa de proteína usual em g/kg (informativa; o valor é do usuário).
const proteinPerKgRange = (min: 1.6, max: 2.0);

class Goals {
  const Goals({
    required this.kcal,
    required this.proteinG,
    this.proteinPerKg,
    this.weightKg,
  });

  final int kcal;

  /// Meta efetiva em gramas: g/kg × último peso, se houver os dois; senão o valor fixo.
  final int proteinG;

  /// g/kg escolhido pelo usuário (nulo = usa gramas fixas).
  final double? proteinPerKg;

  /// Último peso registrado (base do cálculo em g/kg).
  final double? weightKg;

  bool get proteinFromWeight => proteinPerKg != null && weightKg != null;
}

/// Metas diárias editáveis, salvas no aparelho. Valores de partida em `constants.dart`.
/// A proteína pode ser definida em g/kg: a meta acompanha o último peso registrado.
class GoalsController extends Notifier<Goals> {
  @override
  Goals build() {
    final prefs = ref.read(sharedPreferencesProvider);
    final weight = ref.watch(latestWeightProvider).value?.kg;
    final perKg = prefs.getDouble(_proteinPerKgKey);
    final fixed = prefs.getInt(_proteinKey) ?? dailyProteinGoalG;
    return Goals(
      kcal: prefs.getInt(_kcalKey) ?? dailyKcalGoal,
      proteinG: perKg != null && weight != null
          ? (perKg * weight).round()
          : fixed,
      proteinPerKg: perKg,
      weightKg: weight,
    );
  }

  Goals _with({
    int? kcal,
    int? proteinG,
    double? perKg,
    bool clearPerKg = false,
  }) {
    final per = clearPerKg ? null : (perKg ?? state.proteinPerKg);
    return Goals(
      kcal: kcal ?? state.kcal,
      proteinG: proteinG ?? state.proteinG,
      proteinPerKg: per,
      weightKg: state.weightKg,
    );
  }

  Future<void> setKcal(int kcal) async {
    state = _with(kcal: kcal);
    await ref.read(sharedPreferencesProvider).setInt(_kcalKey, kcal);
  }

  /// Meta fixa em gramas; desliga o modo g/kg.
  Future<void> setProteinG(int proteinG) async {
    state = _with(proteinG: proteinG, clearPerKg: true);
    final p = ref.read(sharedPreferencesProvider);
    await p.setInt(_proteinKey, proteinG);
    await p.remove(_proteinPerKgKey);
  }

  /// Meta em g/kg: a meta em gramas passa a seguir o último peso registrado.
  Future<void> setProteinPerKg(double perKg) async {
    final w = state.weightKg;
    state = _with(
      perKg: perKg,
      proteinG: w == null ? null : (perKg * w).round(),
    );
    await ref
        .read(sharedPreferencesProvider)
        .setDouble(_proteinPerKgKey, perKg);
  }
}

final goalsProvider = NotifierProvider<GoalsController, Goals>(
  GoalsController.new,
);
