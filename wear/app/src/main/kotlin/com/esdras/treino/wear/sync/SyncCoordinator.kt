package com.esdras.treino.wear.sync

import com.esdras.treino.wear.domain.SetLogged
import org.json.JSONObject

/** A fila de séries a enviar. Implementada pelo SQLite (`QueueStore`) e por fakes nos testes. */
interface EventQueue {
    fun pending(): List<SetLogged>
    fun markSent(uuids: Collection<String>)
}

/** Canal até o celular. Implementado pelo Data Layer e por fakes nos testes. */
interface Transport {
    /** Celulares conectados agora (vazio = fora de alcance). */
    fun connectedNodeIds(): List<String>

    /** Envia a mensagem. Devolve false se não foi possível entregar ao Data Layer. */
    fun send(nodeId: String, path: String, payload: ByteArray): Boolean
}

data class FlushResult(val attempted: Int, val nodes: Int) {
    val phoneOutOfReach: Boolean get() = nodes == 0
}

/**
 * Envia as séries pendentes e processa as confirmações.
 *
 * Garantia: uma série só sai da fila (`markSent`) quando o celular CONFIRMA (`/treino/ack`).
 * Enquanto isso, cada `flush` reenvia — e o celular ignora o `uuid` repetido. Por isso
 * reenviar é sempre seguro, e a perda de uma mensagem ou de um ack só atrasa a entrega.
 */
class SyncCoordinator(
    private val queue: EventQueue,
    private val transport: Transport,
) {
    @Synchronized
    fun flush(): FlushResult {
        val pending = queue.pending()
        if (pending.isEmpty()) return FlushResult(0, 0)
        val nodes = transport.connectedNodeIds()
        if (nodes.isEmpty()) return FlushResult(0, 0) // fora de alcance: tenta de novo depois
        var attempted = 0
        for (e in pending) {
            val bytes = e.toJson().toByteArray(Charsets.UTF_8)
            for (node in nodes) {
                if (transport.send(node, Protocol.PATH_SET_LOGGED, bytes)) attempted++
            }
        }
        return FlushResult(attempted, nodes.size)
    }

    /** Confirmação do celular: `{"uuids":[...]}`. Devolve quantas séries saíram da fila. */
    @Synchronized
    fun onAck(payload: ByteArray): Int {
        val ids = try {
            val arr = JSONObject(String(payload, Charsets.UTF_8)).getJSONArray("uuids")
            List(arr.length()) { arr.getString(it) }
        } catch (e: Exception) {
            return 0 // ack malformado é ignorado; as séries continuam pendentes
        }
        val pendingIds = queue.pending().map { it.uuid }.toSet()
        val toMark = ids.filter { it in pendingIds }
        queue.markSent(toMark)
        return toMark.size
    }
}
