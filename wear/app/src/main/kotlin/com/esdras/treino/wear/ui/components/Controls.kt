package com.esdras.treino.wear.ui.components

import android.view.HapticFeedbackConstants
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.focusable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.input.rotary.onRotaryScrollEvent
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.esdras.treino.wear.domain.DetentAccumulator
import com.esdras.treino.wear.domain.Geometry
import com.esdras.treino.wear.ui.theme.Palette

/**
 * Captura a coroa/bisel giratório: cada "clique" completo chama [onDetents] (com sinal)
 * e dá um tique de vibração, como uma catraca.
 */
@Composable
fun Modifier.crown(pixelsPerDetent: Float = 36f, onDetents: (Int) -> Unit): Modifier {
    val focus = remember { FocusRequester() }
    val accumulator = remember { DetentAccumulator(pixelsPerDetent) }
    val view = LocalView.current
    val current by rememberUpdatedState(onDetents)
    LaunchedEffect(Unit) { focus.requestFocus() }
    return this
        .onRotaryScrollEvent { e ->
            val d = accumulator.add(e.verticalScrollPixels)
            if (d != 0) {
                view.performHapticFeedback(HapticFeedbackConstants.SEGMENT_TICK)
                current(d)
            }
            true
        }
        .focusRequester(focus)
        .focusable()
}

/** Botão em pílula com o degradê laranja → rosa do app. */
@Composable
fun ActionPill(
    label: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    brush: Brush = Palette.action,
) {
    Box(
        modifier = modifier
            // Medidas de Geometry: com isso o botão cabe dentro do anel (ver GeometryTest).
            .height(Geometry.PILL_HEIGHT_DP.dp)
            .widthIn(min = 84.dp, max = Geometry.PILL_MAX_WIDTH_DP.dp)
            .clip(CircleShape)
            .background(brush)
            .clickable(onClick = onClick)
            .padding(horizontal = 14.dp),
        contentAlignment = Alignment.Center,
    ) {
        Label(
            text = label,
            size = 12.sp,
            weight = FontWeight.ExtraBold,
            letterSpacing = 1.sp,
        )
    }
}
