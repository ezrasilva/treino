package com.esdras.treino.wear.sync

/** Caminhos do protocolo com o celular (os mesmos de `WearBridge.kt` no app do celular). */
object Protocol {
    const val PATH_SET_LOGGED = "/treino/set-logged"
    const val PATH_ACK = "/treino/ack"
    const val PATH_PLANS = "/treino/plans"
}
