package com.esdras.treino.wear

import com.esdras.treino.wear.domain.SetLogged
import com.esdras.treino.wear.domain.Stepper
import com.esdras.treino.wear.sync.PlansCodec
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Fase 7: alvo da semana, RIR e lado (opcionais, compatíveis com celular e relógio antigos). */
class ProgramTest {
    private fun base() = SetLogged("u-1", "2026-11-30", 10, 2, 8, 62.5, 1_700_000_000_000L)

    @Test fun eventoSemRirNemLadoNaoTemOsCampos() {
        val o = JSONObject(base().toJson())
        assertFalse(o.has("rir"))
        assertFalse(o.has("side"))
    }

    @Test fun eventoComRirELadoViajaEVolta() {
        val e = base().copy(rir = 2, side = "left")
        val o = JSONObject(e.toJson())
        assertEquals(2, o.getInt("rir"))
        assertEquals("left", o.getString("side"))
        assertEquals(e, SetLogged.fromJson(e.toJson()))
    }

    @Test fun eventoAntigoSemOsCamposAindaLe() {
        val e = SetLogged.fromJson(base().toJson())
        assertNull(e.rir)
        assertNull(e.side)
    }

    @Test fun stepperDoRir() {
        assertEquals(Stepper.RIR_UNSET, Stepper.addRir(Stepper.RIR_UNSET, -3)) // não passa de "não informado"
        assertEquals(0, Stepper.addRir(Stepper.RIR_UNSET, 1))
        assertEquals(4, Stepper.addRir(3, 10)) // teto 4
        assertNull(Stepper.rirOrNull(Stepper.RIR_UNSET))
        assertEquals(2, Stepper.rirOrNull(2))
        assertEquals("—", Stepper.formatRir(Stepper.RIR_UNSET))
        assertEquals("3", Stepper.formatRir(3))
        assertEquals("right", Stepper.otherSide("left"))
        assertEquals("left", Stepper.otherSide("right"))
    }

    private fun plans(exercise: String) = """{"type":"Plans","version":1,"plans":[
        {"name":"Superior A","weekday":1,"exercises":[$exercise]}]}"""

    @Test fun planoComAlvoDaSemana() {
        val ex = PlansCodec.parse(
            plans(
                """{"exerciseId":7,"name":"Supino","sets":3,"scheme":"3x8-10","targetReps":"8-10","targetRir":"2"},
                   {"exerciseId":8,"name":"Búlgaro","sets":2,"scheme":"2x8","unilateral":true}""",
            ),
        ).single().plan.exercises
        assertEquals("8-10", ex[0].targetReps)
        assertEquals("2", ex[0].targetRir)
        assertFalse(ex[0].unilateral)
        assertNull(ex[1].targetReps)
        assertTrue(ex[1].unilateral)
    }

    @Test fun planoAntigoSemAlvoContinuaValido() {
        val ex = PlansCodec.parse(
            plans("""{"exerciseId":7,"name":"Supino","sets":3,"scheme":"3x8-12"}"""),
        ).single().plan.exercises.single()
        assertNull(ex.targetReps)
        assertNull(ex.targetRir)
        assertFalse(ex.unilateral)
    }
}
