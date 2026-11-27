package com.esdras.treino

import android.util.Log
import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.WearableListenerService
import org.json.JSONObject

/**
 * Recebe as séries do relógio. Roda mesmo com o app fechado: só guarda na caixa de entrada
 * durável (idempotente por uuid) e avisa o Dart se ele estiver aberto. A confirmação ao
 * relógio sai depois que o Dart grava no banco.
 */
class WearListener : WearableListenerService() {
    override fun onMessageReceived(event: MessageEvent) {
        if (event.path != WearBridge.PATH_SET_LOGGED) return
        val json = String(event.data, Charsets.UTF_8)
        val uuid = try {
            JSONObject(json).getString("uuid")
        } catch (e: Exception) {
            Log.w(WearBridge.TAG, "mensagem do relógio ignorada (sem uuid): $e")
            return
        }
        val isNew = WearInbox(applicationContext).use { it.add(uuid, json) }
        Log.i(WearBridge.TAG, "série do relógio ${if (isNew) "recebida" else "repetida"}: $uuid")
        WearBridge.notifyInboxChanged()
    }
}
