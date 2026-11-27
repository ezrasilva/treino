package com.esdras.treino.wear.domain

/** Um arco do anel: ângulos em graus (0 = direita, 90 = baixo, -90 = topo). */
data class Arc(val startDeg: Float, val sweepDeg: Float)

/**
 * Divide o anel em [count] fatias iguais, separadas por [gapDeg], começando no topo.
 * Com uma fatia só, o anel é contínuo (sem vão).
 */
fun segmentArcs(count: Int, gapDeg: Float = 6f, startDeg: Float = -90f): List<Arc> {
    require(count >= 1) { "o anel precisa de ao menos 1 fatia" }
    val gap = if (count == 1) 0f else gapDeg
    val slice = 360f / count
    return List(count) { i -> Arc(startDeg + i * slice + gap / 2f, slice - gap) }
}

/** Preenchimento (0..1) de cada exercício: séries feitas / séries do plano. */
fun exerciseFills(plan: DayPlan, doneByExercise: Map<Int, Int>): List<Float> =
    plan.exercises.map { ex ->
        if (ex.sets <= 0) 1f
        else ((doneByExercise[ex.exerciseId] ?: 0).toFloat() / ex.sets).coerceIn(0f, 1f)
    }

/** Primeiro exercício ainda incompleto (ou 0 se tudo estiver feito). */
fun nextExerciseIndex(plan: DayPlan, doneByExercise: Map<Int, Int>): Int {
    val i = plan.exercises.indexOfFirst { (doneByExercise[it.exerciseId] ?: 0) < it.sets }
    return if (i >= 0) i else 0
}

/** Séries do exercício: cada fatia vale 1 se já foi feita. */
fun setFills(totalSets: Int, done: Int): List<Float> =
    List(totalSets.coerceAtLeast(1)) { if (it < done) 1f else 0f }
