import 'week_report.dart';

/// Sugestões geradas para um [WeekReport].
class InsightsResult {
  const InsightsResult({
    required this.text,
    required this.generatedAt,
    required this.providerId,
    required this.basis,
    this.model,
  });

  /// Texto das sugestões (sempre em português).
  final String text;
  final DateTime generatedAt;

  /// Quem gerou: 'rules' (regras locais) ou 'openai-compatible'.
  final String providerId;

  /// O modelo usado, quando houver.
  final String? model;

  /// Os números em que as sugestões se baseiam (o texto exato enviado ao provedor).
  /// Fica junto do resultado: nunca se mostra sugestão sem os números dela.
  final String basis;
}

/// Falha ao gerar, com mensagem pronta para o usuário. Não é para esconder: a tela mostra
/// o motivo e mantém o último resumo.
class InsightsException implements Exception {
  const InsightsException(this.message, {this.offline = false});

  final String message;

  /// Sem internet / servidor inalcançável.
  final bool offline;

  @override
  String toString() => message;
}

/// Gera sugestões a partir do resumo da semana. Trocar de provedor (regras, API hospedada,
/// modelo no aparelho) é escrever outra implementação desta interface, sem mexer em mais nada.
abstract class InsightsProvider {
  String get id;

  Future<InsightsResult> generate(WeekReport report);
}
