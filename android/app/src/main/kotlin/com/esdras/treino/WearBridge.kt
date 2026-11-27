package com.esdras.treino

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

/**
 * Ponte entre o Data Layer (relógio) e o Dart. Caminhos do protocolo:
 *  - relógio -> celular: mensagem `/treino/set-logged` (JSON do evento `SetLogged`)
 *  - celular -> relógio: mensagem `/treino/ack` (uuids já gravados) e dado `/treino/plans`
 */
object WearBridge {
    const val TAG = "TREINO_SYNC"
    const val PATH_SET_LOGGED = "/treino/set-logged"
    const val PATH_ACK = "/treino/ack"
    const val PATH_PLANS = "/treino/plans"

    /** Canal com o Dart; só existe com o app aberto. */
    @Volatile var channel: MethodChannel? = null

    private val main = Handler(Looper.getMainLooper())

    /** Avisa o Dart (se estiver aberto) que chegou evento novo. */
    fun notifyInboxChanged() {
        main.post { channel?.invokeMethod("inboxChanged", null) }
    }

    /** Confirma ao relógio, por mensagem, que estes uuids estão gravados. */
    fun sendAck(context: Context, uuids: List<String>) {
        if (uuids.isEmpty()) return
        val payload = JSONObject().put("uuids", JSONArray(uuids)).toString().toByteArray()
        Wearable.getNodeClient(context).connectedNodes
            .addOnSuccessListener { nodes ->
                for (node in nodes) {
                    Wearable.getMessageClient(context).sendMessage(node.id, PATH_ACK, payload)
                        .addOnFailureListener { Log.w(TAG, "ack não enviado a ${node.displayName}: $it") }
                }
                Log.i(TAG, "ack de ${uuids.size} série(s) para ${nodes.size} relógio(s)")
            }
            .addOnFailureListener { Log.w(TAG, "sem nós para o ack: $it") }
    }

    /** Publica o plano como dado sincronizado: o relógio recebe agora ou quando conectar. */
    fun pushPlans(context: Context, json: String, onDone: (Boolean) -> Unit) {
        val req = PutDataMapRequest.create(PATH_PLANS).apply {
            dataMap.putString("json", json)
            // Muda a cada envio: sem isso, plano igual não é reenviado (ex.: relógio reinstalado).
            dataMap.putLong("ts", System.currentTimeMillis())
        }.asPutDataRequest().setUrgent()
        Wearable.getDataClient(context).putDataItem(req)
            .addOnSuccessListener { Log.i(TAG, "plano publicado (${json.length} bytes)"); onDone(true) }
            .addOnFailureListener { Log.w(TAG, "plano não publicado: $it"); onDone(false) }
    }
}
