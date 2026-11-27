import 'package:treino/data/health/health_models.dart';
import 'package:treino/features/health/controller/health_controller.dart';

/// Controller de saúde falso para testes de widget: estado fixo, sem sincronizar
/// e sem tocar no banco nem no Health Connect.
class FakeHealthController extends HealthController {
  FakeHealthController(this._status);

  final HealthStatus? _status;

  @override
  HealthState build() => HealthState(status: _status);
}
