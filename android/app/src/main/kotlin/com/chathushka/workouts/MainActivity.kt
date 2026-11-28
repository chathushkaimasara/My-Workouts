package com.chathushka.workouts

import android.content.ComponentCallbacks2
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onTrimMemory(level: Int) {
        super.onTrimMemory(level)
        if (level >= ComponentCallbacks2.TRIM_MEMORY_UI_HIDDEN) {
            // Signal GC to reclaim transient resources when the app goes to the background
            System.gc()
        }
    }
}
