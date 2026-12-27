package com.taskclash.bigg_boss_task_clash

import android.media.AudioAttributes
import android.media.SoundPool
import android.os.Build
import android.os.Bundle
import android.speech.tts.TextToSpeech
import android.view.WindowManager
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class MainActivity : FlutterActivity(), TextToSpeech.OnInitListener {
    private val channelName = "com.taskclash/audio"
    private var soundPool: SoundPool? = null
    private val soundIds = mutableMapOf<String, Int>()
    private var tts: TextToSpeech? = null
    private var ttsReady = false

    private val sfxNames = listOf(
        "tap",
        "countdown",
        "task_on",
        "shove",
        "hit",
        "power_bass",
        "power_emp",
        "power_magnet",
        "ko_evict",
        "victory"
    )

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val lp = window.attributes
            lp.layoutInDisplayCutoutMode =
                WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            window.attributes = lp
        }
        applyImmersiveMode()
        initAudio()
    }

    private fun initAudio() {
        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_GAME)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        soundPool = SoundPool.Builder()
            .setMaxStreams(10)
            .setAudioAttributes(attrs)
            .build()

        // Load bundled WAV SFX directly from Flutter assets
        val assetManager = assets
        for (name in sfxNames) {
            try {
                val afd = assetManager.openFd("flutter_assets/assets/audio/$name.wav")
                soundIds[name] = soundPool?.load(afd, 1) ?: 0
                afd.close()
            } catch (_: Exception) {
                // Skip safely if asset missing
            }
        }

        // Initialize built-in Android TextToSpeech for character catchphrases
        try {
            tts = TextToSpeech(applicationContext, this)
        } catch (_: Exception) {
            ttsReady = false
        }
    }

    override fun onInit(status: Int) {
        if (status == TextToSpeech.SUCCESS) {
            val indiaLocale = Locale("en", "IN")
            val result = tts?.setLanguage(indiaLocale)
            if (result == TextToSpeech.LANG_MISSING_DATA || result == TextToSpeech.LANG_NOT_SUPPORTED) {
                tts?.setLanguage(Locale.US)
            }
            ttsReady = true
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "playSfx" -> {
                        val name = call.argument<String>("name") ?: ""
                        val vol = (call.argument<Double>("volume") ?: 1.0).toFloat().coerceIn(0f, 1f)
                        val id = soundIds[name]
                        if (id != null && id != 0) {
                            soundPool?.play(id, vol, vol, 1, 0, 1.0f)
                        }
                        result.success(null)
                    }
                    "speak" -> {
                        val text = call.argument<String>("text") ?: ""
                        val pitch = (call.argument<Double>("pitch") ?: 1.0).toFloat().coerceIn(0.6f, 1.8f)
                        val rate = (call.argument<Double>("rate") ?: 1.08).toFloat().coerceIn(0.6f, 1.6f)
                        if (ttsReady && text.isNotEmpty()) {
                            tts?.setPitch(pitch)
                            tts?.setSpeechRate(rate)
                            tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "bb_${System.nanoTime()}")
                        }
                        result.success(null)
                    }
                    "stopVoice" -> {
                        tts?.stop()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onResume() {
        super.onResume()
        applyImmersiveMode()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) {
            applyImmersiveMode()
        }
    }

    override fun onDestroy() {
        soundPool?.release()
        soundPool = null
        tts?.stop()
        tts?.shutdown()
        tts = null
        super.onDestroy()
    }

    private fun applyImmersiveMode() {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        val controller = WindowInsetsControllerCompat(window, window.decorView)
        controller.systemBarsBehavior =
            WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        controller.hide(WindowInsetsCompat.Type.systemBars())
    }
}
