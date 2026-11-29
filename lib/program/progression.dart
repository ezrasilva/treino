import 'program.dart';

/// Uma série já registrada (para decidir a próxima carga).
class SetResult {
  const SetResult(this.kg, this.reps, {this.rir});
  final double kg;
  final int reps;
  final int? rir;
}

enum LoadAction { none, raise, repeat, reduce }

class LoadAdvice {
  const LoadAdvice(this.action, this.message, {this.fromKg});
  final LoadAction action;
  final String message;

  /// Carga da última sessão (maior carga usada), se houver.
  final double? fromKg;
}

double _topKg(List<SetResult> s) =>
    s.map((e) => e.kg).reduce((a, b) => a > b ? a : b);

/// Série "abaixo do piso": menos repetições que o mínimo da faixa.
bool belowFloor(SetResult s, RepRange r) => s.reps < r.min;

/// Uma sessão fracassou no piso quando mais da metade das séries ficou abaixo dele.
bool sessionFailedFloor(List<SetResult> sets, RepRange r) =>
    sets.isNotEmpty &&
    sets.where((s) => belowFloor(s, r)).length * 2 > sets.length;

/// Dupla progressão (regra do programa): sobe a carga ao completar o topo da faixa em
/// todas as séries planejadas, sem RIR abaixo do alvo; mais da metade das séries abaixo do
/// piso pede reduzir; no meio, repete a carga. Não calcula quanto subir: o incremento
/// depende dos halteres e anilhas disponíveis (o programa só dá referências em texto).
LoadAdvice suggestLoad({
  required List<SetResult> last,
  required RepRange reps,
  required RirTarget rir,
  required int plannedSets,
}) {
  if (last.isEmpty) {
    return const LoadAdvice(
      LoadAction.none,
      'Sem histórico deste exercício: ache uma carga que deixe o RIR alvo.',
    );
  }
  final kg = _topKg(last);
  final failed = sessionFailedFloor(last, reps);
  if (failed) {
    return LoadAdvice(
      LoadAction.reduce,
      'Reduzir a carga: a maioria das séries ficou abaixo de ${reps.min} repetições.',
      fromKg: kg,
    );
  }
  final allTop =
      last.length >= plannedSets && last.every((s) => s.reps >= reps.max);
  final tooHard = last.any((s) => s.rir != null && s.rir! < rir.min);
  if (allTop && !tooHard) {
    return LoadAdvice(
      LoadAction.raise,
      'Subir a carga: topo da faixa (${reps.max}) em todas as séries com RIR dentro do alvo.',
      fromKg: kg,
    );
  }
  return LoadAdvice(
    LoadAction.repeat,
    allTop
        ? 'Repetir a carga: topo da faixa, mas com RIR abaixo do alvo (${rir.min}).'
        : 'Repetir a carga e buscar o topo da faixa (${reps.max}) em todas as séries.',
    fromKg: kg,
  );
}

/// Carga do deload: a última carga × fator, arredondada para 0,5 kg (aproximação).
double deloadKg(double lastKg, double factor) =>
    (lastKg * factor * 2).round() / 2;

/// Gatilho: [sessions] (da mais antiga à mais recente) tem as duas últimas abaixo do piso.
bool failedFloorTwice(List<List<SetResult>> sessions, RepRange r) {
  if (sessions.length < 2) return false;
  final a = sessions[sessions.length - 2];
  final b = sessions[sessions.length - 1];
  return sessionFailedFloor(a, r) && sessionFailedFloor(b, r);
}

/// Gatilho: [minutes] são os minutos de sono das noites mais recentes, da mais antiga à
/// mais recente (nulo = sem dado); dispara com [nights] noites seguidas abaixo de [limit].
bool shortSleepStreak(List<int?> minutes, {int nights = 3, int limit = 300}) {
  var run = 0;
  for (final m in minutes) {
    run = (m != null && m < limit) ? run + 1 : 0;
    if (run >= nights) return true;
  }
  return false;
}

/// 1RM estimado a partir da série da reavaliação (carga × fator do programa).
double estimatedOneRm(double kg, double factor) => kg * factor;
