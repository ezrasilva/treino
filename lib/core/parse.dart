/// Converte texto digitado (aceita vírgula decimal) em número. Retorna null se inválido.
double? parseDecimal(String text) =>
    double.tryParse(text.trim().replaceAll(',', '.'));

/// Mostra o número sem casas decimais quando for inteiro (80.0 -> "80", 82.5 -> "82,5").
String formatNumber(double v) {
  final s = v == v.roundToDouble()
      ? v.toStringAsFixed(0)
      : v.toStringAsFixed(1);
  return s.replaceAll('.', ',');
}
