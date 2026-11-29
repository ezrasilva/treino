import 'dart:convert';

/// Formato `treino-program/1` (ver `docs/formatos/treino-program-1.md`).
/// O arquivo é só dado: nada nele é executado; campos desconhecidos são ignorados.
const programSchema = 'treino-program/1';
const programMaxBytes = 256 * 1024;

/// Faixa de repetições (`"8-10"`) ou valor único (`"60"`, min = max).
class RepRange {
  const RepRange(this.min, this.max);
  final int min;
  final int max;

  static RepRange? tryParse(String s) {
    final m = RegExp(r'^(\d{1,3})(?:-(\d{1,3}))?$').firstMatch(s.trim());
    if (m == null) return null;
    final a = int.parse(m.group(1)!);
    final b = m.group(2) == null ? a : int.parse(m.group(2)!);
    if (a < 1 || a > b) return null;
    return RepRange(a, b);
  }

  @override
  String toString() => min == max ? '$min' : '$min-$max';
}

/// RIR alvo de uma semana: `"2"` ou faixa `"1-2"` (valores de 0 a 4).
class RirTarget {
  const RirTarget(this.min, this.max);
  final int min;
  final int max;

  static RirTarget? tryParse(String s) {
    final m = RegExp(r'^([0-4])(?:-([0-4]))?$').firstMatch(s.trim());
    if (m == null) return null;
    final a = int.parse(m.group(1)!);
    final b = m.group(2) == null ? a : int.parse(m.group(2)!);
    if (a > b) return null;
    return RirTarget(a, b);
  }

  @override
  String toString() => min == max ? '$min' : '$min-$max';
}

class ProgramBlock {
  const ProgramBlock({required this.id, required this.weeks, this.focus});
  final int id;
  final List<int> weeks;
  final String? focus;
}

class Deload {
  const Deload({
    required this.weeks,
    required this.setsFactor,
    required this.loadFactor,
    required this.rir,
  });
  final List<int> weeks;
  final double setsFactor;
  final double loadFactor;
  final String rir;
}

class Reassessment {
  const Reassessment({
    required this.week,
    required this.topSetReps,
    required this.rir,
    required this.estimated1RMFactor,
    this.exercises = const [],
    this.withDeload = false,
  });
  final int week;
  final int topSetReps;
  final int rir;
  final double estimated1RMFactor;

  /// Exercícios reavaliados (nomes como em `sessions`). Vazio = nenhum.
  final List<String> exercises;

  /// Semana também de deload: a série pesada é a única fora do deload.
  final bool withDeload;
}

class Prescription {
  const Prescription({
    required this.block,
    required this.sets,
    required this.reps,
    required this.rir,
  });
  final int block;
  final int sets;
  final RepRange reps;

  /// Um item por semana ativa (sem contar as de deload) do bloco, em ordem.
  final List<RirTarget> rir;
}

class ProgramExercise {
  const ProgramExercise({
    required this.exercise,
    required this.prescriptions,
    this.tempo,
    this.restSeconds,
    this.unilateral = false,
    this.repsUnit,
  });
  final String exercise;
  final String? tempo;
  final int? restSeconds;
  final bool unilateral;
  final String? repsUnit;
  final List<Prescription> prescriptions;

  Prescription? forBlock(int block) {
    for (final p in prescriptions) {
      if (p.block == block) return p;
    }
    return null;
  }
}

class ProgramSession {
  const ProgramSession({
    required this.name,
    required this.weekday,
    required this.exercises,
  });
  final String name;
  final int weekday;
  final List<ProgramExercise> exercises;
}

class Program {
  const Program({
    required this.name,
    required this.weeks,
    required this.blocks,
    required this.sessions,
    this.deload,
    this.calibrationWeek,
    this.reassessment,
    this.earlyDeloadTriggers = const [],
  });
  final String name;
  final int weeks;
  final List<ProgramBlock> blocks;
  final Deload? deload;
  final int? calibrationWeek;
  final Reassessment? reassessment;
  final List<String> earlyDeloadTriggers;
  final List<ProgramSession> sessions;

  int get exerciseCount => sessions.fold(0, (n, s) => n + s.exercises.length);

  ProgramBlock? blockOfWeek(int week) {
    for (final b in blocks) {
      if (b.weeks.contains(week)) return b;
    }
    return null;
  }

  bool isDeloadWeek(int week) => deload?.weeks.contains(week) ?? false;
}

