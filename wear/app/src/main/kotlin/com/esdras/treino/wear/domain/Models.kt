package com.esdras.treino.wear.domain

import org.json.JSONObject

/** Exercício de um plano. [exerciseId] é o id do exercício no banco do celular. */
data class PlanExercise(
    val exerciseId: Int,
    val name: String,
    val sets: Int,
    val scheme: String,
    /** Última carga e repetições do exercício no celular, para sugerir o ponto de partida. */
    val lastKg: Double? = null,
    val lastReps: Int? = null,
    /** Descanso entre séries deste exercício (já resolvido pelo celular); nulo = padrão do app. */
    val restSeconds: Int? = null,
    /** Alvo da semana do programa (v0.7), já resolvido pelo celular; tudo opcional. */
    val targetReps: String? = null,
    val targetRir: String? = null,
    /** Se verdadeiro, o relógio pede o lado (esquerdo primeiro). */
    val unilateral: Boolean = false,
)

data class DayPlan(
    val name: String,
    val exercises: List<PlanExercise>,
) {
    val totalSets: Int get() = exercises.sumOf { it.sets }
}

/**
 * Evento imutável "série registrada". É o contrato de sincronização com o celular
 * (SPEC, seção 6): o mesmo [uuid] nunca pode virar duas séries, então reenviar é seguro.
 *
 * - [date]: dia local, `yyyy-MM-dd`
 * - [loggedAt]: instante em epoch millis (UTC)
 */
data class SetLogged(
    val uuid: String,
    val date: String,
    val exerciseId: Int,
    val setIndex: Int,
    val reps: Int,
    val weightKg: Double,
    val loggedAt: Long,
    /** Opcionais (v0.7): ausentes nos eventos antigos. RIR de 0 a 4; lado `left`/`right`. */
    val rir: Int? = null,
    val side: String? = null,
) {
    fun toJson(): String = JSONObject()
        .put("type", TYPE)
        .put("uuid", uuid)
        .put("date", date)
        .put("exerciseId", exerciseId)
        .put("setIndex", setIndex)
        .put("reps", reps)
        .put("weightKg", weightKg)
        .put("loggedAt", loggedAt)
        .apply {
            if (rir != null) put("rir", rir)
            if (side != null) put("side", side)
        }
        .toString()

    companion object {
        const val TYPE = "SetLogged"

        fun fromJson(text: String): SetLogged {
            val o = JSONObject(text)
            require(o.optString("type") == TYPE) { "evento desconhecido: ${o.optString("type")}" }
            return SetLogged(
                uuid = o.getString("uuid"),
                date = o.getString("date"),
                exerciseId = o.getInt("exerciseId"),
                setIndex = o.getInt("setIndex"),
                reps = o.getInt("reps"),
                weightKg = o.getDouble("weightKg"),
                loggedAt = o.getLong("loggedAt"),
                rir = if (o.isNull("rir")) null else o.getInt("rir"),
                side = if (o.isNull("side")) null else o.getString("side"),
            )
        }
    }
}
