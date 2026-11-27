package com.esdras.treino.wear.sync

import android.content.Context

/** Guarda o último plano recebido do celular (o JSON bruto), para funcionar offline. */
class PlanStore(context: Context) {
    private val prefs = context.getSharedPreferences("plans", Context.MODE_PRIVATE)

    fun save(json: String) {
        // Só guarda se for um plano válido: um dado ruim não pode apagar o último bom.
        PlansCodec.parse(json)
        prefs.edit().putString(KEY, json).apply()
    }

    /** Planos sincronizados, ou null se o celular ainda não enviou (ou o dado for inválido). */
    fun load(): List<WeekPlan>? {
        val json = prefs.getString(KEY, null) ?: return null
        return try { PlansCodec.parse(json).takeIf { it.isNotEmpty() } } catch (e: Exception) { null }
    }

    private companion object { const val KEY = "plans_json" }
}
