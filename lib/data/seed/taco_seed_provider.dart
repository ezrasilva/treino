import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/settings/controller/theme_controller.dart'
    show sharedPreferencesProvider;
import '../providers.dart';
import 'taco_seeder.dart';

const _prefKey = 'taco_seed_version';

/// Importa a TACO na primeira abertura (e quando a carga embutida ganhar versão).
/// Funciona offline: o JSON é um asset.
final tacoSeedProvider = FutureProvider<void>((ref) async {
  final prefs = ref.read(sharedPreferencesProvider);
  final text = await rootBundle.loadString(tacoJsonAsset);
  final version =
      (jsonDecode(text) as Map<String, dynamic>)['seedVersion'] as int;
  if ((prefs.getInt(_prefKey) ?? 0) >= version) return;

  await TacoSeeder(ref.read(databaseProvider)).import(text);
  await prefs.setInt(_prefKey, version);
});
