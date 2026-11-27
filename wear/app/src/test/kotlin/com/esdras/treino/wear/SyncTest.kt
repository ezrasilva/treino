package com.esdras.treino.wear

import com.esdras.treino.wear.domain.SetLogged
import com.esdras.treino.wear.sync.EventQueue
import com.esdras.treino.wear.sync.PlansCodec
import com.esdras.treino.wear.sync.Protocol
import com.esdras.treino.wear.sync.SyncCoordinator
import com.esdras.treino.wear.sync.Transport
import com.esdras.treino.wear.sync.forDay
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.DayOfWeek

private class FakeQueue(events: List<SetLogged>) : EventQueue {
    private val all = events.toMutableList()
    private val sent = mutableSetOf<String>()
    override fun pending() = all.filter { it.uuid !in sent }
    override fun markSent(uuids: Collection<String>) { sent += uuids }
    val sentIds: Set<String> get() = sent
}

private class FakeTransport(var nodes: List<String> = listOf("celular"), var accept: Boolean = true) : Transport {
    val messages = mutableListOf<Triple<String, String, String>>() // nó, caminho, json
    override fun connectedNodeIds() = nodes
    override fun send(nodeId: String, path: String, payload: ByteArray): Boolean {
        if (!accept) return false
        messages += Triple(nodeId, path, String(payload))
        return true
    }
}

private fun ev(uuid: String, at: Long = 1000L) = SetLogged(uuid, "2026-11-26", 7, 1, 10, 60.0, at)
private fun ack(vararg ids: String) = JSONObject().put("uuids", org.json.JSONArray(ids.toList())).toString().toByteArray()

class SyncCoordinatorTest {
    @Test fun `envia cada serie pendente ao celular, no caminho certo`() {
        val q = FakeQueue(listOf(ev("a"), ev("b", 2000L)))
        val t = FakeTransport()
        val r = SyncCoordinator(q, t).flush()
        assertEquals(2, r.attempted)
        assertTrue(t.messages.all { it.second == Protocol.PATH_SET_LOGGED && it.first == "celular" })
        assertEquals(listOf("a", "b"), t.messages.map { JSONObject(it.third).getString("uuid") })
    }

    @Test fun `a mensagem e o evento SetLogged completo`() {
        val t = FakeTransport()
        SyncCoordinator(FakeQueue(listOf(ev("a"))), t).flush()
        assertEquals(ev("a"), SetLogged.fromJson(t.messages.single().third))
    }

    @Test fun `celular fora de alcance nao envia nada e nao perde nada`() {
        val q = FakeQueue(listOf(ev("a")))
        val t = FakeTransport(nodes = emptyList())
        val r = SyncCoordinator(q, t).flush()
        assertTrue(r.phoneOutOfReach)
        assertEquals(0, r.attempted)
        assertEquals(1, q.pending().size) // continua na fila
    }

    @Test fun `3 series offline chegam todas quando o celular volta, sem duplicar na fila`() {
        val q = FakeQueue(listOf(ev("1", 1L), ev("2", 2L), ev("3", 3L)))
        val t = FakeTransport(nodes = emptyList())
        val c = SyncCoordinator(q, t)
        c.flush(); c.flush() // várias tentativas fora de alcance
        assertEquals(0, t.messages.size)
        t.nodes = listOf("celular") // reconectou
        c.flush()
        assertEquals(3, t.messages.size)
        assertEquals(3, c.onAck(ack("1", "2", "3")))
        assertEquals(0, q.pending().size)
    }

    @Test fun `so sai da fila com a confirmacao do celular`() {
        val q = FakeQueue(listOf(ev("a")))
        val c = SyncCoordinator(q, FakeTransport())
        c.flush()
        assertEquals(1, q.pending().size) // enviada, mas ainda sem confirmação
        c.onAck(ack("a"))
        assertEquals(0, q.pending().size)
    }

    @Test fun `sem confirmacao a serie e reenviada (ack perdido)`() {
        val q = FakeQueue(listOf(ev("a")))
        val t = FakeTransport()
        val c = SyncCoordinator(q, t)
        c.flush(); c.flush(); c.flush()
        assertEquals(3, t.messages.size) // o celular ignora as repetidas pelo uuid
        assertEquals(1, q.pending().size)
    }

    @Test fun `falha de envio mantem a serie pendente`() {
        val q = FakeQueue(listOf(ev("a")))
        val r = SyncCoordinator(q, FakeTransport(accept = false)).flush()
        assertEquals(0, r.attempted)
        assertEquals(1, q.pending().size)
    }

    @Test fun `ack de serie desconhecida ou repetido nao quebra nada`() {
        val q = FakeQueue(listOf(ev("a")))
        val c = SyncCoordinator(q, FakeTransport())
        assertEquals(0, c.onAck(ack("nao-existe")))
        assertEquals(1, c.onAck(ack("a")))
        assertEquals(0, c.onAck(ack("a"))) // ack repetido
    }

