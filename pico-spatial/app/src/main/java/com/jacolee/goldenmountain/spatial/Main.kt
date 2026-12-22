package com.jacolee.goldenmountain.spatial

import android.os.Bundle
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.jacolee.goldenmountain.spatial.data.DemoQuotaDataSource
import com.jacolee.goldenmountain.spatial.data.DemoScenario
import com.jacolee.goldenmountain.spatial.data.MacBridgeClient
import com.jacolee.goldenmountain.spatial.data.QuotaDataSource
import com.jacolee.goldenmountain.spatial.data.QuotaEngine
import com.jacolee.goldenmountain.spatial.model.AgentProvider
import com.jacolee.goldenmountain.spatial.model.MountainRenderStyle
import com.jacolee.goldenmountain.spatial.model.PeakCardConfig
import com.jacolee.goldenmountain.spatial.model.PrimaryMetricWindow
import com.jacolee.goldenmountain.spatial.platform.GoldenMountainApplication
import com.jacolee.goldenmountain.spatial.spatial.PortalSceneController
import com.jacolee.goldenmountain.spatial.spatial.PortalStageScene
import com.jacolee.goldenmountain.spatial.spatial.PortalVolumeScene
import com.jacolee.goldenmountain.spatial.ui.ImmersiveHudPanel
import com.jacolee.goldenmountain.spatial.ui.PeakCardWindow
import com.pico.spatial.ui.design.PicoTheme
import com.pico.spatial.ui.design.Text
import com.pico.spatial.ui.design.windows.Toolbar
import com.pico.spatial.ui.foundation.dsl.DefaultWindowContainer
import com.pico.spatial.ui.foundation.dsl.Form
import com.pico.spatial.ui.foundation.dsl.SpatialAppScope
import com.pico.spatial.ui.foundation.dsl.Stage
import com.pico.spatial.ui.foundation.dsl.WindowContainer
import com.pico.spatial.ui.foundation.dsl.WindowContainerSize
import com.pico.spatial.ui.foundation.dsl.WorldScale
import com.pico.spatial.ui.platform.LengthUnit
import com.pico.spatial.ui.platform.LocalPhysicalLengthConverter
import com.pico.spatial.ui.platform.ability.UpperLimbRenderMode
import com.pico.spatial.ui.platform.containers.LocalSpatialNavigator
import com.pico.spatial.ui.platform.containers.StageStyle
import com.pico.spatial.ui.platform.resize.ContainerResizeType
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.launch
import kotlin.math.roundToInt

object ContainerIds {
    const val MAIN_CARD = "Default"
    const val IMMERSIVE_VOLUME = "mountain_panorama_volume"
    const val IMMERSIVE_STAGE = "mountain_portal_stage"
    const val IMMERSIVE_HUD = "immersive_hud_panel"
}

private val CARD_WIDTH = 400.dp
private val CARD_HEIGHT = 560.dp
private val VOLUME_WIDTH = 2200.dp
private val VOLUME_HEIGHT = 1500.dp
private val VOLUME_DEPTH = 1000.dp

/**
 * Root PICO Spatial SDK 6.3.4 application graph engineered as a **true Shared Space app**:
 * 1. **`DefaultWindowContainer`** (`400dp × 560dp` Planar Shared Space) — single frameless
 *    macOS-parity glass mountain card; pinch anywhere to summon PICO's native `Subwindow` menu.
 * 2. **Shared Space Volumetric Panorama (`Form.Volumetric`, [ContainerIds.IMMERSIVE_VOLUME])** —
 *    expands the peak into a 6-layer feathered 3D curved diorama right inside Shared Space
 *    alongside all other OS 6 apps, controlled via a floating PICO `Toolbar`.
 * 3. **Optional Full Space Stage (`StageStyle.Mixed`, [ContainerIds.IMMERSIVE_STAGE])** +
 *    [ContainerIds.IMMERSIVE_HUD] — 30m panoramic vista inside physical `swan` camera `farClip`.
 */
