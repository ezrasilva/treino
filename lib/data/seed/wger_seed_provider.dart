import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/settings/controller/theme_controller.dart'
    show sharedPreferencesProvider;
import '../providers.dart';
import 'wger_seeder.dart';

const _prefKey = 'wger_seed_version';

/// Importa a biblioteca de exercícios do wger na primeira abertura (e quando a
/// carga embutida ganhar versão nova). Funciona offline: o JSON é um asset.
final wgerSeedProvider = FutureProvider<void>((ref) async {
  final prefs = ref.read(sharedPreferencesProvider);
  final text = await rootBundle.loadString(wgerJsonAsset);
  final version =
      (jsonDecode(text) as Map<String, dynamic>)['seedVersion'] as int;
  if ((prefs.getInt(_prefKey) ?? 0) >= version) return;

  await WgerSeeder(ref.read(databaseProvider)).import(text);
  await prefs.setInt(_prefKey, version);
});
