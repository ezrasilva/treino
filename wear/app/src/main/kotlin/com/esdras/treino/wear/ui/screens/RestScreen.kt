package com.esdras.treino.wear.ui.screens

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.esdras.treino.wear.domain.formatClock
import com.esdras.treino.wear.ui.components.ActionPill
import com.esdras.treino.wear.ui.components.Label
import com.esdras.treino.wear.ui.components.SegmentRing
import com.esdras.treino.wear.ui.components.crown
import com.esdras.treino.wear.ui.theme.Palette
import kotlinx.coroutines.delay
import kotlin.math.max

/**
 * Descanso entre séries: o anel esvazia até o fim. A coroa soma ou tira 5 s.
 * O aviso final vem de um alarme do sistema (funciona com a tela apagada); esta tela
 * só desenha a contagem a partir do instante final [endAtMillis].
 */
@Composable
fun RestScreen(
    endAtMillis: Long,
    totalMillis: Long,
    nextLabel: String,
    onAdjustSeconds: (Int) -> Unit,
    onFinished: () -> Unit,
    onSkip: () -> Unit,
) {
    BackHandler(onBack = onSkip)

    // Mantém a tela acesa enquanto descansa.
    val view = LocalView.current
    DisposableEffect(Unit) {
        view.keepScreenOn = true
        onDispose { view.keepScreenOn = false }
    }

    var now by remember { mutableLongStateOf(System.currentTimeMillis()) }
    LaunchedEffect(endAtMillis) {
        while (true) {
            now = System.currentTimeMillis()
            if (now >= endAtMillis) {
                onFinished()
                return@LaunchedEffect
            }
            delay(100)
        }
    }

    val remaining = max(0L, endAtMillis - now)
    val fraction = if (totalMillis <= 0) 0f else (remaining.toFloat() / totalMillis).coerceIn(0f, 1f)
    val seconds = ((remaining + 999) / 1000).toInt()

    Box(
        Modifier
            .fillMaxSize()
            .background(Palette.black)
            .crown { d -> onAdjustSeconds(d * 5) },
    ) {
        SegmentRing(
            fills = listOf(fraction),
            modifier = Modifier.fillMaxSize(),
        )

        Column(
            Modifier
                .align(Alignment.Center)
                .padding(bottom = 18.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(2.dp),
        ) {
            Label(text = "DESCANSO", size = 10.sp, color = Palette.textDim, letterSpacing = 2.sp)
            Label(
                text = formatClock(seconds),
                size = 54.sp,
                weight = FontWeight.ExtraBold,
                color = Palette.text,
            )
            Label(text = nextLabel, size = 12.sp, color = Palette.textDim)
        }

        ActionPill(
            label = "PULAR",
            onClick = onSkip,
            brush = androidx.compose.ui.graphics.Brush.horizontalGradient(
                listOf(Palette.violet, Palette.pink),
            ),
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .padding(bottom = 26.dp),
        )
    }
}
