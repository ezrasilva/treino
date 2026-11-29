// Casamento de nomes de exercício do programa com a biblioteca do app.
//
// Só o casamento EXATO (sem diferenciar maiúsculas e acentos) e as escolhas já confirmadas
// pelo usuário (aliases) resolvem sozinhos. O resto vira sugestão: o usuário decide.
// Nada é associado nem criado em silêncio.

const _accents = {
  'á': 'a',
  'à': 'a',
  'â': 'a',
  'ã': 'a',
  'ä': 'a',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'í': 'i',
  'ì': 'i',
  'î': 'i',
  'ï': 'i',
  'ó': 'o',
  'ò': 'o',
  'ô': 'o',
  'õ': 'o',
  'ö': 'o',
  'ú': 'u',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
  'ç': 'c',
  'ñ': 'n',
};

/// Minúsculas, sem acento, só letras e números separados por um espaço.
String normalizeName(String s) {
  final b = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    final ch = String.fromCharCode(r);
    b.write(_accents[ch] ?? ch);
  }
  return b.toString().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}

const _stop = {
  'de',
  'da',
  'do',
  'das',
  'dos',
  'com',
  'na',
  'no',
  'em',
  'ou',
  'e',
  'a',
  'o',
  'para',
  'por',
};

Set<String> _tokens(String s) => {
  for (final t in normalizeName(s).split(' '))
    if (t.isNotEmpty && !_stop.contains(t))
      t.length > 3 && t.endsWith('s') ? t.substring(0, t.length - 1) : t,
};

/// Similaridade 0 a 1 entre dois nomes (coeficiente de Dice sobre as palavras).
double nameSimilarity(String a, String b) {
  final x = _tokens(a), y = _tokens(b);
  if (x.isEmpty || y.isEmpty) return 0;
  final common = x.intersection(y).length;
  return 2 * common / (x.length + y.length);
}

class LibraryExercise {
  const LibraryExercise(this.id, this.name);
  final int id;
  final String name;
}

enum MatchKind { exact, remembered, unresolved }

class ExerciseMatch {
  const ExerciseMatch(
    this.programName,
    this.kind,
    this.exerciseId,
    this.candidates,
  );
  final String programName;
  final MatchKind kind;

  /// Preenchido quando [kind] não é [MatchKind.unresolved].
  final int? exerciseId;

  /// Sugestões (mais parecidas primeiro) para o usuário confirmar; nunca aplicadas sozinhas.
  final List<LibraryExercise> candidates;
}

/// [aliases]: nome normalizado → id, das escolhas que o usuário já confirmou.
List<ExerciseMatch> matchExercises(
  List<String> programNames,
  List<LibraryExercise> library,
  Map<String, int> aliases, {
  int maxCandidates = 3,
  double minScore = 0.4,
}) {
  final byNorm = <String, LibraryExercise>{};
  for (final e in library) {
    byNorm.putIfAbsent(normalizeName(e.name), () => e);
  }
  final ids = {for (final e in library) e.id};
  final out = <ExerciseMatch>[];
  for (final name in programNames) {
    final n = normalizeName(name);
    final exact = byNorm[n];
    if (exact != null) {
      out.add(ExerciseMatch(name, MatchKind.exact, exact.id, const []));
      continue;
    }
    final remembered = aliases[n];
    if (remembered != null && ids.contains(remembered)) {
      out.add(ExerciseMatch(name, MatchKind.remembered, remembered, const []));
      continue;
    }
    final scored =
        [for (final e in library) (e, nameSimilarity(name, e.name))]
            .where((p) => p.$2 >= minScore)
            .toList()
          ..sort((a, b) {
            final c = b.$2.compareTo(a.$2);
            return c != 0 ? c : a.$1.name.length.compareTo(b.$1.name.length);
          });
    out.add(
      ExerciseMatch(name, MatchKind.unresolved, null, [
        for (final p in scored.take(maxCandidates)) p.$1,
      ]),
    );
  }
  return out;
}
