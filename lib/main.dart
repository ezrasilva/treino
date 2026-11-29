import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/secret_store.dart';
import 'features/insights/controller/insights_controller.dart';
import 'features/server/controller/server_controller.dart';
import 'features/settings/controller/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final store = SecureSecretStore();
  final aiKey = await migrateAiKey(prefs, store);
  String serverToken;
  try {
    serverToken = await store.read(serverTokenName) ?? '';
  } catch (_) {
    serverToken = '';
  }
  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        secretStoreProvider.overrideWithValue(store),
        initialAiKeyProvider.overrideWithValue(aiKey),
        initialServerTokenProvider.overrideWithValue(serverToken),
      ],
      child: const TreinoApp(),
    ),
  );
}
