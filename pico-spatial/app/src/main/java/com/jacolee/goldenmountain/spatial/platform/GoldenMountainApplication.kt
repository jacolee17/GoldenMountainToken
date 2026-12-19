package com.jacolee.goldenmountain.spatial.platform

import android.app.Application
import com.jacolee.goldenmountain.spatial.mainApp
import com.pico.spatial.ui.foundation.dsl.SpatialAppScope
import com.pico.spatial.ui.foundation.dsl.launch

/**
 * Spatial app Application entrypoint.
 * Per PICO Spatial SDK 6.3.x docs, `onCreate()` invokes `launch(SpatialAppScope::mainApp)`.
 *
 * TODO(pico-sdk-verify): Confirm exact `launch` extension signature via cached SDK jars / MCP.
 */
class GoldenMountainApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        instance = this
        launch(SpatialAppScope::mainApp)
    }

    companion object {
        @Volatile
        var instance: GoldenMountainApplication? = null
            private set
    }
}
