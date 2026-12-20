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
 * 2. Full Space `Stage` ([ContainerIds.IMMERSIVE_STAGE]) — `StageStyle.Mixed` keeping 100% crisp
 *    real-room passthrough outside our feathered Portal and 100% vivid virtual mountain & sky inside
 *    without OS ceiling/floor progressive fade.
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

        LaunchedEffect(cardConfig.primaryWindow, currentQuotaFraction) {
            portalController.updateMetricWindowAndQuota(cardConfig.primaryWindow, currentQuotaFraction)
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
                            window = cardConfig.primaryWindow,
                            quotaFraction = activeFraction
                        )
                        scope.launch {
                            val openResult = navigator.openStage(
                                ContainerIds.IMMERSIVE_STAGE,
                                StageStyle.Mixed,
                                Bundle(),
                                UpperLimbRenderMode.Default
                            )
                            android.util.Log.i("GoldenMountain", "openStage result=$openResult")
                            navigator.openWindowContainer(
                                ContainerIds.IMMERSIVE_HUD,
                                ContainerIds.IMMERSIVE_HUD,
                                Bundle()
                            )
                        }
                    }
                )
            }
        }
    }

    Stage(id = ContainerIds.IMMERSIVE_STAGE) {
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
                    onToggleMetricWindow = {
                        val nextWindow = portalState.activeWindow.toggled()
                        val snapGroup = demoSource.simulator.snapshotAt(0.0).groups.firstOrNull()
                        val nextFrac = when (nextWindow) {
                            com.jacolee.goldenmountain.spatial.model.PrimaryMetricWindow.FIVE_HOUR ->
                                snapGroup?.sprintFraction?.toFloat() ?: portalState.quotaFraction
                            com.jacolee.goldenmountain.spatial.model.PrimaryMetricWindow.ONE_WEEK ->
                                snapGroup?.weeklyFraction?.toFloat() ?: portalState.quotaFraction
                        }
                        portalController.updateMetricWindowAndQuota(nextWindow, nextFrac)
                    },
                    onCycleDemoScenario = {
                        val all = DemoScenario.entries
                        val next = all[(activeDemoScenario.ordinal + 1) % all.size]
                        demoSource.simulator.scenario = next
                        sharedDemoScenario.value = next
                        val snapGroup = demoSource.simulator.snapshotAt(0.0).groups.firstOrNull()
                        val previewFrac = when (portalState.activeWindow) {
                            com.jacolee.goldenmountain.spatial.model.PrimaryMetricWindow.FIVE_HOUR -> snapGroup?.sprintFraction?.toFloat()
                            com.jacolee.goldenmountain.spatial.model.PrimaryMetricWindow.ONE_WEEK -> snapGroup?.weeklyFraction?.toFloat()
                        }
                        if (previewFrac != null) {
                            portalController.updateQuotaFraction(previewFrac)
                        }
                    },
                    onPeekPortal = {
                        portalController.enterPeekPortalMode()
                    },
                    onExpandVista = {
                        portalController.expandFullVista()
                    },
                    onReplayPortal = {
                        portalController.replayPortalOpening()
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
