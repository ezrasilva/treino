package com.esdras.treino.wear.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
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
import com.esdras.treino.wear.domain.Geometry
import com.esdras.treino.wear.ui.components.ActionPill
import com.esdras.treino.wear.ui.components.CurvedTop
import com.esdras.treino.wear.ui.components.Label
import com.esdras.treino.wear.ui.components.SegmentRing
import com.esdras.treino.wear.ui.theme.Palette

/**
 * Ainda não chegou o plano do celular. O relógio NÃO inventa um plano: os ids dos exercícios
 * têm que ser os do banco do celular, senão a série iria para o exercício errado.
 */
@Composable
fun NoPlanScreen(onRetry: () -> Unit) {
    Box(
        Modifier
            .fillMaxSize()
            .background(Palette.black),
    ) {
        SegmentRing(fills = listOf(0f), modifier = Modifier.fillMaxSize())
        CurvedTop("SEM PLANO")

        Column(
            modifier = Modifier
                .align(Alignment.Center)
                .offset(y = (-23).dp)
                .widthIn(max = 112.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Label(
                text = "Abra o app Treino no celular",
                size = 14.sp,
                weight = FontWeight.Bold,
                maxLines = 3,
            )
            Label(
                text = "para trazer o plano de treino",
                size = 11.sp,
                color = Palette.textDim,
                maxLines = 2,
                modifier = Modifier.padding(top = 4.dp),
            )
        }

        ActionPill(
            label = "ATUALIZAR",
            onClick = onRetry,
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .padding(bottom = Geometry.PILL_BOTTOM_DP.dp),
        )
    }
}
