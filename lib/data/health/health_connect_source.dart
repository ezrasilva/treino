import 'package:health/health.dart';

import 'health_logic.dart';
import 'health_models.dart';

/// Leitura do Health Connect (somente leitura: passos, sono e frequência cardíaca).
/// Os dados são lidos no aparelho e guardados só no banco local.
class HealthConnectSource implements HealthSource {
  HealthConnectSource() : _health = Health();

  final Health _health;
  bool _configured = false;

  static const _permissionTypes = [
    HealthDataType.STEPS,
    HealthDataType.SLEEP_SESSION,
    HealthDataType.HEART_RATE,
  ];
  static final _readOnly = List.filled(
    _permissionTypes.length,
    HealthDataAccess.READ,
  );

  Future<void> _ensureConfigured() async {
    if (_configured) return;
    await _health.configure();
    _configured = true;
  }

  @override
  Future<HealthStatus> status() async {
    try {
      await _ensureConfigured();
      final sdk = await _health.getHealthConnectSdkStatus();
      switch (sdk) {
        case HealthConnectSdkStatus.sdkAvailable:
          final granted = await _health.hasPermissions(
            _permissionTypes,
            permissions: _readOnly,
          );
          return granted == true
              ? HealthStatus.ready
              : HealthStatus.noPermission;
        case HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired:
          return HealthStatus.needsInstall;
        case HealthConnectSdkStatus.sdkUnavailable:
        case null:
          return HealthStatus.unavailable;
      }
    } catch (_) {
      return HealthStatus.unavailable;
    }
  }

  @override
  Future<bool> requestPermissions() async {
    await _ensureConfigured();
    return _health.requestAuthorization(
      _permissionTypes,
      permissions: _readOnly,
    );
  }

  @override
  Future<DayHealth> readDay(String day) async {
    await _ensureConfigured();
    final dw = dayWindow(day);
    final sw = sleepWindow(day);

    // Passos: total do Health Connect (respeita a lista de prioridade de apps,
    // então celular e relógio não são somados duas vezes).
    final steps = await _health.getTotalStepsInInterval(dw.start, dw.end);

    // Sono: minutos cobertos por cada tipo na janela da noite (um ponto só).
    final sleepPoints = await _health.getHealthIntervalDataFromTypes(
      startDate: sw.start,
      endDate: sw.end,
      types: const [
        HealthDataType.SLEEP_ASLEEP,
        HealthDataType.SLEEP_LIGHT,
        HealthDataType.SLEEP_DEEP,
        HealthDataType.SLEEP_REM,
        HealthDataType.SLEEP_SESSION,
      ],
      interval: sw.end.difference(sw.start).inSeconds,
    );
    num minutesOf(HealthDataType t) => sleepPoints
        .where((p) => p.type == t)
        .fold<num>(0, (sum, p) => sum + _numeric(p.value));

    // FC média do dia (média das amostras, em bpm).
    final hrPoints = await _health.getHealthIntervalDataFromTypes(
      startDate: dw.start,
      endDate: dw.end,
      types: const [HealthDataType.HEART_RATE],
      interval: dw.end.difference(dw.start).inSeconds,
    );
    final hr = hrPoints.isEmpty ? null : _numeric(hrPoints.first.value);

    return DayHealth(
      date: day,
      steps: steps > 0 ? steps : null,
      sleepMinutes: pickSleepMinutes(
        asleep: minutesOf(HealthDataType.SLEEP_ASLEEP),
        light: minutesOf(HealthDataType.SLEEP_LIGHT),
        deep: minutesOf(HealthDataType.SLEEP_DEEP),
        rem: minutesOf(HealthDataType.SLEEP_REM),
        session: minutesOf(HealthDataType.SLEEP_SESSION),
      ),
      avgHr: (hr != null && hr > 0) ? hr.toDouble() : null,
    );
  }

  num _numeric(HealthValue v) => v is NumericHealthValue ? v.numericValue : 0;
}
