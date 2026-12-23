package com.jacolee.goldenmountain.spatial

import com.jacolee.goldenmountain.spatial.data.DemoQuotaSimulator
import com.jacolee.goldenmountain.spatial.data.DemoScenario
import com.jacolee.goldenmountain.spatial.data.QuotaEngine
import com.jacolee.goldenmountain.spatial.model.AgentProvider
import com.jacolee.goldenmountain.spatial.model.DriveState
import com.jacolee.goldenmountain.spatial.model.ModelQuotaGroup
import com.jacolee.goldenmountain.spatial.model.QuotaBucket
import com.jacolee.goldenmountain.spatial.model.QuotaSnapshot
import com.jacolee.goldenmountain.spatial.spatial.CurvedDomeGeometry
import com.jacolee.goldenmountain.spatial.spatial.PortalSceneController
import kotlinx.serialization.json.Json
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.Instant

class GoldenMountainCoreTest {

    @Test
    fun demoSimulatorProducesAllFiveAgents() {
        val sim = DemoQuotaSimulator(DemoScenario.DAYLIGHT_CYCLE)
        val snap = sim.snapshotAt(elapsedSeconds = 12.5, now = Instant.parse("2026-12-19T06:00:00Z"))
        assertTrue(snap.valid)
        assertTrue(snap.isSynthetic)
        assertEquals(5, snap.groups.size)
        val ids = snap.groups.map { it.provider }.toSet()
        assertTrue(ids.containsAll(listOf("antigravity", "claude", "codex", "grok", "workbuddy")))
    }

    @Test
    fun quotaEngineUsesFastBrakeSlowReleaseDamping() {
        val engine = QuotaEngine()
        val now = 1_766_124_000.0
        fun makeSnap(sprint: Double) = QuotaSnapshot(
            timestamp = "2026-12-19T06:00:00Z",
            isSynthetic = false,
            valid = true,
            groups = listOf(
                ModelQuotaGroup(
                    id = "codex",
                    provider = "codex",
                    displayName = "Codex",
                    updatedAt = "2026-12-19T06:00:00Z",
                    sprintBucket = QuotaBucket("codex-5h", "5h", sprint),
                    weeklyBucket = QuotaBucket("codex-7d", "7d", 0.90)
                )
            )
        )

        // Start healthy at 0.92
        val t0 = engine.step(makeSnap(0.92), AgentProvider.CODEX, monotonicTimeSeconds = 1.0, nowEpochSeconds = now)
        assertEquals(DriveState.FULL_SUN, t0.driveState)

        // Sharp drop (>3%) must snap immediately to WARNING (zero brake lag)
        val t1 = engine.step(makeSnap(0.20), AgentProvider.CODEX, monotonicTimeSeconds = 5.0, nowEpochSeconds = now + 4)
        assertEquals(0.20, t1.displayedSprintFraction, 1e-6)
        assertEquals(DriveState.WARNING, t1.driveState)
    }

