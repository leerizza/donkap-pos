package id.donkap.pos

import android.media.AudioManager
import android.media.ToneGenerator
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var tone: ToneGenerator? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        volumeControlStream = AudioManager.STREAM_MUSIC
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "id.donkap.pos/beep")
            .setMethodCallHandler { call, result ->
                if (call.method == "play") {
                    playBeep()
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun playBeep() {
        // ToneGenerator throws when the phone has no free audio track; a missing
        // beep must not interrupt the sale.
        val generator = tone ?: try {
            ToneGenerator(AudioManager.STREAM_MUSIC, ToneGenerator.MAX_VOLUME).also { tone = it }
        } catch (e: RuntimeException) {
            return
        }
        generator.stopTone()
        generator.startTone(ToneGenerator.TONE_PROP_BEEP)
    }

    override fun onDestroy() {
        tone?.release()
        tone = null
        super.onDestroy()
    }
}
