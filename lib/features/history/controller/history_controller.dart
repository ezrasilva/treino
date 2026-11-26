import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/db/app_database.dart';
import '../../../data/providers.dart';
import '../../../data/repo/set_log_repo.dart';

/// Pesos registrados em ordem cronológica (um por dia).
final weightHistoryProvider = StreamProvider<List<WeightEntry>>(
  (ref) => ref.watch(weightRepoProvider).watchHistory(),
);

/// Maior carga de cada exercício.
final maxLoadsProvider = StreamProvider<List<MaxLoad>>(
  (ref) => ref.watch(setLogRepoProvider).watchMaxLoads(),
);
