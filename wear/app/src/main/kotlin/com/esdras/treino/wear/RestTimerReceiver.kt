package com.esdras.treino.wear

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.VibratorManager
import android.util.Log

/**
 * Fim do descanso. Roda mesmo com o app em segundo plano e a tela apagada,
 * porque quem dispara é o alarme exato do sistema, e não um timer do app.
 */
class RestTimerReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val wake = (context.getSystemService(Context.POWER_SERVICE) as PowerManager)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "treino:rest")
        wake.acquire(3_000)
        Log.i("TREINO_WEAR", "descanso terminou: vibrando")
        RestTimer.buzz(context)
    }
}

object RestTimer {
    private fun pending(context: Context): PendingIntent = PendingIntent.getBroadcast(
        context, 1, Intent(context, RestTimerReceiver::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    /** Agenda a vibração para [endAtMillis] (relógio de parede). */
    fun schedule(context: Context, endAtMillis: Long) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, endAtMillis, pending(context))
    }

    fun cancel(context: Context) {
        (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(pending(context))
    }

    /** Três pulsos fortes: "volte à série". */
    fun buzz(context: Context) {
        val vm = context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
        vm.defaultVibrator.vibrate(
            VibrationEffect.createWaveform(longArrayOf(0, 350, 150, 350, 150, 500), -1),
        )
    }
}
