package com.jacolee.goldenmountain.spatial.data

import com.jacolee.goldenmountain.spatial.model.QuotaSnapshot
import com.jacolee.goldenmountain.spatial.model.TelemetrySourceMode
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.isActive
import kotlin.coroutines.coroutineContext

/**
 * Unified telemetry source boundary. v1 defaults to [DemoQuotaDataSource];
 * swap to [MacBridgeClient] once paired with `tools/pico-bridge-server.py`.
 */
interface QuotaDataSource {
    val mode: TelemetrySourceMode
    fun snapshots(pollIntervalMs: Long = 1_000L): Flow<QuotaSnapshot>
}

class DemoQuotaDataSource(
    val simulator: DemoQuotaSimulator = DemoQuotaSimulator()
) : QuotaDataSource {
    override val mode: TelemetrySourceMode = TelemetrySourceMode.DEMO_SIMULATION

    override fun snapshots(pollIntervalMs: Long): Flow<QuotaSnapshot> = flow {
        val startNanos = System.nanoTime()
        while (coroutineContext.isActive) {
            val elapsed = (System.nanoTime() - startNanos) / 1_000_000_000.0
            emit(simulator.snapshotAt(elapsed))
            delay(pollIntervalMs.coerceAtLeast(250L))
        }
    }
}
