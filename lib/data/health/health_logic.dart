import '../../core/dates.dart';
import '../db/app_database.dart';

/// Janela de um dia civil local: [00:00, 00:00 do dia seguinte).
({DateTime start, DateTime end}) dayWindow(String day) {
  final d = DateTime.parse(day);
  return (
    start: DateTime(d.year, d.month, d.day),
    end: DateTime(d.year, d.month, d.day + 1),
  );
}

/// Janela do sono atribuído a [day] (o dia em que se acorda): do fim da tarde
/// anterior (18h) até o meio-dia de [day]. Janelas de dias seguidos não se
/// sobrepõem, então nenhuma noite é contada duas vezes.
({DateTime start, DateTime end}) sleepWindow(String day) {
  final d = DateTime.parse(day);
  return (
    start: DateTime(d.year, d.month, d.day - 1, 18),
    end: DateTime(d.year, d.month, d.day, 12),
  );
}

/// Minutos dormindo. Prefere a soma das fases de sono (dormindo, leve, profundo,
/// REM), que não conta o tempo acordado na cama; sem fases, usa a duração da
/// sessão inteira. Sem nada, null.
int? pickSleepMinutes({
  num asleep = 0,
  num light = 0,
  num deep = 0,
  num rem = 0,
  num session = 0,
}) {
  final staged = (asleep + light + deep + rem).round();
  if (staged > 0) return staged;
  final s = session.round();
  return s > 0 ? s : null;
}

/// "7h 32min" (ou "45min" abaixo de 1 hora).
String formatSleep(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '${m}min';
  return '${h}h ${m.toString().padLeft(2, '0')}min';
}

/// Os últimos [count] dias terminando em [endDay], do mais antigo ao mais novo.
List<String> lastDays(String endDay, int count) {
  final end = DateTime.parse(endDay);
  return [
    for (var i = count - 1; i >= 0; i--)
      dayKey(DateTime(end.year, end.month, end.day - i)),
  ];
}

/// Um dia de treino com o sono da manhã dele, lado a lado.
class SleepTrainingRow {
  const SleepTrainingRow({
    required this.date,
    required this.sleepMinutes,
    required this.volumeKg,
    required this.sets,
  });

  final String date;

  /// Sono da noite anterior ao treino; null se não houver dado de saúde.
  final int? sleepMinutes;

  /// Soma de carga × repetições do dia (kg).
  final double volumeKg;
  final int sets;
}

/// Junta sono e treino por dia, só nos dias com treino. Só mostra os dois números
/// lado a lado: não calcula correlação nem sugere causa.
List<SleepTrainingRow> sleepVsTraining({
  required List<DailyHealthRow> health,
  required List<SetLog> sets,
}) {
  final sleepByDay = {for (final h in health) h.date: h.sleepMinutes};
  final volume = <String, double>{};
  final count = <String, int>{};
  for (final s in sets) {
    volume[s.date] = (volume[s.date] ?? 0) + s.weightKg * s.reps;
    count[s.date] = (count[s.date] ?? 0) + 1;
  }
  final days = volume.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final d in days)
      SleepTrainingRow(
        date: d,
        sleepMinutes: sleepByDay[d],
        volumeKg: volume[d]!,
        sets: count[d]!,
      ),
  ];
}
