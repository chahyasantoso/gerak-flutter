package dev.gerak.shop

import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import kotlin.math.abs

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        holdSixty()
    }

    /**
     * Asks for the screen's 60 Hz mode. A 120 Hz screen leaves 8 ms for a frame, and with the 3D
     * shelf in it a frame takes about that long on a mid-range phone: some made it and some came
     * late, so pages moved unevenly. At 60 Hz they come evenly. A screen with no such mode at the
     * size it shows now is left as it is.
     */
    private fun holdSixty() {
        @Suppress("DEPRECATION")
        val display =
            (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) display else windowManager.defaultDisplay)
                ?: return
        val now = display.mode
        val sixty = display.supportedModes.firstOrNull {
            it.physicalWidth == now.physicalWidth &&
                it.physicalHeight == now.physicalHeight &&
                abs(it.refreshRate - 60f) < 1f
        } ?: return
        window.attributes = window.attributes.apply { preferredDisplayModeId = sixty.modeId }
    }
}
