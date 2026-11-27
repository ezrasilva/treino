package com.esdras.treino.wear

import android.os.Bundle
import android.view.HapticFeedbackConstants
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import com.esdras.treino.wear.data.QueueStore
import com.esdras.treino.wear.data.SamplePlans
import com.esdras.treino.wear.domain.SetLogged
import com.esdras.treino.wear.domain.nextExerciseIndex
import com.esdras.treino.wear.ui.screens.Field
import com.esdras.treino.wear.ui.screens.HomeScreen
import com.esdras.treino.wear.ui.screens.LoggerScreen
import com.esdras.treino.wear.ui.screens.RestScreen
import java.time.LocalDate
import java.util.UUID

class MainActivity : ComponentActivity() {
    private val store by lazy { QueueStore(applicationContext) }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent { TreinoApp(store) }
    }
}

private sealed interface Screen {
    data object Home : Screen
    data class Logger(val index: Int) : Screen
    data class Rest(val index: Int, val endAt: Long, val totalMs: Long) : Screen
}

@Composable
private fun TreinoApp(store: QueueStore) {
    val context = LocalContext.current
    val view = LocalView.current

    val today = remember { LocalDate.now() }
    val dateKey = today.toString() // yyyy-MM-dd
    val todaysPlan = remember { SamplePlans.forDay(today.dayOfWeek) }
    val plan = todaysPlan ?: SamplePlans.superiorA // dia de descanso: deixa treinar mesmo assim

    var done by remember { mutableStateOf(store.setsDoneByExercise(dateKey)) }
    var pending by remember { mutableIntStateOf(store.pendingCount()) }
    var selected by remember { mutableIntStateOf(nextExerciseIndex(plan, done)) }
    var screen by remember { mutableStateOf<Screen>(Screen.Home) }

    fun refresh() {
        done = store.setsDoneByExercise(dateKey)
        pending = store.pendingCount()
    }

    when (val s = screen) {
        Screen.Home -> HomeScreen(
            plan = plan,
            doneByExercise = done,
            selected = selected,
            pendingToSend = pending,
            freeDay = todaysPlan == null,
            onSelect = { selected = it },
            onOpen = { screen = Screen.Logger(selected) },
        )

        is Screen.Logger -> {
            val ex = plan.exercises[s.index]
            val last = remember(s.index) { store.lastSet(ex.exerciseId) }
            var kg by remember(s.index) { mutableDoubleStateOf(last?.first ?: 20.0) }
            var reps by remember(s.index) { mutableIntStateOf(last?.second ?: 10) }
            var field by remember(s.index) { mutableStateOf(Field.Kg) }
            val setsDone = done[ex.exerciseId] ?: 0

            LoggerScreen(
                exercise = ex,
                setsDone = setsDone,
                kg = kg,
                reps = reps,
                field = field,
                onKg = { kg = it },
                onReps = { reps = it },
                onField = { field = it },
                onBack = { screen = Screen.Home },
                onLog = {
                    store.add(
                        SetLogged(
                            uuid = UUID.randomUUID().toString(),
                            date = dateKey,
                            exerciseId = ex.exerciseId,
                            setIndex = setsDone + 1,
                            reps = reps,
                            weightKg = kg,
                            loggedAt = System.currentTimeMillis(),
                        ),
                    )
                    refresh()
                    view.performHapticFeedback(HapticFeedbackConstants.CONFIRM)

                    if (setsDone + 1 >= ex.sets) {
                        // Exercício completo: volta ao anel, já no próximo pendente.
                        selected = nextExerciseIndex(plan, done)
                        screen = Screen.Home
                    } else {
                        val total = BuildConfig.REST_SECONDS * 1000L
                        val endAt = System.currentTimeMillis() + total
                        RestTimer.schedule(context, endAt)
                        screen = Screen.Rest(s.index, endAt, total)
                    }
                },
            )
        }

        is Screen.Rest -> {
            val ex = plan.exercises[s.index]
            val next = (done[ex.exerciseId] ?: 0) + 1
            RestScreen(
                endAtMillis = s.endAt,
                totalMillis = s.totalMs,
                nextLabel = "série $next de ${ex.sets}",
                onAdjustSeconds = { delta ->
                    val newEnd = (s.endAt + delta * 1000L).coerceAtLeast(System.currentTimeMillis() + 1000)
                    RestTimer.schedule(context, newEnd)
                    screen = s.copy(endAt = newEnd, totalMs = maxOf(s.totalMs, newEnd - System.currentTimeMillis()))
                },
                onFinished = { screen = Screen.Logger(s.index) },
                onSkip = {
                    RestTimer.cancel(context)
                    screen = Screen.Logger(s.index)
                },
            )
        }
    }
}
