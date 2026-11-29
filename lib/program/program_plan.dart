import 'program.dart';

/// Datas como `yyyy-MM-dd`; contas em UTC para o horário de verão não deslocar o dia.
DateTime parseDay(String s) {
  final p = s.split('-');
  return DateTime.utc(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

String dayString(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime mondayOf(DateTime d) {
  final u = DateTime.utc(d.year, d.month, d.day);
  return u.subtract(Duration(days: u.weekday - 1));
}

/// Semana do programa (1 = a semana, de segunda a domingo, que contém `startDate`).
/// Sempre calculada pela data, sem contador. Antes do início devolve 0 ou negativo;
/// depois do fim, um número maior que `weeks` (quem chama decide como mostrar).
int programWeek(String startDate, DateTime today) {
  final diff = mondayOf(today).difference(mondayOf(parseDay(startDate))).inDays;
  return diff ~/ 7 + 1;
}

enum WeekKind { normal, deload, calibration, reassessment }

/// Série pesada da semana de reavaliação.
class TopSet {
  const TopSet(this.reps, this.rir);
  final int reps;
  final int rir;
}

/// O que prescrever para um exercício em uma semana.
class WeekTarget {
  const WeekTarget({
    required this.week,
    required this.block,
    required this.kind,
    required this.sets,
    required this.reps,
    required this.rirText,
    this.loadFactor = 1,
    this.topSet,
    this.suggestLoad = true,
  });

  final int week;
  final int block;
  final WeekKind kind;
  final int sets;
  final RepRange reps;

  /// RIR alvo para mostrar (`"2"`, `"1-2"`, `"4+"`).
  final String rirText;

  /// Multiplicador da carga da última sessão (deload); 1 nas demais semanas.
  final double loadFactor;

  /// Série pesada da reavaliação (se este exercício é reavaliado).
  final TopSet? topSet;

  /// Falso na calibração: não se sugere carga, o usuário a descobre.
  final bool suggestLoad;

  String describe({String? tempo, String unit = ''}) {
    final r = unit == 's' ? '${reps}s' : '$reps';
    final t = tempo == null ? '' : ', tempo $tempo';
    return '$sets×$r, RIR $rirText$t';
  }
}

/// Alvo de [ex] na [week]; nulo se a semana está fora do programa.
WeekTarget? targetFor(Program p, ProgramExercise ex, int week) {
  final block = p.blockOfWeek(week);
  if (block == null) return null;
  final presc = ex.forBlock(block.id);
  if (presc == null) return null;

  final ra = p.reassessment;
  final reassessed =
      ra != null && ra.week == week && ra.exercises.contains(ex.exercise);
  final top = reassessed ? TopSet(ra.topSetReps, ra.rir) : null;

  final dl = p.deload;
  if (dl != null && dl.weeks.contains(week)) {
    final sets = (presc.sets * dl.setsFactor).ceil().clamp(1, presc.sets);
    // Reavaliação sem `withDeload` não reduz as séries; com ele, a série pesada vem
    // primeiro e só as demais seguem o deload.
    return WeekTarget(
      week: week,
      block: block.id,
      kind: reassessed ? WeekKind.reassessment : WeekKind.deload,
      sets: sets,
      reps: presc.reps,
      rirText: dl.rir,
      loadFactor: dl.loadFactor,
      topSet: top,
    );
  }

  final active =
      block.weeks.where((w) => !(dl?.weeks.contains(w) ?? false)).toList()
        ..sort();
  final i = active.indexOf(week).clamp(0, presc.rir.length - 1);
  if (p.calibrationWeek == week) {
    return WeekTarget(
      week: week,
      block: block.id,
      kind: WeekKind.calibration,
      sets: presc.sets,
      reps: presc.reps,
      rirText: '3',
      suggestLoad: false,
    );
  }
  return WeekTarget(
    week: week,
    block: block.id,
    kind: reassessed ? WeekKind.reassessment : WeekKind.normal,
    sets: presc.sets,
    reps: presc.reps,
    rirText: presc.rir[i].toString(),
    topSet: top,
  );
}
