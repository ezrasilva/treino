import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/db/app_database.dart';
import '../../../data/health/health_logic.dart';
import '../../../data/health/health_models.dart';
import '../../../data/providers.dart';

class HealthState {
  const HealthState({
    this.status,
    this.syncing = false,
    this.lastSyncAt,
    this.failures = 0,
  });

  /// Null enquanto ainda não foi verificado.
  final HealthStatus? status;
  final bool syncing;
  final DateTime? lastSyncAt;
  final int failures;
}

/// Estado da integração com o Health Connect e sincronização.
/// Sem permissão ou sem Health Connect o app funciona normalmente; só não há dados de saúde.
class HealthController extends Notifier<HealthState> {
  @override
  HealthState build() {
    // Sincroniza ao abrir o app, sem ação manual.
    Future.microtask(refresh);
    return const HealthState(syncing: true);
  }

  Future<void> refresh() async {
    state = HealthState(
      status: state.status,
      syncing: true,
      lastSyncAt: state.lastSyncAt,
      failures: state.failures,
    );
    try {
      final r = await ref.read(healthSyncProvider).syncRecent();
      state = HealthState(
        status: r.status,
        lastSyncAt: r.synced ? ref.read(clockProvider)() : state.lastSyncAt,
        failures: r.failures,
      );
    } catch (_) {
      state = HealthState(
        status: HealthStatus.unavailable,
        lastSyncAt: state.lastSyncAt,
      );
    }
  }

  /// Pede a permissão de leitura ao Health Connect e sincroniza.
  Future<void> connect() async {
    try {
      await ref.read(healthSourceProvider).requestPermissions();
    } catch (_) {
      // Pedido recusado ou interrompido: o status abaixo mostra o que falta.
    }
    await refresh();
  }
}

final healthControllerProvider =
    NotifierProvider<HealthController, HealthState>(HealthController.new);

/// Resumo de saúde do dia atual (o sono é o da noite que terminou hoje).
final healthTodayProvider = StreamProvider<DailyHealthRow?>((ref) async* {
  final day = await ref.watch(todayProvider.future);
  yield* ref.watch(healthRepoProvider).watchDay(day);
});

const healthHistoryDays = 30;

/// Últimos 30 dias de saúde, do mais antigo ao mais novo.
final healthHistoryProvider = StreamProvider<List<DailyHealthRow>>((
  ref,
) async* {
  final day = await ref.watch(todayProvider.future);
  final days = lastDays(day, healthHistoryDays);
  yield* ref.watch(healthRepoProvider).watchRange(days.first, days.last);
});

/// Dias de treino dos últimos 30 dias com o sono da manhã de cada um, lado a lado.
final sleepTrainingProvider = StreamProvider<List<SleepTrainingRow>>((
  ref,
) async* {
  final day = await ref.watch(todayProvider.future);
  final days = lastDays(day, healthHistoryDays);
  final health = ref.watch(healthHistoryProvider).value ?? const [];
  yield* ref
      .watch(setLogRepoProvider)
      .watchRange(days.first, days.last)
      .map((sets) => sleepVsTraining(health: health, sets: sets));
});
