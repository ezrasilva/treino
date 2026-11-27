package com.esdras.treino.wear.sync

import android.content.Context
import com.esdras.treino.wear.data.QueueStore
import java.util.concurrent.Executors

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
}
