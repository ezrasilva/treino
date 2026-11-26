import '../../data/db/app_database.dart';

/// Valores calculados para uma porção em gramas.
class PortionValues {
  const PortionValues({required this.kcal, required this.proteinG});

  /// Calorias arredondadas para inteiro (as refeições guardam kcal inteiras).
  final int kcal;

  /// Proteína arredondada a 1 casa decimal.
  final double proteinG;
}

/// kcal e proteína de [grams] gramas de um alimento com valores por 100 g.
/// Só multiplica os valores da fonte; não estima nada.
PortionValues portionFor({
  required double kcal100g,
  required double protein100g,
  required double grams,
}) {
  final factor = grams / 100;
  return PortionValues(
    kcal: (kcal100g * factor).round(),
    proteinG: (protein100g * factor * 10).round() / 10,
  );
}

/// Nome da refeição criada a partir de um alimento e uma porção ("YoPro (250 ml)").
String mealNameFor(String foodName, double amount, {String unit = 'g'}) {
  final q = amount == amount.roundToDouble()
      ? amount.toStringAsFixed(0)
      : amount.toStringAsFixed(1).replaceAll('.', ',');
  return '$foodName ($q $unit)';
}

/// Unidade de exibição do alimento ('g' quando ainda não informada).
String unitOf(Food f) => f.unit ?? 'g';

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

/// Minúsculas e sem acentos, para busca ("feijao" acha "Feijão").
String normalizeForSearch(String s) {
  final lower = s.toLowerCase();
  final b = StringBuffer();
  for (final ch in lower.split('')) {
    b.write(_accents[ch] ?? ch);
  }
  return b.toString();
}

/// Filtra e ordena alimentos pela busca: todos os termos precisam aparecer
/// (sem acento, sem diferenciar maiúsculas). Quem começa com o 1º termo vem antes;
/// depois, nomes mais curtos; depois, ordem alfabética.
List<Food> searchFoods(List<Food> all, String query, {int limit = 60}) {
  final terms = normalizeForSearch(query)
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .toList();
  if (terms.isEmpty) return const [];

  final scored = <(Food, String)>[];
  for (final f in all) {
    final n = normalizeForSearch('${f.name} ${f.brand ?? ''}');
    if (terms.every(n.contains)) scored.add((f, normalizeForSearch(f.name)));
  }
  scored.sort((a, b) {
    final aStart = a.$2.startsWith(terms.first) ? 0 : 1;
    final bStart = b.$2.startsWith(terms.first) ? 0 : 1;
    if (aStart != bStart) return aStart - bStart;
    if (a.$1.name.length != b.$1.name.length) {
      return a.$1.name.length - b.$1.name.length;
    }
    return a.$2.compareTo(b.$2);
  });
  return [for (final s in scored.take(limit)) s.$1];
}

/// Rótulo da fonte para mostrar na interface.
String sourceLabel(Food f) => switch (f.source) {
  'taco' => 'TACO',
  'off' => 'Open Food Facts',
  _ => 'Meu alimento',
};
