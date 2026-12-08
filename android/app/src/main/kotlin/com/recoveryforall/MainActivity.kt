// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

package com.recoveryforall

import android.content.Intent
import android.os.Build
import android.os.Bundle
import androidx.activity.enableEdgeToEdge
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import com.recoveryforall.StepCounterForegroundService
import com.recoveryforall.atlas.AtlasChannelAdapter
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    companion object {
        const val STEP_COUNTER_CHANNEL = "com.recoveryforall/step_counter"
    }

    // Created in onCreate so the SAF tree picker launcher is registered
    // before the activity starts; attached to the engine below.
    private lateinit var sharedGgufStoreChannel: SharedGgufStoreChannel

    override fun onCreate(savedInstanceState: Bundle?) {
        // Layer 2 (Android 12+ SplashScreen API): install BEFORE super.onCreate
        // so the platform splash shows from process start and auto-dismisses
        // on Flutter's first frame. No keep-on-screen condition and no exit
        // animation: the Flutter SplashScreen widget owns the branded launch
        // experience after the first frame.
        installSplashScreen()
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
        sharedGgufStoreChannel = SharedGgufStoreChannel(this)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        setupStepCounterChannel(flutterEngine)
        sharedGgufStoreChannel.attach(flutterEngine.dartExecutor.binaryMessenger)
        AtlasChannelAdapter.setup(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    private fun setupStepCounterChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, STEP_COUNTER_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "startForegroundService" -> {
                    val intent = Intent(this, StepCounterForegroundService::class.java)
                    intent.action = StepCounterForegroundService.ACTION_START
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startForegroundService(intent)
                    } else {
                        startService(intent)
                    }
                    result.success(true)
                }
                "stopForegroundService" -> {
                    val intent = Intent(this, StepCounterForegroundService::class.java)
                    intent.action = StepCounterForegroundService.ACTION_STOP
                    startService(intent)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }
}
