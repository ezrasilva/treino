package com.esdras.treino

import android.content.Intent
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// O pacote `health` precisa de uma ComponentActivity para abrir a tela de permissão
// do Health Connect; com FlutterActivity o pedido é ignorado em silêncio
// ("Permission launcher not found").
class MainActivity : FlutterFragmentActivity() {
    // Texto compartilhado que o Dart ainda não pegou (abertura a frio ou antes do canal existir).
    private var pendingShared: String? = null
    private var shareChannel: MethodChannel? = null

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        pendingShared = ShareIntake.textFrom(intent, contentResolver)
    }

    // O app já estava aberto (singleTop): entrega o novo compartilhamento ao Dart.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val text = ShareIntake.textFrom(intent, contentResolver) ?: return
        val ch = shareChannel
        if (ch != null) ch.invokeMethod("shared", text) else pendingShared = text
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        shareChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "treino/share").also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    // Entrega uma única vez o que chegou antes de o Dart perguntar.
                    "initial" -> { result.success(pendingShared); pendingShared = null }
                    else -> result.notImplemented()
                }
            }
        }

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
        shareChannel = null
        WearBridge.channel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
