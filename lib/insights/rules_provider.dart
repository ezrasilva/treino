import 'insights_provider.dart';
import 'week_report.dart';

/// Sugestões por REGRAS sobre os números da semana. Não usa IA nem rede: serve de reserva
/// offline e mostra, com contas simples, o mesmo tipo de leitura que a IA faz.
class RulesInsightsProvider implements InsightsProvider {
  RulesInsightsProvider({DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final DateTime Function() _now;

  @override
  String get id => 'rules';

  @override
  Future<InsightsResult> generate(WeekReport r) async {
    return InsightsResult(
      text: compose(r),
      generatedAt: _now(),
      providerId: id,
      basis: r.toPromptText(),
    );
  }

  /// Texto das regras. Público para teste.
  String compose(WeekReport r) {
    if (!r.hasAnyData) {
      return 'Resumo da semana\nAinda não há registros nos últimos 7 dias. '
          'Registre treinos, refeições e peso para receber sugestões.';
    }

    final good = <String>[];
    final tips = <String>[];

    // Treino.
    if (r.trainingDays == 0) {
      tips.add(
        'Nenhum treino foi registrado na semana. Se treinou, registre as séries para acompanhar a evolução.',
      );
    } else {
      good.add(
        '${r.trainingDays} dia(s) de treino, ${r.totalSets} séries registradas.',
      );
    }

    // Dieta.
    if (r.dietDaysLogged == 0) {
      tips.add(
        'Nenhuma refeição registrada. Sem isso não dá para comparar com as metas.',
      );
    } else {
      if (r.dietDaysLogged < 3) {
        tips.add(
          'Só ${r.dietDaysLogged} de 7 dias com refeições registradas: a leitura da dieta é fraca. Registrar todos os dias melhora as sugestões.',
        );
      }
      final kcal = r.avgKcal!;
      final protein = r.avgProteinG!;
      if (protein >= r.proteinGoalG) {
        good.add(
          'Proteína média de ${_n(protein)} g/dia, na meta de ${r.proteinGoalG} g.',
        );
      } else if (protein >= r.proteinGoalG * 0.9) {
        good.add(
          'Proteína média de ${_n(protein)} g/dia, perto da meta de ${r.proteinGoalG} g.',
        );
      } else {
        tips.add(
          'Proteína média de ${_n(protein)} g/dia, abaixo da meta de ${r.proteinGoalG} g '
          '(meta atingida em ${r.daysProteinGoal} dos ${r.dietDaysLogged} dias registrados). '
          'Vale reforçar a proteína nas refeições.',
        );
      }
      if (kcal < r.kcalGoal * 0.9) {
        tips.add(
          'Calorias médias de ${_n(kcal)} kcal/dia, abaixo da meta de ${r.kcalGoal} kcal. '
          'Se o objetivo é ganhar massa, dá para aumentar as porções.',
        );
      } else if (kcal > r.kcalGoal * 1.1) {
        tips.add(
          'Calorias médias de ${_n(kcal)} kcal/dia, acima da meta de ${r.kcalGoal} kcal.',
        );
      } else {
        good.add(
          'Calorias médias de ${_n(kcal)} kcal/dia, dentro de 10% da meta de ${r.kcalGoal} kcal.',
        );
      }
    }

    // Peso.
    final d = r.weightDeltaKg;
    if (d != null) {
      final sign = d >= 0 ? '+' : '−';
      (d.abs() < 0.05 ? good : tips).add(
        'Peso: ${_n(r.weightStartKg!)} kg → ${_n(r.weightEndKg!)} kg ($sign${_n(d.abs())} kg na semana). '
        'Compare com o seu objetivo; variações de poucos dias oscilam com hidratação e refeições.',
      );
    }

    // Sono (referência geral de 7 h, não é meta médica).
    if (r.avgSleepMinutes != null) {
      final h = r.avgSleepMinutes! / 60;
      if (h < 7) {
        tips.add(
          'Sono médio de ${_n(h)} h por noite, abaixo da referência geral de 7 h. '
          'Sono curto costuma atrapalhar a recuperação do treino.',
        );
      } else {
        good.add('Sono médio de ${_n(h)} h por noite.');
      }
    }

    final b = StringBuffer('Resumo da semana\n')
      ..writeln(
        '${r.startDay} a ${r.endDay}: ${r.trainingDays} dia(s) de treino, '
        '${r.dietDaysLogged} dia(s) com dieta registrada.',
      )
      ..writeln()
      ..writeln('O que foi bem');
    b.writeln(
      good.isEmpty
          ? '- Ainda sem destaques com os dados disponíveis.'
          : good.map((e) => '- $e').join('\n'),
    );
    b
      ..writeln()
      ..writeln('Sugestões');
    b.write(
      tips.isEmpty
          ? '- Mantenha a rotina e continue registrando.'
          : tips.map((e) => '- $e').join('\n'),
    );
    return b.toString();
  }

  static String _n(double v) =>
      (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1))
          .replaceAll('.', ',');
}
