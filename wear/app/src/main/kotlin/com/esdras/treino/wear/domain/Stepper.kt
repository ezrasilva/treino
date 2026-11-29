package com.esdras.treino.wear.domain

import java.util.Locale
import kotlin.math.abs

/** Ajuste de carga e repetições pela coroa. */
object Stepper {
    const val KG_STEP = 2.5
    const val MAX_KG = 500.0
    const val MAX_REPS = 100

    fun addKg(kg: Double, detents: Int): Double =
        (kg + detents * KG_STEP).coerceIn(0.0, MAX_KG)

    fun addReps(reps: Int, detents: Int): Int = (reps + detents).coerceIn(1, MAX_REPS)

    /** RIR de 0 a 4; [RIR_UNSET] (-1) = não informado (o padrão, para não gravar sem querer). */
    const val RIR_UNSET = -1
    const val MAX_RIR = 4

    fun addRir(rir: Int, detents: Int): Int = (rir + detents).coerceIn(RIR_UNSET, MAX_RIR)

    fun formatRir(rir: Int): String = if (rir == RIR_UNSET) "—" else rir.toString()

    fun rirOrNull(rir: Int): Int? = if (rir == RIR_UNSET) null else rir

    /** Depois de registrar um lado, o próximo sugerido é o outro (esquerdo primeiro). */
    fun otherSide(side: String): String = if (side == "left") "right" else "left"

    /** "60" ou "62,5": só mostra decimal quando existe (pt-BR). */
    fun formatKg(kg: Double): String =
        if (kg % 1.0 == 0.0) kg.toInt().toString()
        else String.format(Locale.US, "%.1f", kg).replace('.', ',')
}

/**
 * Converte o que a coroa entrega (pixels de rolagem, em fração) em "cliques" inteiros,
 * guardando o resto para o próximo evento. Um clique = [pixelsPerDetent].
 */
class DetentAccumulator(private val pixelsPerDetent: Float) {
    private var rest = 0f

    /** Devolve quantos cliques (com sinal) completaram com este movimento. */
    fun add(pixels: Float): Int {
        rest += pixels
        val detents = (rest / pixelsPerDetent).toInt() // trunca em direção a zero
        rest -= detents * pixelsPerDetent
        return detents
    }

    fun reset() { rest = 0f }

    init {
        require(pixelsPerDetent > 0f)
    }
}

/** Tempo de descanso: "1:30". */
fun formatClock(totalSeconds: Int): String {
    val s = abs(totalSeconds)
    return "%d:%02d".format(s / 60, s % 60)
}

/** Limites do descanso aceitos pelo app (os mesmos do celular). */
const val MIN_REST_SECONDS = 10
const val MAX_REST_SECONDS = 600

fun clampRest(seconds: Int): Int = seconds.coerceIn(MIN_REST_SECONDS, MAX_REST_SECONDS)
