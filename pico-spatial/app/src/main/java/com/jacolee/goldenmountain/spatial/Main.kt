package com.jacolee.goldenmountain.spatial

import android.os.Bundle
import androidx.compose.foundation.layout.Box
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.jacolee.goldenmountain.spatial.data.DemoQuotaDataSource
import com.jacolee.goldenmountain.spatial.data.DemoScenario
import com.jacolee.goldenmountain.spatial.data.MacBridgeClient
import com.jacolee.goldenmountain.spatial.data.QuotaDataSource
import com.jacolee.goldenmountain.spatial.data.QuotaEngine
import com.jacolee.goldenmountain.spatial.model.AgentProvider
import com.jacolee.goldenmountain.spatial.model.PeakCardConfig
import com.jacolee.goldenmountain.spatial.platform.GoldenMountainApplication
import com.jacolee.goldenmountain.spatial.spatial.PortalSceneController
import com.jacolee.goldenmountain.spatial.spatial.PortalStageScene
import com.jacolee.goldenmountain.spatial.ui.ImmersiveHudPanel
import com.jacolee.goldenmountain.spatial.ui.PeakCardWindow
import com.pico.spatial.ui.design.PicoTheme
import com.pico.spatial.ui.foundation.dsl.Form
import com.pico.spatial.ui.foundation.dsl.Immersion
import com.pico.spatial.ui.foundation.dsl.SpatialAppScope
import com.pico.spatial.ui.foundation.dsl.Stage
import com.pico.spatial.ui.foundation.dsl.WindowContainer
import com.pico.spatial.ui.foundation.dsl.WindowContainerSize
import com.pico.spatial.ui.platform.ability.UpperLimbRenderMode
import com.pico.spatial.ui.platform.containers.LocalSpatialNavigator
import com.pico.spatial.ui.platform.containers.StageStyle
import com.pico.spatial.ui.platform.resize.ContainerResizeType
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.launch

object ContainerIds {
    const val MAIN_CARD = "peak_card_main"
    const val IMMERSIVE_STAGE = "mountain_portal_stage"
    const val IMMERSIVE_HUD = "immersive_hud_panel"
}

/**
 * Root PICO Spatial SDK application graph declaring:
 * 1. Shared Space Planar `WindowContainer` ([ContainerIds.MAIN_CARD]) — default launch container.
 * 2. Full Space `Stage` ([ContainerIds.IMMERSIVE_STAGE]) — `Progressive` immersion + feathered Portal
 *    revealing the 2.5D curved mountain dome.
 * 3. Floating HUD `WindowContainer` ([ContainerIds.IMMERSIVE_HUD]) — coexists inside Full Space.
 *
 * v1 data channel defaults to [DemoQuotaDataSource] per user specification; switch to
 * [MacBridgeClient] from the pairing sheet once `tools/pico-bridge-server.py` is running on Mac.
 */
