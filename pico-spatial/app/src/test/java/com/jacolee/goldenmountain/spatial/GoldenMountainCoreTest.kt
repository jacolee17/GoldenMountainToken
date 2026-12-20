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

        // Verify hero mountain shell sits at 100m while keeping exact 78x78 deg angular FOV
        val heroShell = layers[1]
        val eyeHeight = 1.55f
        val x0 = heroShell.positions[0]
        val y0 = heroShell.positions[1] - eyeHeight
        val z0 = heroShell.positions[2]
        val radialDist = kotlin.math.sqrt(x0 * x0 + y0 * y0 + z0 * z0)
        assertEquals(100.0f, radialDist, 0.05f)
        val halfHorizDeg = kotlin.math.abs(Math.toDegrees(kotlin.math.atan2(x0.toDouble(), (-z0).toDouble())))
        assertEquals(39.0, halfHorizDeg, 0.25)

        val skyShell = CurvedDomeGeometry.buildAsymmetricPanoramaShell(
            name = "portal_feathered_sky_shell",
            radiusMeters = 128.0f,
            horizontalArcDegrees = 102.0f,
            minPitchDegrees = -39.0f,
            maxPitchDegrees = 55.0f
        )
        assertTrue(skyShell.vertexCount > 0)
        assertTrue(skyShell.indices.all { it in 0 until skyShell.vertexCount })
        val botPitch = Math.toDegrees(kotlin.math.asin(((skyShell.positions[1] - eyeHeight) / 128.0f).toDouble()))
        val topIdx = (skyShell.vertexCount - 1) * 3
        val topPitch = Math.toDegrees(kotlin.math.asin(((skyShell.positions[topIdx + 1] - eyeHeight) / 128.0f).toDouble()))
        assertEquals(-39.0, botPitch, 0.25)
        assertEquals(55.0, topPitch, 0.25)

        // Verify 3D relief-displaced shell keeps exact 78x78 deg angular FOV even with varying rock radii
        val reliefSegs = 8
        val reliefRadii = FloatArray((reliefSegs + 1) * (reliefSegs + 1)) { idx ->
            44.0f + (idx % (reliefSegs + 1)) * 7.5f
        }
        val reliefMesh = CurvedDomeGeometry.buildReliefPanoramaShell(
            name = "test_relief_mountain",
            radiiMeters = reliefRadii,
            radialSegments = reliefSegs,
            verticalSegments = reliefSegs,
            horizontalArcDegrees = 78.0f,
            verticalArcDegrees = 78.0f
        )
        assertEquals((reliefSegs + 1) * (reliefSegs + 1), reliefMesh.vertexCount)
        assertTrue(reliefMesh.indices.all { it in 0 until reliefMesh.vertexCount })
        val rx0 = reliefMesh.positions[0]
        val rz0 = reliefMesh.positions[2]
        assertEquals(39.0, kotlin.math.abs(Math.toDegrees(kotlin.math.atan2(rx0.toDouble(), (-rz0).toDouble()))), 0.25)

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
        // Verify strict 7-plane monumental depth stack:
        // sky(128m) > halo(116m) > typoBase(104.4m) > typoGlow(104m) > hero(100m) > clouds(42m) > motes(14m)
        fun radiusOf(m: com.jacolee.goldenmountain.spatial.spatial.MeshData): Double {
            val x = m.positions[0].toDouble()
            val y = (m.positions[1] - 1.55f).toDouble()
            val z = m.positions[2].toDouble()
            return kotlin.math.sqrt(x * x + y * y + z * z)
        }
        assertTrue(radiusOf(controller.portalSkyShellMesh) > radiusOf(controller.domeLayerMeshes[3]))
        assertTrue(radiusOf(controller.domeLayerMeshes[3]) > radiusOf(controller.heroTypographyBaseShellMesh))
        assertTrue(radiusOf(controller.heroTypographyBaseShellMesh) > radiusOf(controller.heroTypographyGlowShellMesh))
        assertTrue(radiusOf(controller.heroTypographyGlowShellMesh) > radiusOf(controller.domeLayerMeshes[1]))
        assertTrue(radiusOf(controller.domeLayerMeshes[1]) > radiusOf(controller.midgroundCloudShellMesh))
        assertTrue(radiusOf(controller.midgroundCloudShellMesh) > radiusOf(controller.nearMotesShellMesh))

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