/// Resultado da leitura: ou o programa, ou a lista de erros legíveis (nada é gravado).
class ProgramParseResult {
  const ProgramParseResult.ok(Program this.program) : errors = const [];
  const ProgramParseResult.failed(this.errors) : program = null;
  final Program? program;
  final List<String> errors;
  bool get isOk => program != null;
}

ProgramParseResult parseProgram(String text) {
  if (utf8.encode(text).length > programMaxBytes) {
    return const ProgramParseResult.failed([
      'O arquivo passa de 256 KB, o limite do formato.',
    ]);
  }
  final Object? raw;
  try {
    raw = jsonDecode(text);
  } on FormatException catch (e) {
    return ProgramParseResult.failed([
      'O arquivo não é um JSON válido: ${e.message}.',
    ]);
  }
  if (raw is! Map<String, dynamic>) {
    return const ProgramParseResult.failed([
      'O arquivo deve ser um objeto JSON.',
    ]);
  }
  final schema = raw['schema'];
  if (schema != programSchema) {
    final shown = schema is String ? '"$schema"' : 'ausente';
    final newer = schema is String && schema.startsWith('treino-program/');
    return ProgramParseResult.failed([
      newer
          ? 'Versão do formato não suportada ($shown). Este app entende só "$programSchema"; atualize o app ou peça um arquivo nessa versão.'
          : 'Formato desconhecido (schema $shown). Esperado "$programSchema".',
    ]);
  }
  return _Reader().read(raw);
}

class _Reader {
  final errors = <String>[];