fun SpatialAppScope.mainApp() {
    val demoSource = DemoQuotaDataSource()
    val bridgeClient = MacBridgeClient(context = GoldenMountainApplication.instance)
    val quotaEngine = QuotaEngine()
    val portalController = PortalSceneController()
    val sharedDemoScenario = MutableStateFlow(DemoScenario.DAYLIGHT_CYCLE)

    val appScope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    WindowContainer(
        id = ContainerIds.MAIN_CARD,
        form = Form.Planar,
        defaultSize = WindowContainerSize(560.dp, 760.dp),
        resizeType = ContainerResizeType.ContentSize,
        enableMaterialBackground = true
    ) {
        val scope = rememberCoroutineScope()
        val navigator = LocalSpatialNavigator.current
        var cardConfig by remember {
            mutableStateOf(
                PeakCardConfig(
                    cardId = ContainerIds.MAIN_CARD,
                    provider = AgentProvider.ANTIGRAVITY
                )
            )
        }
        var activeSource by remember { mutableStateOf<QuotaDataSource>(demoSource) }
        val demoScenario by sharedDemoScenario.collectAsState()
        var latestSnapshot by remember { mutableStateOf(demoSource.simulator.snapshotAt(0.0)) }
        var showPairingSheet by remember { mutableStateOf(false) }

        val portalState by portalController.state.collectAsState()

        LaunchedEffect(activeSource) {
            activeSource.snapshots(pollIntervalMs = 1_000L).collect { snapshot ->
                latestSnapshot = snapshot
            }
        }

        val telemetry = remember(latestSnapshot, cardConfig.provider) {
            quotaEngine.step(
                snapshot = latestSnapshot,
                provider = cardConfig.provider,
                monotonicTimeSeconds = System.nanoTime() / 1_000_000_000.0
            )
        }

        val currentQuotaFraction = when (cardConfig.primaryWindow) {
            com.jacolee.goldenmountain.spatial.model.PrimaryMetricWindow.FIVE_HOUR -> telemetry.displayedSprintFraction
            com.jacolee.goldenmountain.spatial.model.PrimaryMetricWindow.ONE_WEEK -> telemetry.displayedWeeklyFraction
        }.toFloat()

        LaunchedEffect(currentQuotaFraction) {
            portalController.updateQuotaFraction(currentQuotaFraction)
        }

        PicoTheme {
            Box(
                modifier = Modifier.windowConstraints(
                    width = 560.dp,
                    height = 760.dp
                )
            ) {
                PeakCardWindow(
                    config = cardConfig,
                    telemetry = telemetry,
                    sourceMode = activeSource.mode,
                    demoScenario = demoScenario,
                    showPairingSheet = showPairingSheet,
                    bridgeClient = bridgeClient,
                    onConfigChange = { cardConfig = it },
                    onDemoScenarioChange = { next ->
                        sharedDemoScenario.value = next
                        demoSource.simulator.scenario = next
                        activeSource = demoSource
                        latestSnapshot = demoSource.simulator.snapshotAt(0.0)
                    },
                    onTogglePairingSheet = { showPairingSheet = it },
                    onPaired = { session ->
                        activeSource = bridgeClient.asDataSource(session)
                        showPairingSheet = false
                    },
                    onUseDemo = {
                        bridgeClient.disconnect()
                        activeSource = demoSource
                        showPairingSheet = false
                    },
                    onEnterImmersive = {
                        val activeFraction = when (cardConfig.primaryWindow) {
                            com.jacolee.goldenmountain.spatial.model.PrimaryMetricWindow.FIVE_HOUR -> telemetry.displayedSprintFraction
                            com.jacolee.goldenmountain.spatial.model.PrimaryMetricWindow.ONE_WEEK -> telemetry.displayedWeeklyFraction
                        }.toFloat()
                        portalController.beginEnterImmersive(
                            peak = cardConfig.peak,
                            style = cardConfig.renderStyle,
                            quotaFraction = activeFraction
                        )
                        scope.launch {
                            val openResult = navigator.openStage(
                                ContainerIds.IMMERSIVE_STAGE,
                                StageStyle.Progressive,
                                Bundle(),
                                UpperLimbRenderMode.Default
                            )
                            android.util.Log.i("GoldenMountain", "openStage result=$openResult")
                            navigator.openWindowContainer(
                                ContainerIds.IMMERSIVE_HUD,
                                ContainerIds.IMMERSIVE_HUD,
                                Bundle()
                            )
                            // Smoothly animate aperture bloom: feathered Portal -> expansive 2.5D curved dome
                            val steps = 40
                            for (i in 0..steps) {
                                portalController.applyExpansionProgress(i.toFloat() / steps)
                                delay(24L)
                            }
                        }
                    }
                )
            }
        }
    }

    Stage(
        id = ContainerIds.IMMERSIVE_STAGE,
        immersion = Immersion(default = 55, min = 0, max = 100)
    ) {
        val portalState by portalController.state.collectAsState()
        PicoTheme {
            PortalStageScene(
                state = portalState,
                controller = portalController
            )
        }
    }

    WindowContainer(
        id = ContainerIds.IMMERSIVE_HUD,
        form = Form.Planar,
        defaultSize = WindowContainerSize(640.dp, 380.dp),
        resizeType = ContainerResizeType.ContentSize,
        enableMaterialBackground = true
    ) {
        val navigator = LocalSpatialNavigator.current
        val portalState by portalController.state.collectAsState()
        val activeDemoScenario by sharedDemoScenario.collectAsState()
        PicoTheme {
            Box(
                modifier = Modifier.windowConstraints(width = 640.dp, height = 380.dp)
            ) {
                ImmersiveHudPanel(
                    state = portalState,
                    demoScenarioZh = activeDemoScenario.zhName,
                    onCycleDemoScenario = {
                        val all = DemoScenario.entries
                        val next = all[(activeDemoScenario.ordinal + 1) % all.size]
                        demoSource.simulator.scenario = next
                        sharedDemoScenario.value = next
                        val previewFrac = demoSource.simulator.snapshotAt(0.0).groups.firstOrNull()?.sprintFraction?.toFloat()
                        if (previewFrac != null) {
                            portalController.updateQuotaFraction(previewFrac)
                        }
                    },
                    onSelectPeak = { peak ->
                        portalController.selectPeakAndStyle(peak, portalState.activeStyle)
                    },
                    onSelectStyle = { style ->
                        portalController.selectPeakAndStyle(portalState.activePeak, style)
                    },
                    onImmersionChange = { immersion ->
                        portalController.setStageImmersionManual(immersion)
                    },
                    onGlassTierChange = { tier ->
                        portalController.setGlassTier(tier)
                    },
                    onExitImmersive = {
                        portalController.exitImmersive()
                        appScope.launch {
                            navigator.closeStage()
                            navigator.closeWindowContainer()
                        }
                    }
                )
            }
        }
    }
}
