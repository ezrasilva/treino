package com.esdras.treino.wear.data

import com.esdras.treino.wear.domain.DayPlan
import com.esdras.treino.wear.domain.PlanExercise
import java.time.DayOfWeek

/**
 * Planos iniciais do app (os mesmos que o celular carrega na criação do banco).
 * São o plano de partida do relógio; quando o celular sincroniza, o plano dele
 * (com os ids reais dos exercícios) passa a valer no lugar destes.
 */
object SamplePlans {
    private fun ex(id: Int, name: String, scheme: String = "3x8-12") = PlanExercise(id, name, 3, scheme)

    val superiorA = DayPlan(
        "Superior A",
        listOf(
            ex(1, "Supino reto"), ex(2, "Remada curvada"), ex(3, "Desenvolvimento de ombros"),
            ex(4, "Rosca direta"), ex(5, "Tríceps corda"),
        ),
    )
    val inferiorA = DayPlan(
        "Inferior A",
        listOf(
            ex(6, "Agachamento"), ex(7, "Terra romeno"), ex(8, "Avanço"),
            ex(9, "Panturrilha", "3x12-15"),
        ),
    )
    val superiorB = DayPlan(
        "Superior B",
        listOf(
            ex(10, "Supino inclinado"), ex(11, "Puxada frontal"), ex(12, "Elevação lateral"),
            ex(4, "Rosca direta"), ex(5, "Tríceps corda"),
        ),
    )
    val inferiorB = DayPlan(
        "Inferior B",
        listOf(ex(13, "Leg press"), ex(14, "Afundo"), ex(15, "Stiff"), ex(16, "Prancha", "3x30s")),
    )

    /** Seg e qui = superior; ter e sex = inferior; outros dias, null (descanso). */
    fun forDay(day: DayOfWeek): DayPlan? = when (day) {
        DayOfWeek.MONDAY -> superiorA
        DayOfWeek.TUESDAY -> inferiorA
        DayOfWeek.THURSDAY -> superiorB
        DayOfWeek.FRIDAY -> inferiorB
        else -> null
    }
}
