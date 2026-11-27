package com.esdras.treino_wear

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.util.Log
import android.view.InputDevice
import android.view.MotionEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Protótipo: coroa giratória (evento de rolagem do Android) e timer de descanso
 * que vibra mesmo com a tela apagada (AlarmManager exato + BroadcastReceiver).
 */
class MainActivity : FlutterActivity() {
    private var rotarySink: EventChannel.EventSink? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        EventChannel(messenger, "treino/rotary").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(args: Any?, sink: EventChannel.EventSink?) { rotarySink = sink }
                override fun onCancel(args: Any?) { rotarySink = null }
            }
        )

        MethodChannel(messenger, "treino/timer").setMethodCallHandler { call, result ->
            when (call.method) {
                "schedule" -> {
                    val seconds = (call.argument<Int>("seconds") ?: 0).toLong()
                    val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
                    val pi = pendingIntent()
                    am.setExactAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        System.currentTimeMillis() + seconds * 1000,
                        pi,
                    )
                    result.success(am.canScheduleExactAlarms())
                }
                "cancel" -> {
                    (getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(pendingIntent())
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun pendingIntent(): PendingIntent = PendingIntent.getBroadcast(
        this, 1, Intent(this, RestTimerReceiver::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    // Coroa/bisel giratório chega como ACTION_SCROLL de fonte ROTARY_ENCODER.
    // Interceptado em dispatchGenericMotionEvent (antes das views, incluindo o FlutterView).
    override fun dispatchGenericMotionEvent(event: MotionEvent): Boolean {
        Log.i("TREINO_WEAR", "generic motion action=${event.action} source=${event.source} scroll=${event.getAxisValue(MotionEvent.AXIS_SCROLL)}")
        if (event.action == MotionEvent.ACTION_SCROLL &&
            event.isFromSource(InputDevice.SOURCE_ROTARY_ENCODER)
        ) {
            val delta = -event.getAxisValue(MotionEvent.AXIS_SCROLL)
            rotarySink?.success(delta.toDouble())
            return true
        }
        return super.dispatchGenericMotionEvent(event)
    }
}