    @Test fun `ack malformado e ignorado`() {
        val q = FakeQueue(listOf(ev("a")))
        val c = SyncCoordinator(q, FakeTransport())
        assertEquals(0, c.onAck("isso nao e json".toByteArray()))
        assertEquals(0, c.onAck("{}".toByteArray()))
        assertEquals(1, q.pending().size)
    }

    @Test fun `fila vazia nao procura celular`() {
        val t = FakeTransport()
        val r = SyncCoordinator(FakeQueue(emptyList()), t).flush()
        assertEquals(0, r.attempted)
        assertEquals(0, t.messages.size)
    }
}

class PlansCodecTest {
    private val json = """
      {"type":"Plans","version":1,"generatedAt":1,"plans":[
        {"name":"Superior A","weekday":1,"exercises":[
          {"exerciseId":12,"name":"Supino reto","sets":3,"scheme":"3x8-12","lastKg":60.0,"lastReps":10},
          {"exerciseId":13,"name":"Remada","sets":3,"scheme":"3x8-12","lastKg":null,"lastReps":null}]},
        {"name":"Livre","weekday":null,"exercises":[{"exerciseId":14,"name":"Prancha","sets":3,"scheme":"3x30s"}]},
        {"name":"Vazio","weekday":2,"exercises":[]}
      ]}
    """.trimIndent()

    @Test fun `le planos com os ids reais e a ultima carga`() {
        val plans = PlansCodec.parse(json)
        assertEquals(listOf("Superior A", "Livre"), plans.map { it.plan.name }) // o vazio é ignorado
        val ex = plans[0].plan.exercises
        assertEquals(listOf(12, 13), ex.map { it.exerciseId })
        assertEquals(60.0, ex[0].lastKg!!, 0.0)
        assertEquals(10, ex[0].lastReps)
        assertNull(ex[1].lastKg)
    }

    @Test fun `plano de hoje pelo dia da semana`() {
        val plans = PlansCodec.parse(json)
        assertEquals("Superior A", plans.forDay(DayOfWeek.MONDAY)?.name)
        assertNull(plans.forDay(DayOfWeek.TUESDAY)) // o plano de terça estava vazio
        assertNull(plans.forDay(DayOfWeek.SUNDAY))
    }

    @Test fun `plano sem dia fixo nao e o de nenhum dia`() {
        val plans = PlansCodec.parse(json)
        assertNull(plans.first { it.plan.name == "Livre" }.weekday)
    }

    @Test fun `conteudo invalido e recusado, para nao apagar o ultimo plano bom`() {
        assertThrows(IllegalArgumentException::class.java) { PlansCodec.parse("não é json") }
        assertThrows(IllegalArgumentException::class.java) { PlansCodec.parse("""{"type":"Outro","plans":[]}""") }
    }

    @Test fun `exercicio com zero series e descartado`() {
        val p = PlansCodec.parse("""{"type":"Plans","plans":[{"name":"X","weekday":1,"exercises":[
          {"exerciseId":1,"name":"A","sets":0,"scheme":""},{"exerciseId":2,"name":"B","sets":2,"scheme":"2x10"}]}]}""")
        assertEquals(listOf(2), p.single().plan.exercises.map { it.exerciseId })
        assertFalse(p.isEmpty())
    }
}

class RestSecondsTest {
    private fun plan(rest: String) = """{"type":"Plans","plans":[{"name":"X","weekday":1,"exercises":[
        {"exerciseId":1,"name":"A","sets":3,"scheme":"3x10"$rest}]}]}"""

    private fun parsed(rest: String) = PlansCodec.parse(plan(rest)).single().plan.exercises.single().restSeconds

    @Test fun `le o descanso definido no celular`() {
        assertEquals(120, parsed(""","restSeconds":120"""))
    }

    @Test fun `sem descanso no plano fica nulo e o app usa o padrao dele`() {
        assertNull(parsed(""))
        assertNull(parsed(""","restSeconds":null"""))
    }

    @Test fun `descanso fora dos limites e corrigido em vez de rejeitar o plano`() {
        assertEquals(10, parsed(""","restSeconds":2"""))
        assertEquals(600, parsed(""","restSeconds":99999"""))
        assertEquals(10, parsed(""","restSeconds":-30"""))
    }

    @Test fun `limites iguais aos do celular`() {
        assertEquals(10, com.esdras.treino.wear.domain.MIN_REST_SECONDS)
        assertEquals(600, com.esdras.treino.wear.domain.MAX_REST_SECONDS)
        assertEquals(90, com.esdras.treino.wear.domain.clampRest(90))
    }
}
