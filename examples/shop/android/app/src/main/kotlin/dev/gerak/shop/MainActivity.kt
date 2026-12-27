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
     * Asks for the screen's 60 Hz mode. The heaviest part of a toy page move takes more than the
     * 8.3 ms that a 120 Hz screen leaves for a frame, even on a mid-range phone's fast cores, so
     * 60 Hz is the pace the shop can keep. A screen with no such mode at the size it shows now is
     * left as it is.
     *
     * A phone may still go to 120 as it is touched: gerak_flutter's SteadyBinding keeps the pace then.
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