    @Test
    fun curvedDomeAndMistAnnulusHaveValidGeometry() {
        val layers = CurvedDomeGeometry.buildFourLayerMountainDome()
        assertEquals(4, layers.size)
        layers.forEach { mesh ->
            assertTrue(mesh.vertexCount > 0)
            assertTrue(mesh.triangleCount > 0)
            assertEquals(mesh.vertexCount * 3, mesh.positions.size)
            assertEquals(mesh.vertexCount * 3, mesh.normals.size)
            assertEquals(mesh.vertexCount * 2, mesh.uvs.size)
            assertTrue(mesh.indices.all { it in 0 until mesh.vertexCount })
        }

        // Verify hero mountain shell sits at 30m (inside swan farClip) with refined 62.4x62.4 deg (-20%) FOV
        val heroShell = layers[1]
        val eyeHeight = 1.38f
        val x0 = heroShell.positions[0]
        val y0 = heroShell.positions[1] - eyeHeight
        val z0 = heroShell.positions[2]
        val radialDist = kotlin.math.sqrt(x0 * x0 + y0 * y0 + z0 * z0)
        assertEquals(30.0f, radialDist, 0.05f)
        val halfHorizDeg = kotlin.math.abs(Math.toDegrees(kotlin.math.atan2(x0.toDouble(), (-z0).toDouble())))
        assertEquals(31.2, halfHorizDeg, 0.25)

        val skyShell = CurvedDomeGeometry.buildAsymmetricPanoramaShell(
            name = "portal_feathered_sky_shell",
            radiusMeters = 38.0f,
            horizontalArcDegrees = 102.0f,
            minPitchDegrees = -39.0f,
            maxPitchDegrees = 55.0f
        )
        assertTrue(skyShell.vertexCount > 0)
        assertTrue(skyShell.indices.all { it in 0 until skyShell.vertexCount })
        val botPitch = Math.toDegrees(kotlin.math.asin(((skyShell.positions[1] - eyeHeight) / 38.0f).toDouble()))
        val topIdx = (skyShell.vertexCount - 1) * 3
        val topPitch = Math.toDegrees(kotlin.math.asin(((skyShell.positions[topIdx + 1] - eyeHeight) / 38.0f).toDouble()))
        assertEquals(-39.0, botPitch, 0.25)
        assertEquals(55.0, topPitch, 0.25)

        // Verify Shared Space Form.Volumetric curved panel stays strictly bounded and faces +Z
        val volPanel = CurvedDomeGeometry.buildVolumeCurvedPanel(
            name = "vol_hero_mountain",
            widthMeters = 1.2f,
            heightMeters = 1.2f,
            curveDepthMeters = 0.14f,
            zCenterMeters = -0.10f
        )
        assertTrue(volPanel.vertexCount > 0)
        assertTrue(volPanel.indices.all { it in 0 until volPanel.vertexCount })
        for (i in 0 until volPanel.vertexCount) {
            assertTrue(volPanel.positions[i * 3] in -0.601f..0.601f)
            assertTrue(volPanel.positions[i * 3 + 1] in -0.601f..0.601f)
            assertTrue(volPanel.normals[i * 3 + 2] > 0f)
        }

        val mist = CurvedDomeGeometry.buildFeatheredMistAnnulus(1.24f, 2.15f)
        assertTrue(mist.colors != null)
        assertEquals(mist.vertexCount * 4, mist.colors!!.size)
        assertTrue(mist.toWavefrontObj().contains("o portal_feathered_mist_rim"))

        val aperture = CurvedDomeGeometry.buildEllipticalPortalAperture(1.24f, 2.15f)
        assertEquals(65, aperture.vertexCount)
        assertEquals(64, aperture.triangleCount)
        assertTrue(aperture.indices.all { it in 0 until aperture.vertexCount })
    }

    @Test
    fun portalControllerProgressivelyExpandsAndCollapsesMistRim() {
        val controller = PortalSceneController()
        // Verify strict 6-layer 3D depth separation inside 50m farClip:
        // sky(38m) > halo(34m) > text(31.5m) > hero(30m) > clouds(16m) > motes(5.5m)
        fun radiusOf(m: com.jacolee.goldenmountain.spatial.spatial.MeshData): Double {
            val x = m.positions[0].toDouble()
            val y = (m.positions[1] - 1.38f).toDouble()
            val z = m.positions[2].toDouble()
            return kotlin.math.sqrt(x * x + y * y + z * z)
        }
        assertTrue(radiusOf(controller.portalSkyShellMesh) < 50.0)
        assertTrue(radiusOf(controller.portalSkyShellMesh) > radiusOf(controller.domeLayerMeshes[3]))
        assertTrue(radiusOf(controller.domeLayerMeshes[3]) > radiusOf(controller.heroTypographyShellMesh))
        assertTrue(radiusOf(controller.heroTypographyShellMesh) > radiusOf(controller.domeLayerMeshes[1]))
        assertTrue(radiusOf(controller.domeLayerMeshes[1]) > radiusOf(controller.midgroundCloudShellMesh))
        assertTrue(radiusOf(controller.midgroundCloudShellMesh) > radiusOf(controller.nearMotesShellMesh))

        controller.beginEnterSharedVolume(
            peak = com.jacolee.goldenmountain.spatial.model.FamousMountainPeak.FUJI,
            style = com.jacolee.goldenmountain.spatial.model.MountainRenderStyle.LIQUID_GLASS
        )
        assertTrue(controller.state.value.isVolumeOpen)
        assertFalse(controller.state.value.isStageOpen)
        controller.exitSharedVolume()
        assertFalse(controller.state.value.isVolumeOpen)

        controller.applyExpansionProgress(0.0f)
        assertEquals(0, controller.state.value.stageImmersion)
        assertEquals(1.0f, controller.currentPortalScale(0.0f), 1e-4f)

        controller.applyExpansionProgress(0.5f)
        assertTrue(controller.state.value.stageImmersion in 40..60)
        assertTrue(controller.state.value.mistRimAlpha > 0.7f)

        controller.expandFullVista()
        assertEquals(100, controller.state.value.stageImmersion)
        assertEquals(0f, controller.state.value.mistRimAlpha, 1e-5f)
        assertEquals(13.0f, controller.currentPortalScale(1.0f), 1e-4f)
        assertFalse(controller.state.value.spatialMlActive)
    }

