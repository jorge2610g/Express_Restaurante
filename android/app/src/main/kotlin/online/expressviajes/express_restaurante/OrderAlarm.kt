package online.expressviajes.express_restaurante

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Sonido de pedido nuevo: volumen de alarma al máximo y en bucle, aunque el teléfono esté en vibración. */
class OrderAlarm(private val context: Context, messenger: BinaryMessenger) {
    private val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private var player: MediaPlayer? = null
    private var previousVolume: Int? = null

    init {
        MethodChannel(messenger, "express_restaurante/alarma").setMethodCallHandler { call, result ->
            when (call.method) {
                "play" -> {
                    try {
                        play(call.argument<String>("sound") ?: "campanas", call.argument<Boolean>("loop") ?: false)
                        result.success(true)
                    } catch (e: Exception) {
                        stop()
                        result.error("sonido", e.message, null)
                    }
                }
                "stop" -> {
                    stop()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun play(sound: String, loop: Boolean) {
        stop()
        val stream = AudioManager.STREAM_ALARM
        previousVolume = audio.getStreamVolume(stream)
        try {
            audio.setStreamVolume(stream, audio.getStreamMaxVolume(stream), 0)
        } catch (_: SecurityException) {
            // «No molestar» estricto no deja cambiarlo: suena con el volumen que tenga.
        }
        player = MediaPlayer().apply {
            setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
            setDataSource(context, Uri.parse("android.resource://${context.packageName}/raw/pedido_$sound"))
            isLooping = loop
            if (!loop) setOnCompletionListener { this@OrderAlarm.stop() }
            prepare()
            start()
        }
    }

    fun stop() {
        player?.release()
        player = null
        previousVolume?.let {
            try {
                audio.setStreamVolume(AudioManager.STREAM_ALARM, it, 0)
            } catch (_: SecurityException) {
            }
        }
        previousVolume = null
    }
}
