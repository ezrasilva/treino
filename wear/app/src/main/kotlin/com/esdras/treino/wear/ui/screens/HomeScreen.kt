package com.esdras.treino.wear.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.esdras.treino.wear.domain.DayPlan
import com.esdras.treino.wear.domain.exerciseFills
import com.esdras.treino.wear.ui.components.ActionPill
import com.esdras.treino.wear.ui.components.Label
import com.esdras.treino.wear.ui.components.SegmentRing
import com.esdras.treino.wear.ui.components.crown
import com.esdras.treino.wear.ui.theme.Palette

/**
 * Visão do treino do dia: o anel tem uma fatia por exercício. A coroa percorre os
 * exercícios; o centro mostra o selecionado e quantas séries já foram feitas.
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

        Column(
            modifier = Modifier
                .align(Alignment.Center)
                .padding(start = 36.dp, end = 36.dp, bottom = 40.dp)
                .clickable(onClick = onOpen),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Label(
                text = (plan.name + if (freeDay) " · LIVRE" else "").uppercase(),
                size = 10.sp,
                color = Palette.textDim,
                letterSpacing = 2.sp,
            )
            Spacer(Modifier.height(5.dp))
            Label(
                text = exercise.name,
                size = 17.sp,
                weight = FontWeight.Bold,
                maxLines = 2,
            )
            Spacer(Modifier.height(4.dp))
            Row(verticalAlignment = Alignment.Bottom) {
                Label(
                    text = "$done",
                    size = 42.sp,
                    weight = FontWeight.ExtraBold,
                    color = if (complete) Palette.mint else Palette.orange,
                )
                Label(
                    text = "/${exercise.sets}",
                    size = 18.sp,
                    color = Palette.textDim,
                    modifier = Modifier.padding(bottom = 7.dp),
                )
            }
            Label(text = "SÉRIES", size = 9.sp, color = Palette.textDim, letterSpacing = 2.sp)
        }

        Column(
            Modifier
                .align(Alignment.BottomCenter)
                .padding(bottom = 26.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            ActionPill(
                label = if (complete) "REFAZER" else "ABRIR",
                onClick = onOpen,
            )
        }

        if (pendingToSend > 0) {
            Label(
                text = "● $pendingToSend para enviar",
                size = 10.sp,
                color = Palette.amber,
                modifier = Modifier
                    .align(Alignment.TopCenter)
                    .padding(top = 27.dp),
            )
        }
    }
}