  ProgramParseResult read(Map<String, dynamic> j) {
    final name = _str(j, 'name', 'name');
    final weeks = _int(j, 'weeks', 'weeks', min: 1, max: 52);

    final blocks = <ProgramBlock>[];
    final rawBlocks = _list(j, 'blocks', 'blocks');
    for (var i = 0; i < rawBlocks.length; i++) {
      final b = rawBlocks[i];
      final at = 'blocks[$i]';
      if (b is! Map<String, dynamic>) {
        errors.add('$at: deve ser um objeto.');
        continue;
      }
      final id = _int(b, 'id', '$at.id');
      final ws = _intList(b, 'weeks', '$at.weeks');
      if (id != null && ws != null) {
        blocks.add(
          ProgramBlock(
            id: id,
            weeks: ws,
            focus: b['focus'] is String ? b['focus'] as String : null,
          ),
        );
      }
    }
    if (blocks.map((b) => b.id).toSet().length != blocks.length) {
      errors.add('blocks: há ids de bloco repetidos.');
    }
    if (weeks != null) {
      final count = <int, int>{};
      for (final b in blocks) {
        for (final w in b.weeks) {
          count[w] = (count[w] ?? 0) + 1;
        }
      }
      final missing = [
        for (var w = 1; w <= weeks; w++)
          if (!count.containsKey(w)) w,
      ];
      final dup = [
        for (final e in count.entries)
          if (e.value > 1) e.key,
      ];
      final outside = [
        for (final w in count.keys)
          if (w < 1 || w > weeks) w,
      ]..sort();
      if (missing.isNotEmpty) {
        errors.add(
          'blocks: as semanas ${missing.join(", ")} não pertencem a nenhum bloco.',
        );
      }
      if (dup.isNotEmpty) {
        errors.add(
          'blocks: as semanas ${dup.join(", ")} estão em mais de um bloco.',
        );
      }
      if (outside.isNotEmpty) {
        errors.add(
          'blocks: as semanas ${outside.join(", ")} estão fora de 1 a $weeks.',
        );
      }
    }

    Deload? deload;
    final dl = j['deload'];
    if (dl != null) {
      if (dl is! Map<String, dynamic>) {
        errors.add('deload: deve ser um objeto.');
      } else {
        final ws = _intList(dl, 'weeks', 'deload.weeks');
        final sf = _num(dl, 'setsFactor', 'deload.setsFactor', min: 0, max: 1);
        final lf = _num(dl, 'loadFactor', 'deload.loadFactor', min: 0, max: 1);
        final rir = dl['rir'] is String ? dl['rir'] as String : '4+';
        if (ws != null && sf != null && lf != null) {
          for (final w in ws) {
            if (!blocks.any((b) => b.weeks.contains(w))) {
              errors.add(
                'deload.weeks: a semana $w não pertence a nenhum bloco.',
              );
            }
          }
          deload = Deload(weeks: ws, setsFactor: sf, loadFactor: lf, rir: rir);
        }
      }
    }
    final deloadWeeks = deload?.weeks.toSet() ?? <int>{};

    int? calibration;
    if (j['calibrationWeek'] != null) {
      calibration = _int(
        j,
        'calibrationWeek',
        'calibrationWeek',
        min: 1,
        max: weeks ?? 52,
      );
    }

    Reassessment? reassessment;
    final ra = j['reassessment'];
    if (ra != null) {
      if (ra is! Map<String, dynamic>) {
        errors.add('reassessment: deve ser um objeto.');
      } else {
        final w = _int(
          ra,
          'week',
          'reassessment.week',
          min: 1,
          max: weeks ?? 52,
        );
        final reps = _int(
          ra,
          'topSetReps',
          'reassessment.topSetReps',
          min: 1,
          max: 30,
        );
        final rir = _int(ra, 'rir', 'reassessment.rir', min: 0, max: 4);
        final f = _num(
          ra,
          'estimated1RMFactor',
          'reassessment.estimated1RMFactor',
          min: 1,
          max: 3,
        );
        final ex = ra['exercises'] is List
            ? [
                for (final e in ra['exercises'] as List)
                  if (e is String) e,
              ]
            : <String>[];
        if (w != null && reps != null && rir != null && f != null) {
          reassessment = Reassessment(
            week: w,
            topSetReps: reps,
            rir: rir,
            estimated1RMFactor: f,
            exercises: ex,
            withDeload: ra['withDeload'] == true,
          );
        }
      }
    }

    // RIR: um item por semana ativa (fora do deload) de cada bloco.
    final activeWeeks = <int, int>{
      for (final b in blocks)
        b.id: b.weeks.where((w) => !deloadWeeks.contains(w)).length,
    };

    final sessions = <ProgramSession>[];
    final rawSessions = _list(j, 'sessions', 'sessions');
    if (rawSessions.isEmpty && !errors.any((e) => e.startsWith('sessions'))) {
      errors.add('sessions: o programa precisa de ao menos uma sessão.');
    }
    final exerciseNames = <String>{};
    for (var si = 0; si < rawSessions.length; si++) {
      final s = rawSessions[si];
      final at = 'sessions[$si]';
      if (s is! Map<String, dynamic>) {
        errors.add('$at: deve ser um objeto.');
        continue;
      }
      final sname = _str(s, 'name', '$at.name');
      final wd = _int(s, 'weekday', '$at.weekday', min: 1, max: 7);
      final exs = <ProgramExercise>[];
      final rawEx = _list(s, 'exercises', '$at.exercises');
      for (var ei = 0; ei < rawEx.length; ei++) {
        final e = rawEx[ei];
        final eat = '$at.exercises[$ei]';
        if (e is! Map<String, dynamic>) {
          errors.add('$eat: deve ser um objeto.');
          continue;
        }
        final ex = _readExercise(e, eat, blocks, activeWeeks);
        if (ex != null) {
          exs.add(ex);
          exerciseNames.add(ex.exercise);
        }
      }
      if (sname != null && wd != null) {
        sessions.add(ProgramSession(name: sname, weekday: wd, exercises: exs));
      }
    }

    if (reassessment != null) {
      for (final n in reassessment.exercises) {
        if (!exerciseNames.contains(n)) {
          errors.add(
            'reassessment.exercises: "$n" não existe em nenhuma sessão.',
          );
        }
      }
    }

    final triggers = j['earlyDeloadTriggers'] is List
        ? [
            for (final t in j['earlyDeloadTriggers'] as List)
              if (t is String) t,
          ]
        : <String>[];

    if (errors.isNotEmpty || name == null || weeks == null) {
      return ProgramParseResult.failed(List.unmodifiable(errors));
    }
    return ProgramParseResult.ok(
      Program(
        name: name,
        weeks: weeks,
        blocks: blocks,
        deload: deload,
        calibrationWeek: calibration,
        reassessment: reassessment,
        earlyDeloadTriggers: triggers,
        sessions: sessions,
      ),
    );
  }

