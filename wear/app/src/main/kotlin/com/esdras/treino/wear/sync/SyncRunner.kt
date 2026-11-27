package com.esdras.treino.wear.sync

import android.content.Context
import android.net.Uri
import android.util.Log
import com.google.android.gms.tasks.Tasks
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.PutDataRequest
import com.google.android.gms.wearable.Wearable
import com.esdras.treino.wear.data.QueueStore
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/** Dispara o envio da fila em segundo plano (o Data Layer bloqueia, então nunca na thread principal). */
object SyncRunner {
    private val executor = Executors.newSingleThreadExecutor()

    fun flushAsync(context: Context) {
        val app = context.applicationContext
        executor.execute {
            try {
                SyncCoordinator(QueueStore(app), WearableTransport(app)).flush()
            } catch (e: Exception) {
                android.util.Log.w("TREINO_SYNC", "falha ao enviar a fila: $e")
            }
        }
    }

    /**
     * Busca o plano que o celular já publicou, direto do Data Layer. Cobre o caso em que o
     * aviso de "plano novo" se perdeu (app limpo, reinstalado ou fechado na hora do envio).
     */
    fun pullPlansAsync(context: Context) {
        val app = context.applicationContext
        executor.execute {
            try {
                val uri = Uri.Builder().scheme(PutDataRequest.WEAR_URI_SCHEME).path(Protocol.PATH_PLANS).build()
                val buffer = Tasks.await(Wearable.getDataClient(app).getDataItems(uri), 5, TimeUnit.SECONDS)
                try {
                    // Vários nós podem ter publicado: vale o mais recente.
                    val newest = buffer.maxByOrNull { DataMapItem.fromDataItem(it).dataMap.getLong("ts") }
                    val json = newest?.let { DataMapItem.fromDataItem(it).dataMap.getString("json") }
                    if (json != null) {
                        PlanStore(app).save(json)
                        Log.i("TREINO_SYNC", "plano lido do Data Layer (${json.length} bytes)")
                        SyncSignal.bump()
                    }
                } finally {
                    buffer.release()
                }
            } catch (e: Exception) {
                Log.w("TREINO_SYNC", "plano não lido do Data Layer: $e")
            }
        }
    }
}
