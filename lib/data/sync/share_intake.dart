import 'package:flutter/services.dart';

/// Recebe texto ou `.json` compartilhado por outro app (código nativo em `ShareIntake.kt`).
/// Só entrega TEXTO; quem recebe valida (o arquivo é dado, nada é executado).
class ShareIntake {
  ShareIntake([MethodChannel? channel])
    : _channel = channel ?? const MethodChannel('treino/share');

  final MethodChannel _channel;

  /// Compartilhamento que abriu o app (uma única vez), ou nulo.
  Future<String?> initial() async {
    try {
      return await _channel.invokeMethod<String>('initial');
    } on MissingPluginException {
      return null; // testes e plataformas sem o canal
    }
  }

  /// Compartilhamentos que chegam com o app já aberto.
  void listen(void Function(String text) onText) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'shared' && call.arguments is String) {
        onText(call.arguments as String);
      }
    });
  }
}
