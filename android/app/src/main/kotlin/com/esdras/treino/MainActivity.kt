package com.esdras.treino

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// O pacote `health` precisa de uma ComponentActivity para abrir a tela de permissão
// do Health Connect; com FlutterActivity o pedido é ignorado em silêncio
// ("Permission launcher not found").
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "treino/wear")
        WearBridge.channel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                // Eventos do relógio ainda não importados (JSON).
                "pullInbox" -> result.success(WearInbox(applicationContext).use { it.all() })

                // O Dart gravou no banco: tira da caixa e confirma ao relógio.
                "ackImported" -> {
                    val uuids = call.argument<List<String>>("uuids") ?: emptyList()
                    WearInbox(applicationContext).use { it.remove(uuids) }
                    WearBridge.sendAck(applicationContext, uuids)
                    result.success(null)
                }

                "pushPlans" -> {
                    val json = call.argument<String>("json")
                    if (json == null) result.error("args", "json ausente", null)
                    else WearBridge.pushPlans(applicationContext, json) { result.success(it) }
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        WearBridge.channel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