  ProgramExercise? _readExercise(
    Map<String, dynamic> e,
    String at,
    List<ProgramBlock> blocks,
    Map<int, int> activeWeeks,
  ) {
    final name = _str(e, 'exercise', '$at.exercise');
    final label = name ?? at;
    String? tempo;
    if (e['tempo'] != null) {
      final t = e['tempo'];
      if (t is String && RegExp(r'^[0-9X]-[0-9]-[0-9X]-[0-9]$').hasMatch(t)) {
        tempo = t;
      } else {
        errors.add('$label: tempo "$t" inválido (esperado como 3-1-X-0).');
      }
    }
    int? rest;
    if (e['restSeconds'] != null) {
      rest = _int(e, 'restSeconds', '$label.restSeconds', min: 10, max: 600);
    }
    final unit = e['repsUnit'];
    if (unit != null && unit != 's') {
      errors.add('$label: repsUnit só aceita "s".');
    }
    final prescriptions = <Prescription>[];
    final raw = _list(e, 'prescription', '$label.prescription');
    for (var i = 0; i < raw.length; i++) {
      final p = raw[i];
      final pat = '$label.prescription[$i]';
      if (p is! Map<String, dynamic>) {
        errors.add('$pat: deve ser um objeto.');
        continue;
      }
      final block = _int(p, 'block', '$pat.block');
      final sets = _int(p, 'sets', '$pat.sets', min: 1, max: 10);
      final repsText = p['reps'];
      final reps = repsText is String ? RepRange.tryParse(repsText) : null;
      if (reps == null) {
        errors.add(
          '$pat.reps: faixa inválida ("$repsText"); use "8-10" ou "60", com mínimo ≤ máximo.',
        );
      }
      final rirList = <RirTarget>[];
      final rawRir = _list(p, 'rir', '$pat.rir');
      var rirOk = true;
      for (final r in rawRir) {
        final t = r is String ? RirTarget.tryParse(r) : null;
        if (t == null) {
          errors.add(
            '$pat.rir: valor "$r" inválido (use 0 a 4 ou faixa como "1-2").',
          );
          rirOk = false;
        } else {
          rirList.add(t);
        }
      }
      if (block != null) {
        if (!blocks.any((b) => b.id == block)) {
          errors.add('$pat.block: o bloco $block não existe.');
        } else if (rirOk && rirList.length != activeWeeks[block]) {
          errors.add(
            '$pat.rir: tem ${rirList.length} item(ns), mas o bloco $block tem ${activeWeeks[block]} semana(s) ativa(s).',
          );
        }
      }
      if (block != null && sets != null && reps != null && rirOk) {
        prescriptions.add(
          Prescription(block: block, sets: sets, reps: reps, rir: rirList),
        );
      }
    }
    for (final b in blocks) {
      if (!prescriptions.any((p) => p.block == b.id) &&
          !errors.any((x) => x.startsWith(label))) {
        errors.add('$label: falta prescrição para o bloco ${b.id}.');
      }
    }
    if (name == null) return null;
    return ProgramExercise(
      exercise: name,
      tempo: tempo,
      restSeconds: rest,
      unilateral: e['unilateral'] == true,
      repsUnit: unit == 's' ? 's' : null,
      prescriptions: prescriptions,
    );
  }

  String? _str(Map<String, dynamic> m, String k, String at) {
    final v = m[k];
    if (v is String && v.trim().isNotEmpty) return v.trim();
    errors.add('$at: texto obrigatório ausente.');
    return null;
  }

  int? _int(Map<String, dynamic> m, String k, String at, {int? min, int? max}) {
    final v = m[k];
    if (v is! int) {
      errors.add('$at: número inteiro obrigatório.');
      return null;
    }
    if ((min != null && v < min) || (max != null && v > max)) {
      errors.add('$at: $v fora do intervalo ${min ?? ''}–${max ?? ''}.');
      return null;
    }
    return v;
  }

  double? _num(
    Map<String, dynamic> m,
    String k,
    String at, {
    double? min,
    double? max,
  }) {
    final v = m[k];
    if (v is! num) {
      errors.add('$at: número obrigatório.');
      return null;
    }
    if ((min != null && v < min) || (max != null && v > max)) {
      errors.add('$at: $v fora do intervalo $min–$max.');
      return null;
    }
    return v.toDouble();
  }

  List<dynamic> _list(Map<String, dynamic> m, String k, String at) {
    final v = m[k];
    if (v is List) return v;
    errors.add('$at: lista obrigatória.');
    return const [];
  }

  List<int>? _intList(Map<String, dynamic> m, String k, String at) {
    final v = m[k];
    if (v is List && v.every((x) => x is int)) return List<int>.from(v);
    errors.add('$at: lista de números inteiros obrigatória.');
    return null;
  }
}
