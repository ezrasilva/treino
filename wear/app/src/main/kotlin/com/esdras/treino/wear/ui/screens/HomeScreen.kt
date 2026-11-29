package com.esdras.treino.wear.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.esdras.treino.wear.domain.DayPlan
import com.esdras.treino.wear.domain.Geometry
import com.esdras.treino.wear.domain.exerciseFills
import com.esdras.treino.wear.ui.components.ActionPill
import com.esdras.treino.wear.ui.components.CurvedBottom
import com.esdras.treino.wear.ui.components.CurvedTop
import com.esdras.treino.wear.ui.components.Label
import com.esdras.treino.wear.ui.components.SegmentRing
import com.esdras.treino.wear.ui.components.crown
import com.esdras.treino.wear.ui.theme.Palette

/**
 * Visão do treino do dia: o anel tem uma fatia por exercício. A coroa percorre os
 * exercícios; o centro mostra o selecionado e quantas séries já foram feitas.
 * Rótulos do topo e do rodapé são curvos (acompanham o anel) e o botão cabe dentro dele.
 */
@Composable
fun HomeScreen(
    plan: DayPlan,
    doneByExercise: Map<Int, Int>,
    selected: Int,
    pendingToSend: Int,
    freeDay: Boolean,
    onSelect: (Int) -> Unit,
    onOpen: () -> Unit,
) {
    val exercise = plan.exercises[selected]
    val done = doneByExercise[exercise.exerciseId] ?: 0
    val complete = done >= exercise.sets

    Box(
        Modifier
            .fillMaxSize()
            .background(Palette.black)
            .crown { d -> onSelect((selected + d).coerceIn(0, plan.exercises.size - 1)) },
    ) {
        SegmentRing(
            fills = exerciseFills(plan, doneByExercise),
            selected = selected,
            modifier = Modifier.fillMaxSize(),
        )

        CurvedTop((plan.name + if (freeDay) " · LIVRE" else "").uppercase())

        // Miolo: entre o texto curvo do topo e o botão, sempre dentro do círculo.
        Column(
            modifier = Modifier
                .align(Alignment.Center)
                .offset(y = (-23).dp)
                .widthIn(max = 108.dp)
                .clickable(onClick = onOpen),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Label(
                text = exercise.name,
                size = 14.sp,
                weight = FontWeight.Bold,
                maxLines = 2,
            )
            Row(verticalAlignment = Alignment.Bottom) {
                Label(
                    text = "$done",
                    size = if (exercise.targetReps != null) 32.sp else 38.sp,
                    weight = FontWeight.ExtraBold,
                    color = if (complete) Palette.mint else Palette.orange,
                )
                Label(
                    text = "/${exercise.sets}",
                    size = 16.sp,
                    color = Palette.textDim,
                    modifier = Modifier.padding(bottom = 6.dp),
                )
            }
            // Alvo da semana do programa (faixa de repetições e RIR), quando há programa.
            val target = listOfNotNull(
                exercise.targetReps?.let { "ALVO $it" },
                exercise.targetRir?.let { "RIR $it" },
            ).joinToString(" · ")
            if (target.isNotEmpty()) {
                Label(text = target, size = 10.sp, color = Palette.textDim, letterSpacing = 0.5.sp)
            }
        }

        ActionPill(
            label = if (complete) "REFAZER" else "ABRIR",
            onClick = onOpen,
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .padding(bottom = Geometry.PILL_BOTTOM_DP.dp),
        )

        if (pendingToSend > 0) {
            CurvedBottom("● $pendingToSend PARA ENVIAR", color = Palette.amber)
        }
    }
}
