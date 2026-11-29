package com.esdras.treino.wear.ui.screens

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.esdras.treino.wear.domain.Geometry
import com.esdras.treino.wear.domain.PlanExercise
import com.esdras.treino.wear.domain.Stepper
import com.esdras.treino.wear.domain.kgTextSize
import com.esdras.treino.wear.domain.setFills
import com.esdras.treino.wear.ui.components.ActionPill
import com.esdras.treino.wear.ui.components.CurvedTop
import com.esdras.treino.wear.ui.components.Label
import com.esdras.treino.wear.ui.components.SegmentRing
import com.esdras.treino.wear.ui.components.crown
import com.esdras.treino.wear.ui.theme.Palette

enum class Field { Kg, Reps, Rir }

/**
 * Registro de uma série. O anel mostra as séries do exercício (verde = feita, contorno =
 * a atual). O nome do exercício acompanha a curva do topo. A coroa ajusta o campo ativo;
 * tocar num valor troca o campo.
 */
@Composable
fun LoggerScreen(
    exercise: PlanExercise,
    setsDone: Int,
    kg: Double,
    reps: Int,
    rir: Int,
    side: String?,
    field: Field,
    onKg: (Double) -> Unit,
    onReps: (Int) -> Unit,
    onRir: (Int) -> Unit,
    onSide: () -> Unit,
    onField: (Field) -> Unit,
    onLog: () -> Unit,
    onBack: () -> Unit,
) {
    BackHandler(onBack = onBack)

    Box(
        Modifier
            .fillMaxSize()
            .background(Palette.black)
            .crown { d ->
                when (field) {
                    Field.Kg -> onKg(Stepper.addKg(kg, d))
                    Field.Reps -> onReps(Stepper.addReps(reps, d))
                    Field.Rir -> onRir(Stepper.addRir(rir, d))
                }
            },
    ) {
        SegmentRing(
            fills = setFills(exercise.sets, setsDone),
            selected = setsDone.takeIf { it < exercise.sets },
            modifier = Modifier.fillMaxSize(),
        )

        CurvedTop(exercise.name.uppercase())

        Column(
            modifier = Modifier
                .align(Alignment.Center)
                .offset(y = (-30).dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            ValueRow(
                text = Stepper.formatKg(kg),
                unit = "KG",
                size = kgTextSize(Stepper.formatKg(kg)).sp,
                barHeight = 28.dp,
                active = field == Field.Kg,
                onClick = { onField(Field.Kg) },
            )
            ValueRow(
                text = "$reps",
                unit = "REPS",
                size = 22.sp,
                barHeight = 16.dp,
                active = field == Field.Reps,
                onClick = { onField(Field.Reps) },
            )
            ValueRow(
                text = Stepper.formatRir(rir),
                unit = "RIR",
                size = 18.sp,
                barHeight = 14.dp,
                active = field == Field.Rir,
                onClick = { onField(Field.Rir) },
            )
            // Alvo da semana (faixa e RIR) e, nos unilaterais, o lado (toque troca).
            val target = listOfNotNull(
                exercise.targetReps?.let { "ALVO $it" },
                exercise.targetRir?.let { "RIR $it" },
            ).joinToString(" · ")
            if (side != null) {
                Label(
                    text = if (side == "left") "◀ ESQUERDO" else "DIREITO ▶",
                    size = 10.sp,
                    weight = FontWeight.Bold,
                    color = Palette.orange,
                    letterSpacing = 1.sp,
                    modifier = Modifier.width(124.dp).clickable(onClick = onSide),
                )
            }
            if (target.isNotEmpty()) {
                Label(
                    text = target,
                    size = 9.sp,
                    color = Palette.textDim,
                    letterSpacing = 0.5.sp,
                    modifier = Modifier.width(124.dp),
                )
            }
        }

        ActionPill(
            label = "REGISTRAR",
            onClick = onLog,
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .padding(bottom = Geometry.PILL_BOTTOM_DP.dp),
        )
    }
}

/**
 * Linha de valor: marcador laranja à esquerda quando ativo, número grande no meio e
 * unidade pequena à direita. A largura é FIXA, então a linha não encolhe nem cresce
 * quando o número muda de tamanho ("34,5" -> "100").
 */
@Composable
private fun ValueRow(
    text: String,
    unit: String,
    size: TextUnit,
    barHeight: Dp,
    active: Boolean,
    onClick: () -> Unit,
) {
    Row(
        modifier = Modifier
            .width(124.dp)
            .clickable(onClick = onClick),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(
            Modifier
                .width(4.dp)
                .height(barHeight)
                .clip(CircleShape)
                .background(if (active) Palette.orange else Color.Transparent),
        )
        Label(
            text = text,
            size = size,
            weight = FontWeight.ExtraBold,
            color = if (active) Palette.text else Palette.textDim,
            modifier = Modifier.weight(1f),
        )
        Label(
            text = unit,
            size = 9.sp,
            color = if (active) Palette.orange else Palette.textDim,
            letterSpacing = 1.sp,
            modifier = Modifier.width(30.dp),
        )
    }
}
