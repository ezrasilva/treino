package com.esdras.treino.wear.ui.components

import androidx.compose.foundation.Canvas
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.runtime.Composable
import com.esdras.treino.wear.domain.segmentArcs
import com.esdras.treino.wear.ui.theme.Palette
import kotlin.math.max

/**
 * O anel que contorna a tela redonda: a identidade visual do app.
 * Cada fatia é um item (exercício ou série); [fills] diz quanto de cada uma está
 * cheio (0..1). Fatia cheia fica verde, em andamento fica laranja, vazia fica cinza.
 * A fatia [selected] ganha um contorno claro por fora.
 */
@Composable
fun SegmentRing(
    fills: List<Float>,
    modifier: Modifier = Modifier,
    selected: Int? = null,
    strokeWidth: Dp = 13.dp,
    gapDeg: Float = 7f,
    doneColor: Color = Palette.mint,
    activeColor: Color = Palette.orange,
    trackColor: Color = Palette.track,
) {
    Canvas(modifier) {
        val sw = strokeWidth.toPx()
        val margin = 8.dp.toPx() // espaço para o contorno da fatia selecionada
        val diameter = size.minDimension - sw - 2 * margin
        val topLeft = Offset((size.width - diameter) / 2f, (size.height - diameter) / 2f)
        val arcSize = Size(diameter, diameter)
        val radius = diameter / 2f
        // Pontas arredondadas avançam sw/2 além do arco: desconta do vão para não encostarem.
        val capDeg = Math.toDegrees((sw / 2f / radius).toDouble()).toFloat()
        val stroke = Stroke(width = sw, cap = StrokeCap.Round)

        segmentArcs(fills.size, gapDeg).forEachIndexed { i, arc ->
            val start = arc.startDeg + capDeg
            val sweep = max(arc.sweepDeg - 2 * capDeg, 1f)

            drawArc(trackColor, start, sweep, false, topLeft, arcSize, style = stroke)

            val f = fills[i].coerceIn(0f, 1f)
            if (f > 0f) {
                drawArc(
                    color = if (f >= 1f) doneColor else activeColor,
                    startAngle = start,
                    sweepAngle = max(sweep * f, 1f),
                    useCenter = false,
                    topLeft = topLeft,
                    size = arcSize,
                    style = stroke,
                )
            }

            if (i == selected) {
                val off = sw / 2f + 3.dp.toPx()
                drawArc(
                    color = Palette.text,
                    startAngle = start,
                    sweepAngle = sweep,
                    useCenter = false,
                    topLeft = Offset(topLeft.x - off, topLeft.y - off),
                    size = Size(diameter + 2 * off, diameter + 2 * off),
                    style = Stroke(width = 2.dp.toPx(), cap = StrokeCap.Round),
                )
            }
        }
    }
}
