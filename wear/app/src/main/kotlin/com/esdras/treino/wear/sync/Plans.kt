package com.esdras.treino.wear.sync

import com.esdras.treino.wear.domain.DayPlan
import com.esdras.treino.wear.domain.PlanExercise
import com.esdras.treino.wear.domain.clampRest
import org.json.JSONObject
import java.time.DayOfWeek

/** Plano da semana vindo do celular. [weekday]: 1 = segunda ... 7 = domingo; null = sem dia fixo. */
data class WeekPlan(val weekday: Int?, val plan: DayPlan)

object PlansCodec {
    /**
     * Lê o JSON `Plans` do celular. Planos sem exercícios são ignorados (não dá para treinar
     * com eles). Lança [IllegalArgumentException] se o conteúdo não for um plano válido.
     */
    fun parse(json: String): List<WeekPlan> {
        val root = try { JSONObject(json) } catch (e: Exception) {
            throw IllegalArgumentException("plano não é JSON", e)
        }
        require(root.optString("type") == "Plans") { "tipo desconhecido: ${root.optString("type")}" }
        val plans = root.getJSONArray("plans")
        return buildList {
            for (i in 0 until plans.length()) {
                val p = plans.getJSONObject(i)
                val exs = p.getJSONArray("exercises")
                val list = buildList {
                    for (j in 0 until exs.length()) {
                        val e = exs.getJSONObject(j)
                        add(
                            PlanExercise(
                                exerciseId = e.getInt("exerciseId"),
                                name = e.getString("name"),
                                sets = e.getInt("sets"),
                                scheme = e.optString("scheme", ""),
                                lastKg = if (e.isNull("lastKg")) null else e.getDouble("lastKg"),
                                lastReps = if (e.isNull("lastReps")) null else e.getInt("lastReps"),
                                // Descanso fora dos limites (dado ruim) é corrigido, não rejeitado.
                                restSeconds = if (e.isNull("restSeconds") || !e.has("restSeconds")) null
                                else clampRest(e.getInt("restSeconds")),
                                targetReps = e.optString("targetReps", "").ifEmpty { null },
                                targetRir = e.optString("targetRir", "").ifEmpty { null },
                                unilateral = e.optBoolean("unilateral", false),
                            ),
                        )
                    }
                }.filter { it.sets > 0 }
                if (list.isEmpty()) continue
                add(
                    WeekPlan(
                        weekday = if (p.isNull("weekday")) null else p.getInt("weekday"),
                        plan = DayPlan(p.getString("name"), list),
                    ),
                )
            }
        }
    }
}

/** Plano de hoje: o configurado para o dia da semana; null = descanso. */
fun List<WeekPlan>.forDay(day: DayOfWeek): DayPlan? = firstOrNull { it.weekday == day.value }?.plan
