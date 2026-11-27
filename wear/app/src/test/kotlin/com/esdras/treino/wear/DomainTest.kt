package com.esdras.treino.wear

import com.esdras.treino.wear.data.SamplePlans
import com.esdras.treino.wear.domain.DayPlan
import com.esdras.treino.wear.domain.DetentAccumulator
import com.esdras.treino.wear.domain.PlanExercise
import com.esdras.treino.wear.domain.SetLogged
import com.esdras.treino.wear.domain.Stepper
import com.esdras.treino.wear.domain.exerciseFills
import com.esdras.treino.wear.domain.formatClock
import com.esdras.treino.wear.domain.nextExerciseIndex
import com.esdras.treino.wear.domain.segmentArcs
import com.esdras.treino.wear.domain.setFills
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.DayOfWeek

class RingTest {
    @Test fun `o anel cobre 360 graus somando fatias e vaos`() {
        for (n in 1..9) {
            val arcs = segmentArcs(n, gapDeg = 6f)
            val gap = if (n == 1) 0f else 6f
            assertEquals(n, arcs.size)
            assertEquals(360f, arcs.sumOf { (it.sweepDeg + gap).toDouble() }.toFloat(), 0.001f)
        }
    }

    @Test fun `comeca no topo e as fatias nao se sobrepoem`() {
        val arcs = segmentArcs(4, gapDeg = 8f)
        assertEquals(-90f + 4f, arcs[0].startDeg, 0.001f) // topo + meio vão
        for (i in 0 until arcs.size - 1) {
            assertTrue(arcs[i].startDeg + arcs[i].sweepDeg < arcs[i + 1].startDeg)
        }
    }

    @Test fun `uma fatia so e anel continuo`() {
        val a = segmentArcs(1).single()
        assertEquals(360f, a.sweepDeg, 0.001f)
    }

    @Test fun `zero fatias e erro`() {
        assertThrows(IllegalArgumentException::class.java) { segmentArcs(0) }
    }

    private val plan = DayPlan(
        "Teste",
        listOf(
            PlanExercise(10, "A", 3, "3x10"),
            PlanExercise(11, "B", 3, "3x10"),
            PlanExercise(12, "C", 4, "4x10"),
        ),
    )

    @Test fun `preenchimento por exercicio`() {
        val fills = exerciseFills(plan, mapOf(10 to 3, 11 to 1))
        assertEquals(listOf(1f, 1f / 3f, 0f), fills)
    }

    @Test fun `mais series que o plano nao passa de 1`() {
        assertEquals(1f, exerciseFills(plan, mapOf(10 to 9)).first(), 0f)
    }

    @Test fun `proximo exercicio e o primeiro incompleto`() {
        assertEquals(0, nextExerciseIndex(plan, emptyMap()))
        assertEquals(1, nextExerciseIndex(plan, mapOf(10 to 3)))
        assertEquals(2, nextExerciseIndex(plan, mapOf(10 to 3, 11 to 3)))
        assertEquals(0, nextExerciseIndex(plan, mapOf(10 to 3, 11 to 3, 12 to 4))) // tudo feito
    }

    @Test fun `fatias das series do exercicio`() {
        assertEquals(listOf(1f, 1f, 0f), setFills(3, 2))
        assertEquals(listOf(0f, 0f, 0f), setFills(3, 0))
        assertEquals(listOf(0f), setFills(0, 0)) // nunca vazio
    }
}

class StepperTest {
    @Test fun `carga anda de 2,5 em 2,5 e respeita os limites`() {
        assertEquals(62.5, Stepper.addKg(60.0, 1), 0.0)
        assertEquals(55.0, Stepper.addKg(60.0, -2), 0.0)
        assertEquals(0.0, Stepper.addKg(1.0, -5), 0.0)
        assertEquals(500.0, Stepper.addKg(499.0, 10), 0.0)
    }

    @Test fun `repeticoes ficam entre 1 e 100`() {
        assertEquals(1, Stepper.addReps(2, -9))
        assertEquals(100, Stepper.addReps(99, 9))
        assertEquals(11, Stepper.addReps(10, 1))
    }

