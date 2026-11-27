import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'theme_controller.dart';

const _restKey = 'rest_default_seconds';

/// Descanso padrão entre séries (segundos) e seus limites.
const defaultRestSeconds = 90;
const minRestSeconds = 10;
const maxRestSeconds = 600;

/// Mantém o valor dentro dos limites aceitos pelo relógio.
int clampRest(int seconds) => seconds.clamp(minRestSeconds, maxRestSeconds);

/// "1:30" a partir de segundos.
String formatRest(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

/// Descanso padrão entre séries, editável e salvo no aparelho. Cada exercício do plano
/// pode ter o seu; quando não tem, vale este.
class RestController extends Notifier<int> {
  @override
  int build() {
    final saved = ref.read(sharedPreferencesProvider).getInt(_restKey);
    return clampRest(saved ?? defaultRestSeconds);
  }

  Future<void> setSeconds(int seconds) async {
    state = clampRest(seconds);
    await ref.read(sharedPreferencesProvider).setInt(_restKey, state);
  }
}

final defaultRestProvider = NotifierProvider<RestController, int>(
  RestController.new,
);
