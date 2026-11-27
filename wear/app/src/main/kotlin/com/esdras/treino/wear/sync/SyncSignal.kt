package com.esdras.treino.wear.sync

import kotlinx.coroutines.flow.MutableStateFlow

/** Avisa a interface que algo mudou em segundo plano (ack recebido, plano novo). */
object SyncSignal {
    val tick = MutableStateFlow(0)
    fun bump() { tick.value = tick.value + 1 }
}
