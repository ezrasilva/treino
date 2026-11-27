import '../../core/dates.dart';
import '../repo/health_repo.dart';
import 'health_logic.dart';
import 'health_models.dart';

/// Resultado de uma sincronização.
class SyncResult {
  const SyncResult({required this.status, this.days = 0, this.failures = 0});

  final HealthStatus status;

  /// Dias lidos e gravados com sucesso.
  final int days;

  /// Dias que falharam (limite de uso do Health Connect, erro de leitura...).
  final int failures;

  bool get synced => status == HealthStatus.ready;
}

/// Traz do Health Connect os últimos dias e guarda no banco local.
/// Sem permissão ou sem Health Connect, não faz nada e devolve o motivo.
class HealthSync {
  HealthSync(this._source, this._repo, this._now);

  final HealthSource _source;
  final HealthRepo _repo;
  final DateTime Function() _now;

  Future<SyncResult> syncRecent({int days = 14}) async {
    final status = await _source.status();
    if (status != HealthStatus.ready) return SyncResult(status: status);

    var ok = 0;
    var failed = 0;
    for (final day in lastDays(dayKey(_now()), days)) {
      try {
        await _repo.upsert(await _source.readDay(day));
        ok++;
      } catch (_) {
        // Um dia com erro não impede os outros; será lido de novo na próxima vez.
        failed++;
      }
    }
    return SyncResult(status: status, days: ok, failures: failed);
  }
}
