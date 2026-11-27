package com.esdras.treino.wear.ui.components

import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.foundation.CurvedDirection
import androidx.wear.compose.foundation.CurvedLayout
import androidx.wear.compose.foundation.CurvedTextStyle
import androidx.wear.compose.foundation.basicCurvedText
import com.esdras.treino.wear.domain.Geometry
import com.esdras.treino.wear.domain.curvedFit
import com.esdras.treino.wear.ui.theme.Palette

/**
 * Texto curvo apoiado na borda INTERNA do anel, no topo da tela. Como ele segue a curva,
 * nunca esbarra no anel, por mais comprido que seja o nome.
 */
@Composable
fun CurvedTop(
    text: String,
    color: Color = Palette.textDim,
) {
    val fit = curvedFit(text)
    CurvedLayout(
        modifier = Modifier.fillMaxSize().padding(Geometry.RING_INSET_DP.dp),
        anchor = 270f,
    ) {
        basicCurvedText(
            text = fit.text,
            style = { CurvedTextStyle(fontSize = fit.sizeSp.sp, color = color, fontWeight = FontWeight.SemiBold) },
        )
    }
}

/** Igual ao [CurvedTop], mas embaixo (lido da esquerda para a direita). */
@Composable
fun CurvedBottom(
    text: String,
    color: Color = Palette.textDim,
    size: TextUnit = 10.sp,
) {
    CurvedLayout(
        modifier = Modifier.fillMaxSize().padding(Geometry.RING_INSET_DP.dp),
        anchor = 90f,
        angularDirection = CurvedDirection.Angular.CounterClockwise,
    ) {
        basicCurvedText(
            text = text,
            angularDirection = CurvedDirection.Angular.CounterClockwise,
            style = { CurvedTextStyle(fontSize = size, color = color, fontWeight = FontWeight.SemiBold) },
        )
    }
}
