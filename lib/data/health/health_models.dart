/// Estado da integração com o Health Connect.
enum HealthStatus {
  /// Este aparelho não oferece o Health Connect (Android antigo, perfil de trabalho...).
  unavailable,

  /// Health Connect precisa ser instalado ou atualizado (Android 13 ou anterior).
  needsInstall,

  /// Disponível, mas o app ainda não tem permissão de leitura.
  noPermission,

  /// Pronto para ler.
  ready,
}

/// Resumo de um dia lido do Health Connect. Nulo = sem dado.
class DayHealth {
  const DayHealth({
    required this.date,
    this.steps,
    this.sleepMinutes,
    this.avgHr,
  });

  /// `yyyy-MM-dd`. O sono é o da noite que terminou nesta manhã.
  final String date;
  final int? steps;
  final int? sleepMinutes;
  final double? avgHr;

  bool get isEmpty => steps == null && sleepMinutes == null && avgHr == null;
}

/// Fonte de dados de saúde (somente leitura). A implementação real usa o
/// Health Connect; os testes usam uma falsa.
abstract class HealthSource {
  Future<HealthStatus> status();

  /// Abre a tela de permissão do sistema. Devolve true se tudo foi concedido.
  Future<bool> requestPermissions();

  /// Lê o resumo de [day] (`yyyy-MM-dd`).
  Future<DayHealth> readDay(String day);
}