    @Test
    fun expandedFeatherMasksAreFiniteAndBounded() {
        // Guard against IEEE-754 float32 +1 ULP overshoot in smootherstep / raisedCosineFeather / perceptualReveal
        var prevReveal = 0f
        for (i in 0..10_000) {
            val x = i / 10_000f
            val s = com.jacolee.goldenmountain.spatial.spatial.smootherstep(0f, 1f, x)
            val r = com.jacolee.goldenmountain.spatial.spatial.perceptualReveal(0f, 1f, x, gamma = 1.90f)
            val f = com.jacolee.goldenmountain.spatial.spatial.raisedCosineFeather(x, power = 1.20f)
            assertFalse("smootherstep must never be NaN at x=$x", s.isNaN())
            assertFalse("perceptualReveal must never be NaN at x=$x", r.isNaN())
            assertFalse("raisedCosineFeather must never be NaN at x=$x", f.isNaN())
            assertTrue("smootherstep must stay within [0, 1] at x=$x, got $s", s in 0f..1f)
            assertTrue("perceptualReveal must be monotonically non-decreasing", r >= prevReveal - 1e-6f)
            assertTrue("raisedCosineFeather must stay within [0, 1]", f in 0f..1f)
            prevReveal = r
        }

        val masks = listOf(
            com.jacolee.goldenmountain.spatial.spatial.volumeCircleSkyFeatherAlpha,
            com.jacolee.goldenmountain.spatial.spatial.volumeCircleHeroFeatherAlpha,
            com.jacolee.goldenmountain.spatial.spatial.portalSkyFeatherMaskAlpha,
            com.jacolee.goldenmountain.spatial.spatial.heroMountainFeatherMaskAlpha
        )
        for (mask in masks) {
            assertEquals(1024 * 1024, mask.size)
            val centerAlpha = mask[512 * 1024 + 512].toInt() and 0xFF
            val cornerAlpha = mask[0].toInt() and 0xFF
            assertEquals("Center of feather mask must be fully opaque", 255, centerAlpha)
            assertEquals("Outer corner of feather mask must fade to 0", 0, cornerAlpha)
        }

        // Verify circular sky portal has a genuine wide progressive mist tail at r = 0.75..0.85
        val sky = com.jacolee.goldenmountain.spatial.spatial.volumeCircleSkyFeatherAlpha
        val aMid = sky[512 * 1024 + 896].toInt() and 0xFF // r = 0.75
        val aOuter = sky[512 * 1024 + 947].toInt() and 0xFF // r = 0.85
        assertTrue("Sky feather should retain visible progressive mist at r=0.75 (got $aMid)", aMid in 45..110)
        assertTrue("Sky feather should retain gentle progressive mist at r=0.85 (got $aOuter)", aOuter in 12..45)
        assertTrue("Sky feather must fade strictly outward", aMid > aOuter)
    }

    @Test
    fun snapshotJsonMatchesMacBridgeContract() {
        val raw = """
            {"timestamp":"2026-12-19T06:00:00Z","sourceLabel":"mac_bridge_demo","isSynthetic":true,
             "planTier":"Demo","valid":true,"groups":[
               {"id":"codex","provider":"codex","displayName":"Codex CLI","shortCode":"CODEX",
                "sprintBucket":{"bucketId":"codex-5h","window":"5h","remainingFraction":0.73,"resetInSeconds":3600}}
             ]}
        """.trimIndent()
        val parsed = Json { ignoreUnknownKeys = true }.decodeFromString(QuotaSnapshot.serializer(), raw)
        assertEquals(1, parsed.groups.size)
        assertEquals(0.73, parsed.groups.first().sprintFraction, 1e-6)
    }
}
