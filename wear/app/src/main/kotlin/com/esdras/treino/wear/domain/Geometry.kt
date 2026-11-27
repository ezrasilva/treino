package com.esdras.treino.wear.domain

import kotlin.math.sqrt

/**
 * Medidas do layout em dp, para a tela redonda do Galaxy Watch4 Classic (450 px a 340 dpi
 * = ~211,8 dp). Existem para que NADA invada o anel: tudo que fica dentro dele precisa
 * caber no círculo interno, e isso é verificado por teste (GeometryTest).
 */
object Geometry {
    const val SCREEN_DP = 211.76f
    const val RING_STROKE_DP = 13f
    const val RING_MARGIN_DP = 8f

    /** Raio livre dentro do anel (borda interna do traço). */
    const val INNER_RADIUS_DP = SCREEN_DP / 2f - RING_MARGIN_DP - RING_STROKE_DP

    const val PILL_HEIGHT_DP = 34f
    const val PILL_BOTTOM_DP = 46f
    const val PILL_MAX_WIDTH_DP = 120f

    /** Folga mínima entre qualquer elemento e a borda interna do anel. */
    const val CLEARANCE_DP = 4f

    /** Distância do topo da tela até a borda interna do anel (onde o texto curvo se apoia). */
    const val RING_INSET_DP = RING_MARGIN_DP + RING_STROKE_DP + 3f
}

/**
 * Maior largura (dp) de uma pílula de pontas redondas, de altura [heightDp], com a borda
 * de baixo [bottomEdgeFromCenterDp] abaixo do centro, que ainda cabe dentro de um círculo de
 * raio [innerRadiusDp] com [clearanceDp] de folga. Devolve [heightDp] (pílula redonda) se nem
 * isso couber.
 *
 * Cada ponta é um círculo de raio h/2; o ponto mais distante do centro da tela é o centro da
 * ponta mais h/2, então basta limitar a distância do centro da ponta.
 */
fun maxPillWidth(
    innerRadiusDp: Float,
    bottomEdgeFromCenterDp: Float,
    heightDp: Float,
    clearanceDp: Float,
): Float {
    val r = heightDp / 2f
    val capY = bottomEdgeFromCenterDp - r
    val reach = innerRadiusDp - clearanceDp - r
    val squared = reach * reach - capY * capY
    if (squared <= 0f) return heightDp
    val capX = sqrt(squared)
    return 2f * (capX + r)
}

/** Meia-corda (dp) do círculo de raio [radiusDp] a [dyDp] do centro: o espaço horizontal útil. */
fun halfChord(radiusDp: Float, dyDp: Float): Float {
    val s = radiusDp * radiusDp - dyDp * dyDp
    return if (s <= 0f) 0f else sqrt(s)
}
