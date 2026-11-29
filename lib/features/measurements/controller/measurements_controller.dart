import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/dates.dart';
import '../../../data/db/app_database.dart';
import '../../../data/providers.dart';
import '../../../data/repo/measurement_repo.dart';
import '../../workout/controller/program_controller.dart';

final measurementsProvider = StreamProvider<List<BodyMeasurement>>(
  (ref) => ref.watch(measurementRepoProvider).watchAll(),
);

/// Lembrete a cada 2 semanas, só enquanto há um programa em andamento
/// (sem programa o app não cobra medidas).
final measurementReminderProvider = Provider<bool>((ref) {
  final view = ref.watch(programViewProvider);
  final all = ref.watch(measurementsProvider).value;
  final day = ref.watch(todayProvider).value;
  if (view == null || !view.running || all == null || day == null) return false;
  return measurementDue(all, DateTime.parse(day));
});

class MeasurementActions {
  MeasurementActions(this._ref);
  final Ref _ref;

  Future<void> add(String site, String side, String state, double cm) {
    final day = dayKey(_ref.read(clockProvider)());
    return _ref
        .read(measurementRepoProvider)
        .add(date: day, site: site, side: side, state: state, cm: cm);
  }

  Future<void> delete(int id) => _ref.read(measurementRepoProvider).delete(id);
}

final measurementActionsProvider = Provider<MeasurementActions>(
  MeasurementActions.new,
);