    @Test fun `formata a carga em pt-BR`() {
        assertEquals("60", Stepper.formatKg(60.0))
        assertEquals("62,5", Stepper.formatKg(62.5))
        assertEquals("34,5", Stepper.formatKg(34.5))
        assertEquals("100", Stepper.formatKg(100.0))
        assertEquals("0", Stepper.formatKg(0.0))
    }

    @Test fun `cronometro mm ss`() {
        assertEquals("1:30", formatClock(90))
        assertEquals("0:05", formatClock(5))
        assertEquals("0:00", formatClock(0))
        assertEquals("10:00", formatClock(600))
    }
}

class DetentAccumulatorTest {
    @Test fun `junta movimentos pequenos ate completar um clique`() {
        val a = DetentAccumulator(36f)
        assertEquals(0, a.add(10f))
        assertEquals(0, a.add(20f))
        assertEquals(1, a.add(10f)) // 40 acumulados -> 1 clique, sobram 4
        assertEquals(0, a.add(10f)) // 14
    }

    @Test fun `um movimento grande rende varios cliques`() {
        val a = DetentAccumulator(36f)
        assertEquals(3, a.add(110f))
        assertEquals(-2, DetentAccumulator(36f).add(-80f))
    }

    @Test fun `sentidos opostos se cancelam sem perder o resto`() {
        val a = DetentAccumulator(36f)
        assertEquals(0, a.add(30f))
        assertEquals(0, a.add(-30f))
        assertEquals(1, a.add(36f))
    }

    @Test fun `reset zera o resto`() {
        val a = DetentAccumulator(36f)
        a.add(30f)
        a.reset()
        assertEquals(0, a.add(10f))
    }

    @Test fun `passo invalido e erro`() {
        assertThrows(IllegalArgumentException::class.java) { DetentAccumulator(0f) }
    }
}

class SetLoggedContractTest {
    private val e = SetLogged("u-1", "2026-11-26", 10, 2, 8, 62.5, 1_700_000_000_000L)

    @Test fun `ida e volta em JSON preserva tudo`() {
        assertEquals(e, SetLogged.fromJson(e.toJson()))
    }

    @Test fun `o contrato tem exatamente os campos do SPEC`() {
        val json = org.json.JSONObject(e.toJson())
        val keys = json.keys().asSequence().toSet()
        assertEquals(
            setOf("type", "uuid", "date", "exerciseId", "setIndex", "reps", "weightKg", "loggedAt"),
            keys,
        )
        assertEquals("SetLogged", json.getString("type"))
    }

    @Test fun `evento de outro tipo e recusado`() {
        assertThrows(IllegalArgumentException::class.java) {
            SetLogged.fromJson("""{"type":"Outro","uuid":"x"}""")
        }
    }

    @Test fun `carga decimal nao perde precisao`() {
        assertEquals(34.5, SetLogged.fromJson(e.copy(weightKg = 34.5).toJson()).weightKg, 0.0)
    }
}

class SamplePlansTest {
    @Test fun `seg e qui sao superior, ter e sex inferior, resto descanso`() {
        assertEquals("Superior A", SamplePlans.forDay(DayOfWeek.MONDAY)?.name)
        assertEquals("Inferior A", SamplePlans.forDay(DayOfWeek.TUESDAY)?.name)
        assertEquals("Superior B", SamplePlans.forDay(DayOfWeek.THURSDAY)?.name)
        assertEquals("Inferior B", SamplePlans.forDay(DayOfWeek.FRIDAY)?.name)
        for (d in listOf(DayOfWeek.WEDNESDAY, DayOfWeek.SATURDAY, DayOfWeek.SUNDAY)) {
            assertNull(SamplePlans.forDay(d))
        }
    }

    @Test fun `os planos batem com os do celular`() {
        assertEquals(15, SamplePlans.superiorB.totalSets) // 5 exercícios x 3 séries
        assertEquals(12, SamplePlans.inferiorB.totalSets)
        assertFalse(SamplePlans.superiorA.exercises.any { it.name.isBlank() })
    }
}
