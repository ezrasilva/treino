package com.esdras.treino.wear.ui.theme

import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color

/**
 * Mesma paleta do app do celular: preto de OLED, laranja (esforço), roxo e rosa
 * (planos), verde-menta (feito) e âmbar (peso).
 */
object Palette {
    val black = Color(0xFF000000)
    val surface = Color(0xFF14151A)
    val track = Color(0xFF24252D)
    val text = Color(0xFFF4EFEA)
    val textDim = Color(0x99F4EFEA)
    val orange = Color(0xFFFF6A2B)
    val violet = Color(0xFF7B4DFF)
    val pink = Color(0xFFFF4D8D)
    val mint = Color(0xFF1FD6A0)
    val amber = Color(0xFFFFC53D)

    /** Gradiente dos botões de ação. */
    val action = Brush.horizontalGradient(listOf(orange, pink))
}
