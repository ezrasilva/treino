package com.esdras.treino.wear.sync

import android.content.Context
import android.util.Log
import com.google.android.gms.tasks.Tasks
import com.google.android.gms.wearable.Wearable
import java.util.concurrent.TimeUnit

/** Transporte real pelo Data Layer. Bloqueante: chame sempre fora da thread principal. */
class WearableTransport(private val context: Context) : Transport {
    override fun connectedNodeIds(): List<String> = try {
        Tasks.await(Wearable.getNodeClient(context).connectedNodes, 5, TimeUnit.SECONDS).map { it.id }
    } catch (e: Exception) {
        Log.w(TAG, "sem acesso aos nós: $e")
        emptyList()
    }

    override fun send(nodeId: String, path: String, payload: ByteArray): Boolean = try {
        Tasks.await(Wearable.getMessageClient(context).sendMessage(nodeId, path, payload), 5, TimeUnit.SECONDS)
        true
    } catch (e: Exception) {
        Log.w(TAG, "mensagem não enviada: $e")
        false
    }

    private companion object { const val TAG = "TREINO_SYNC" }
}
