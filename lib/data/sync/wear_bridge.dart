import 'package:flutter/services.dart';

/// Ponte com o código nativo (Kotlin) que conversa com o relógio pelo Data Layer.
/// A interface existe para os testes usarem uma versão falsa, sem plataforma.
abstract class WearBridge {
  /// Eventos do relógio guardados pelo serviço nativo e ainda não importados (JSON).
  Future<List<String>> pullInbox();

  /// Confirma que estes `uuid` já estão no banco: o nativo os apaga da caixa de entrada
  /// e confirma ao relógio.
  Future<void> ackImported(List<String> uuids);

  /// Publica o plano (JSON) para o relógio. Dado sincronizado: o último vale.
  Future<void> pushPlans(String json);

  /// Chamado quando chega evento novo e o app está aberto.
  void listenInboxChanged(void Function() onChanged);
}

/// Implementação real, por canal de plataforma. Se não houver o lado nativo (testes,
/// outras plataformas), as chamadas viram "nada a fazer" em vez de erro.
class PlatformWearBridge implements WearBridge {
  PlatformWearBridge() : _channel = const MethodChannel('treino/wear');

  final MethodChannel _channel;

  @override
  Future<List<String>> pullInbox() async {
    try {
      final r = await _channel.invokeListMethod<String>('pullInbox');
      return r ?? const [];
    } on MissingPluginException {
      return const [];
    }
  }

  @override
  Future<void> ackImported(List<String> uuids) async {
    if (uuids.isEmpty) return;
    try {
      await _channel.invokeMethod<void>('ackImported', {'uuids': uuids});
    } on MissingPluginException {
      // sem lado nativo
    }
  }

  @override
  Future<void> pushPlans(String json) async {
    try {
      await _channel.invokeMethod<void>('pushPlans', {'json': json});
    } on MissingPluginException {
      // sem lado nativo
    }
  }

  @override
  void listenInboxChanged(void Function() onChanged) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'inboxChanged') onChanged();
    });
  }
}
