package com.esdras.treino.wear

import android.util.Log
import com.esdras.treino.wear.data.QueueStore
import com.esdras.treino.wear.sync.PlanStore
import com.esdras.treino.wear.sync.Protocol
import com.esdras.treino.wear.sync.SyncCoordinator
import com.esdras.treino.wear.sync.SyncSignal
import com.esdras.treino.wear.sync.WearableTransport
import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.Node
import com.google.android.gms.wearable.WearableListenerService

/**
 * Recebe do celular, mesmo com o app fechado: confirmações das séries (tiram da fila) e o
 * plano de treino. Quando o celular volta ao alcance, reenvia o que estiver pendente.
 */
class WatchListener : WearableListenerService() {

    private fun coordinator() = SyncCoordinator(QueueStore(applicationContext), WearableTransport(applicationContext))

    override fun onMessageReceived(event: MessageEvent) {
        if (event.path != Protocol.PATH_ACK) return
        val n = coordinator().onAck(event.data)
        Log.i(TAG, "ack do celular: $n série(s) confirmadas")
        SyncSignal.bump()
    }

    override fun onDataChanged(events: DataEventBuffer) {
        for (e in events) {
            if (e.type != DataEvent.TYPE_CHANGED || e.dataItem.uri.path != Protocol.PATH_PLANS) continue
            val json = DataMapItem.fromDataItem(e.dataItem).dataMap.getString("json") ?: continue
            try {
                PlanStore(applicationContext).save(json)
                Log.i(TAG, "plano recebido do celular (${json.length} bytes)")
                SyncSignal.bump()
            } catch (ex: Exception) {
                Log.w(TAG, "plano recebido é inválido e foi ignorado: $ex")
            }
        }
    }

    override fun onPeerConnected(peer: Node) {
        // Celular voltou ao alcance: entrega o que ficou pendente (reenvio é seguro).
        val r = coordinator().flush()
        Log.i(TAG, "celular conectado (${peer.displayName}): reenviadas ${r.attempted} mensagem(ns)")
    }

    private companion object { const val TAG = "TREINO_SYNC" }
}