fun SpatialAppScope.mainApp() {
    val demoSource = DemoQuotaDataSource()
    val bridgeClient = MacBridgeClient(context = GoldenMountainApplication.instance)
    val quotaEngine = QuotaEngine()
    val portalController = PortalSceneController()
    val sharedDemoScenario = MutableStateFlow(DemoScenario.DAYLIGHT_CYCLE)
    val sharedCardConfig = MutableStateFlow(
        PeakCardConfig(
            cardId = ContainerIds.MAIN_CARD,
            provider = AgentProvider.ANTIGRAVITY
        )
    )

    val appScope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    // 1. Default Shared Space Planar launch container (frameless macOS Tall Card)
    DefaultWindowContainer {
        val scope = rememberCoroutineScope()
        val navigator = LocalSpatialNavigator.current
        val cardConfig by sharedCardConfig.collectAsState()
        var activeSource by remember { mutableStateOf<QuotaDataSource>(demoSource) }
        val demoScenario by sharedDemoScenario.collectAsState()
        var latestSnapshot by remember { mutableStateOf(demoSource.simulator.snapshotAt(0.0)) }
        var showPairingSheet by remember { mutableStateOf(false) }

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
            PrimaryMetricWindow.FIVE_HOUR -> telemetry.displayedSprintFraction
            PrimaryMetricWindow.ONE_WEEK -> telemetry.displayedWeeklyFraction
        }.toFloat()

        LaunchedEffect(cardConfig.peak, cardConfig.renderStyle) {
            portalController.selectPeakAndStyle(cardConfig.peak, cardConfig.renderStyle)
        }
        LaunchedEffect(cardConfig.primaryWindow, currentQuotaFraction) {
            portalController.updateMetricWindowAndQuota(cardConfig.primaryWindow, currentQuotaFraction)
        }

        PicoTheme {
            Box(
                modifier = Modifier.windowConstraints(
                    width = CARD_WIDTH,
                    height = CARD_HEIGHT
                )
            ) {
                PeakCardWindow(
                    config = cardConfig,
                    telemetry = telemetry,
                    sourceMode = activeSource.mode,
                    demoScenario = demoScenario,
                    showPairingSheet = showPairingSheet,
                    bridgeClient = bridgeClient,
                    onConfigChange = { next ->
                        sharedCardConfig.value = next
                    },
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
                    onEnterSharedImmersive = {
                        portalController.beginEnterSharedVolume(
                            peak = cardConfig.peak,
                            style = cardConfig.renderStyle,
                            window = cardConfig.primaryWindow,
                            quotaFraction = currentQuotaFraction
                        )
                        navigator.openWindowContainer(
                            ContainerIds.IMMERSIVE_VOLUME,
                            ContainerIds.IMMERSIVE_VOLUME,
                            Bundle()
                        )
                    },
                    onEnterFullStage = {
                        portalController.beginEnterImmersive(
                            peak = cardConfig.peak,
                            style = cardConfig.renderStyle,
                            window = cardConfig.primaryWindow,
                            quotaFraction = currentQuotaFraction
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

    // 2. Shared Space Volumetric 3D curved mountain diorama (coexists with all other Shared Space apps!)
    WindowContainer(
        id = ContainerIds.IMMERSIVE_VOLUME,
        form = Form.Volumetric,
        defaultSize = WindowContainerSize(
            width = VOLUME_WIDTH,
            height = VOLUME_HEIGHT,
            depth = VOLUME_DEPTH
        ),
        resizeType = ContainerResizeType.ContentSize,
        worldScale = WorldScale.Fixed,
        enableMaterialBackground = false
    ) {
        val scope = rememberCoroutineScope()
        val navigator = LocalSpatialNavigator.current
        val converter = LocalPhysicalLengthConverter.current
        val widthMeters = converter.dpToLength(VOLUME_WIDTH, LengthUnit.Meters)
        val heightMeters = converter.dpToLength(VOLUME_HEIGHT, LengthUnit.Meters)
        val depthMeters = converter.dpToLength(VOLUME_DEPTH, LengthUnit.Meters)
        val portalState by portalController.state.collectAsState()
        val activeDemoScenario by sharedDemoScenario.collectAsState()
        val quotaPct = (portalState.quotaFraction * 100f).roundToInt().coerceIn(0, 100)

        PicoTheme {
            Box(
                modifier = Modifier.windowConstraints(
                    width = VOLUME_WIDTH,
                    height = VOLUME_HEIGHT,
                    depth = VOLUME_DEPTH
                )
            ) {
                PortalVolumeScene(
                    state = portalState,
                    controller = portalController,
                    widthMeters = widthMeters,
                    heightMeters = heightMeters,
                    depthMeters = depthMeters,
                    modifier = Modifier.fillMaxSize()
                )

                Toolbar(cornerSize = 36.dp) {
                    Row(
                        modifier = Modifier.padding(horizontal = 14.dp, vertical = 8.dp),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        VolumeToolbarPill(
                            text = portalState.activePeak.zhName,
                            accent = Color(0xFFFFB84D)
                        ) {
                            val nextPeak = portalState.activePeak.next()
                            sharedCardConfig.value = sharedCardConfig.value.copy(peak = nextPeak)
                            portalController.selectPeakAndStyle(nextPeak, portalState.activeStyle)
                        }
                        VolumeToolbarPill(
                            text = "${portalState.activeStyle.code} ${portalState.activeStyle.zhName}",
                            accent = Color(0xFF93C5FD)
                        ) {
                            val styles = MountainRenderStyle.entries
                            val nextStyle = styles[(portalState.activeStyle.ordinal + 1) % styles.size]
                            sharedCardConfig.value = sharedCardConfig.value.copy(renderStyle = nextStyle)
                            portalController.selectPeakAndStyle(portalState.activePeak, nextStyle)
                        }
                        VolumeToolbarPill(
                            text = "${portalState.activeWindow.id} · $quotaPct%",
                            accent = Color(0xFFFFE5AE)
                        ) {
                            val nextWin = portalState.activeWindow.toggled()
                            sharedCardConfig.value = sharedCardConfig.value.copy(primaryWindow = nextWin)
                            val snapGroup = demoSource.simulator.snapshotAt(0.0).groups.firstOrNull()
                            val nextFrac = when (nextWin) {
                                PrimaryMetricWindow.FIVE_HOUR -> snapGroup?.sprintFraction?.toFloat() ?: portalState.quotaFraction
                                PrimaryMetricWindow.ONE_WEEK -> snapGroup?.weeklyFraction?.toFloat() ?: portalState.quotaFraction
                            }
                            portalController.updateMetricWindowAndQuota(nextWin, nextFrac)
                        }
                        VolumeToolbarPill(
                            text = activeDemoScenario.zhName,
                            accent = Color(0xFFBAE6FD)
                        ) {
                            val all = DemoScenario.entries
                            val next = all[(activeDemoScenario.ordinal + 1) % all.size]
                            demoSource.simulator.scenario = next
                            sharedDemoScenario.value = next
                            val snapGroup = demoSource.simulator.snapshotAt(0.0).groups.firstOrNull()
                            val previewFrac = when (portalState.activeWindow) {
                                PrimaryMetricWindow.FIVE_HOUR -> snapGroup?.sprintFraction?.toFloat()
                                PrimaryMetricWindow.ONE_WEEK -> snapGroup?.weeklyFraction?.toFloat()
                            }
                            if (previewFrac != null) {
                                portalController.updateQuotaFraction(previewFrac)
                            }
                        }
                        VolumeToolbarPill(
                            text = "全空间全景",
                            accent = Color(0xFFC4B5FD)
                        ) {
                            portalController.beginEnterImmersive(
                                peak = portalState.activePeak,
                                style = portalState.activeStyle,
                                window = portalState.activeWindow,
                                quotaFraction = portalState.quotaFraction
                            )
                            scope.launch {
                                navigator.openStage(
                                    ContainerIds.IMMERSIVE_STAGE,
                                    StageStyle.Mixed,
                                    Bundle(),
                                    UpperLimbRenderMode.Default
                                )
                                navigator.openWindowContainer(
                                    ContainerIds.IMMERSIVE_HUD,
                                    ContainerIds.IMMERSIVE_HUD,
                                    Bundle()
                                )
                            }
                        }
                        VolumeToolbarPill(
                            text = "收起",
                            accent = Color(0xFFE5E7EB)
                        ) {
                            portalController.exitSharedVolume()
                            navigator.closeWindowContainer()
                        }
                    }
                }
            }
        }
    }

    // 3. Optional Full Space Stage (30m panoramic vista inside physical swan farClip)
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
                        sharedCardConfig.value = sharedCardConfig.value.copy(primaryWindow = nextWindow)
                        val snapGroup = demoSource.simulator.snapshotAt(0.0).groups.firstOrNull()
                        val nextFrac = when (nextWindow) {
                            PrimaryMetricWindow.FIVE_HOUR ->
                                snapGroup?.sprintFraction?.toFloat() ?: portalState.quotaFraction
                            PrimaryMetricWindow.ONE_WEEK ->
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
                            PrimaryMetricWindow.FIVE_HOUR -> snapGroup?.sprintFraction?.toFloat()
                            PrimaryMetricWindow.ONE_WEEK -> snapGroup?.weeklyFraction?.toFloat()
                        }
                        if (previewFrac != null) {
                            portalController.updateQuotaFraction(previewFrac)
                        }
                    },
                    onExpandVista = {
                        portalController.expandFullVista()
                    },
                    onReplayPortal = {
                        portalController.replayPortalOpening()
                    },
                    onSelectPeak = { peak ->
                        sharedCardConfig.value = sharedCardConfig.value.copy(peak = peak)
                        portalController.selectPeakAndStyle(peak, portalState.activeStyle)
                    },
                    onSelectStyle = { style ->
                        sharedCardConfig.value = sharedCardConfig.value.copy(renderStyle = style)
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

@Composable
private fun VolumeToolbarPill(
    text: String,
    accent: Color,
    onClick: () -> Unit
) {
    Box(
        modifier = Modifier
            .clip(RoundedCornerShape(18.dp))
            .background(accent.copy(alpha = 0.22f))
            .border(1.dp, accent.copy(alpha = 0.55f), RoundedCornerShape(18.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 12.dp, vertical = 7.dp),
        contentAlignment = Alignment.Center
    ) {
        Text(
            text = text,
            color = Color.White,
            maxLines = 1,
            style = PicoTheme.typography.labelMedium.copy(
                fontSize = 12.sp,
                fontWeight = FontWeight.Medium
            )
        )
    }
}
