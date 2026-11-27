package com.esdras.treino.wear.domain

/** Texto curvo já ajustado: o que mostrar e em que tamanho (sp). */
data class CurvedFit(val text: String, val sizeSp: Float)

private const val CURVED_MAX_CHARS_BIG = 20
private const val CURVED_MAX_CHARS_SMALL = 25

/**
 * Ajusta um rótulo curvo para ocupar no máximo ~120° do anel (senão ele dá a volta e
 * invade o miolo): até 20 letras em 11 sp, até 25 em 9 sp, e acima disso trunca com "…".
 * Espera o texto já em maiúsculas.
 */
fun curvedFit(text: String): CurvedFit = when {
    text.length <= CURVED_MAX_CHARS_BIG -> CurvedFit(text, 11f)
    text.length <= CURVED_MAX_CHARS_SMALL -> CurvedFit(text, 9f)
    else -> CurvedFit(text.take(CURVED_MAX_CHARS_SMALL - 1).trimEnd() + "…", 9f)
}

/**
 * Tamanho da fonte (sp) do valor de carga: números longos como "102,5" encolhem para
 * caber na coluna de largura fixa, em vez de virar "10…".
 */
fun kgTextSize(text: String): Float = when {
    text.length <= 3 -> 40f
    text.length == 4 -> 38f
    else -> 31f
}
