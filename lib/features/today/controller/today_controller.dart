import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/db/app_database.dart';
import '../../../core/dates.dart';
import '../../../data/providers.dart';

/// Último peso registrado.
final latestWeightProvider = StreamProvider<WeightEntry?>(
  (ref) => ref.watch(weightRepoProvider).watchLatest(),
);

class TodayActions {
  TodayActions(this._ref);

  final Ref _ref;

  Future<void> addWeight(double kg) async {
    final day = dayKey(_ref.read(clockProvider)());
    await _ref.read(weightRepoProvider).add(date: day, kg: kg);
  }
}

final todayActionsProvider = Provider<TodayActions>(TodayActions.new);
