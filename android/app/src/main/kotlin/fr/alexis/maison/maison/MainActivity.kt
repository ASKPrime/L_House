package fr.alexis.maison.maison

import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Utilise la fréquence d'affichage maximale de l'écran (120 Hz sur le Z Flip 6).
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val screen = (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) display else @Suppress("DEPRECATION") windowManager.defaultDisplay) ?: return
            val current = screen.mode
            val best = screen.supportedModes
                .filter { it.physicalWidth == current.physicalWidth && it.physicalHeight == current.physicalHeight }
                .maxByOrNull { it.refreshRate } ?: return
            window.attributes = window.attributes.also { it.preferredDisplayModeId = best.modeId }
        }
    }
}
